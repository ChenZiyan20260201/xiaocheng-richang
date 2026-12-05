extends SceneTree
## 地铁系统自测：结构、几何高度、屏蔽门联动、上下车。

var _fail := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		_fail += 1


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout

	var metro: MetroSystem = scene.get_node_or_null("Metro")
	check(metro != null, "Metro 节点存在")
	if metro == null:
		quit(1)
		return
	check(metro.stations.size() == 3, "车站数量 = 3")
	check(metro.trains.size() == 2, "列车数量 = 2")
	var st: MetroStation = metro.stations[0]
	check(st.global_position.z < -50.0, "线路在城南主干道地下（z=%.1f）" % st.global_position.z)

	var player: CharacterBody3D = scene.get_node("Player")
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state

	# ---- 站台地面高度
	var pc: Vector3 = st.global_transform * Vector3(0.0, -7.5, 0.0)
	var q := PhysicsRayQueryParameters3D.create(pc + Vector3(0, 1.0, 0), pc + Vector3(0, -4.0, 0), 1, [player.get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	check(not hit.is_empty() and absf(float(hit["position"].y) - MetroStation.PLATFORM_Y) < 0.2,
		"站台地面高度 %.2f ≈ %.2f" % [float(hit.get("position", Vector3.ZERO).y), MetroStation.PLATFORM_Y])

	# ---- 站厅地面
	var cc: Vector3 = st.global_transform * Vector3(-8.0, -2.5, 7.0)
	q = PhysicsRayQueryParameters3D.create(cc + Vector3(0, 1.0, 0), cc + Vector3(0, -4.0, 0), 1, [player.get_rid()])
	hit = space.intersect_ray(q)
	check(not hit.is_empty() and absf(float(hit["position"].y) - MetroStation.CONCOURSE_Y) < 0.2,
		"站厅地面高度 %.2f ≈ %.2f" % [float(hit.get("position", Vector3.ZERO).y), MetroStation.CONCOURSE_Y])

	# ---- 街面洞口：出入口中心应打不到地面（y=0 没有碰撞）
	var hole: Vector3 = st.global_transform * Vector3(0.0, 0.0, 16.6)
	q = PhysicsRayQueryParameters3D.create(hole + Vector3(0, 6, 0), hole + Vector3(0, -2, 0), 1, [player.get_rid()])
	hit = space.intersect_ray(q)
	check(hit.is_empty(), "街面在出入口处已开洞（无碰撞）")

	# ---- 洞口旁边的街面仍有碰撞
	var beside: Vector3 = hole + Vector3(9.0, 0.0, 0.0)
	q = PhysicsRayQueryParameters3D.create(beside + Vector3(0, 6, 0), beside + Vector3(0, -2, 0), 1, [player.get_rid()])
	hit = space.intersect_ray(q)
	check(not hit.is_empty(), "洞口旁边的街面仍然可站")

	# ---- 让 1 号车停在 0 号站
	var tr: MetroTrain = metro.trains[0]
	tr.x = float(st.position.x)
	tr.state = "dwell"
	tr.dwell_timer = 30.0
	tr._door_target = 1.0
	tr._door_open = 1.0
	await create_timer(0.6).timeout
	check(st.screen_doors_open(), "列车停稳后屏蔽门打开")
	check(tr.is_boardable(), "列车开门后可上车")

	# ---- 上车
	var door: Vector3 = tr.nearest_door_world(st.global_transform * Vector3(0.0, MetroStation.PLATFORM_Y + 1.0, 0.0))
	player.global_position = Vector3(door.x, MetroStation.PLATFORM_Y + 0.1, door.z + signf(tr.platform_side_sign()) * 0.9 * -1.0)
	await create_timer(0.1).timeout
	var board: Dictionary = metro.nearest_boarding(player.global_position, 2.0)
	check(not board.is_empty(), "站台上能识别到可上车的车门")
	scene._board_train(tr)
	await create_timer(0.3).timeout
	var loc: Vector3 = tr.cabin_local(player.global_position)
	check(absf(loc.z) < MetroTrain.HALF_W + 0.1 and loc.y > -0.3 and loc.y < 2.2,
		"上车后人在车厢内 local=(%.2f, %.2f, %.2f)" % [loc.x, loc.y, loc.z])

	# ---- 开车时人跟着走（不 reparent）
	var before: Vector3 = tr.cabin_local(player.global_position)
	tr.state = "run"
	tr.speed = 10.0
	await create_timer(0.6).timeout
	var after: Vector3 = tr.cabin_local(player.global_position)
	check(absf(after.x - before.x) < 0.3 and absf(after.z - before.z) < 0.2,
		"列车开动人留在车厢原位（x 漂移 %.2f）" % absf(after.x - before.x))

	# ---- 走到车门自动下车
	tr.state = "dwell"
	tr.dwell_timer = 20.0
	tr._door_open = 1.0
	tr._door_target = 1.0
	tr._apply_transform()
	await create_timer(0.2).timeout
	player.global_position = tr.body_transform() * Vector3(0.0, 0.1, tr.platform_side_sign() * 1.55)
	await create_timer(0.5).timeout
	check(scene._riding_train == null, "走出车门后自动下车")
	print("    debug exit pos=", player.global_position, " train x=", tr.x, " body=", tr.body_transform().origin)
	check(player.global_position.y > MetroStation.PLATFORM_Y - 0.3 and player.global_position.y < MetroStation.PLATFORM_Y + 1.2,
		"下车落在站台上（y=%.2f）" % player.global_position.y)

	# ---- 屏蔽门关闭后不能再上
	tr.state = "run"
	tr.x = float(st.position.x) + 90.0
	tr.stop_index = 2
	tr._door_open = 0.0
	tr._door_target = 0.0
	for other in metro.trains:
		if other != tr:
			other.x = float(other.stations_x[0]) - 100.0
			other.dir = 1
			other.stop_index = 0
			other.rotation.y = 0.0
			other._apply_transform()
	await create_timer(0.5).timeout
	print("    debug doors open=", st.screen_doors_open(), " d0=", metro.trains[0].dwelling_at(float(st.position.x)),
		" d1=", metro.trains[1].dwelling_at(float(st.position.x)), " x0=", metro.trains[0].x, " x1=", metro.trains[1].x)
	check(not st.screen_doors_open(), "列车离站后屏蔽门关闭")
	check(not tr.is_boardable(), "行驶中的列车不能上")

	# ---- 站台 PIDS 实时信息
	var pids: Array = st._pids_labels.get(1, [])
	var main_lb: Label3D = null
	var dest_lb: Label3D = null
	if pids.size() > 0:
		var rows: Array = (pids[0] as Dictionary)["rows"]
		if rows.size() > 0:
			main_lb = (rows[0] as Dictionary)["min"]
			dest_lb = (rows[0] as Dictionary)["dest"]
	check(main_lb != null and (main_lb.text.contains("分钟") or main_lb.text.contains("进站") or main_lb.text.contains("到站")),
		"站台 PIDS 显示实时到站：%s" % (main_lb.text if main_lb else ""))
	check(dest_lb != null and (dest_lb.text == "滨河公园" or dest_lb.text == "小城广场"),
		"站台 PIDS 显示终点方向：%s" % (dest_lb.text if dest_lb else ""))

	print("")
	print("RESULT: " + ("ALL PASS" if _fail == 0 else "%d FAILED" % _fail))
	quit(0 if _fail == 0 else 1)
