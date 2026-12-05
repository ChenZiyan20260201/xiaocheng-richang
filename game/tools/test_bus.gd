extends SceneTree
## 公交系统功能自测：线路、站台、车辆、靠站开门、上下车。

var fails := 0


func _ok(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS  ", msg)
	else:
		fails += 1
		print("  FAIL  ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("[bus] 构建场景")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false  # 先测手动流程，最后再测自动上下车
	await create_timer(1.0).timeout

	var transit: TransitSystem = scene.get_node("Transit")
	var route: BusRoute = transit.route
	_ok(route != null, "线路存在")
	_ok(route.total_length > 300.0, "环线长度 %.1f m" % route.total_length)
	_ok(transit.stops.size() == 4, "站台数量 %d" % transit.stops.size())
	_ok(transit.buses.size() == 4, "车辆数量 %d" % transit.buses.size())
	_ok(route.total_length > 800.0, "环线长度 %.1f m" % route.total_length)
	var road_ok := true
	for p in route.points:
		var dx: float = absf(p.x - roundf(p.x / 56.0) * 56.0)
		var dz: float = absf(p.z - roundf(p.z / 56.0) * 56.0)
		if minf(dx, dz) > 6.4:
			road_ok = false
	_ok(road_ok, "全程在路面内（车道中线 ±4.2m）")

	for i in transit.stops.size():
		var stop: BusStop = transit.stops[i]
		_ok(stop.has_node("SignBoard"), "%s 有站牌线路图" % stop.stop_name)
		_ok(stop.is_in_group("bus_stops"), "%s 已加入站台组" % stop.stop_name)

	var bus: CityBus = transit.buses[0]
	_ok(bus.seat_cam != null, "车内有乘客相机")
	_ok(bus.get_node("Body/Interior").get_child_count() > 40, "内饰件数量 %d" % bus.get_node("Body/Interior").get_child_count())

	# 等待跑完一圈：记录靠站
	var visited: Dictionary = {}
	var boardable_seen := false
	var elapsed := 0.0
	while elapsed < 175.0 and visited.size() < 4:
		await create_timer(0.2).timeout
		elapsed += 0.2
		if bus.state == "dwell":
			visited[bus.current_stop_name()] = true
			if bus.is_boardable():
				boardable_seen = true
	_ok(visited.size() == 4, "一圈内依次靠站 %s" % [visited.keys()])
	_ok(boardable_seen, "靠站后开门可上车")

	# 上下车：把车停到 0 号站台再测
	var player: CharacterBody3D = scene.get_node("Player")
	var stop0: BusStop = transit.stops[0]
	bus.arc_position = float(route.stops[0]["arc"])
	bus.state = "dwell"
	bus.dwell_timer = 99.0
	await create_timer(0.6).timeout
	player.global_position = stop0.global_position + stop0.global_transform.basis.z * 1.4
	_ok(stop0.global_position.distance_to(bus.global_position) < 7.2, "车靠站后与站台间距 %.2f m" % stop0.global_position.distance_to(bus.global_position))
	_ok(transit.nearest_boardable_bus(player.global_position) != null, "站台旁能识别可上车的公交")
	scene._board_bus(bus)
	_ok(scene._riding_bus == bus, "上车后进入乘车状态")
	var inside_start: Vector3 = player.global_position
	var local_start: Vector3 = bus.cabin_local(player.global_position)
	_ok(bus.global_position.distance_to(inside_start) < 7.0, "玩家站在车厢内")
	# 车开起来后玩家跟着走，而且不出车厢
	bus.dwell_timer = 0.1
	await create_timer(3.0).timeout
	_ok(bus.global_position.distance_to(player.global_position) < 7.0, "行驶中玩家仍在车厢内")
	_ok(bus.global_position.distance_to(inside_start) > 2.0, "玩家随车移动 %.1f m" % bus.global_position.distance_to(inside_start))
	_ok(bus.cabin_local(player.global_position).distance_to(local_start) < 0.8,
		"玩家相对车身位置稳定 %.2f m" % bus.cabin_local(player.global_position).distance_to(local_start))
	# 车内可以走动
	var before: Vector3 = bus.cabin_local(player.global_position)
	Input.action_press("move_up")
	await create_timer(0.7).timeout
	Input.action_release("move_up")
	_ok(bus.cabin_local(player.global_position).distance_to(before) > 0.4,
		"车内可以走动 %.2f m" % bus.cabin_local(player.global_position).distance_to(before))
	# 车内朝向：W 必须朝车头走（不能反）
	bus.state = "dwell"
	bus.dwell_timer = 99.0
	bus.speed = 0.0
	await create_timer(0.5).timeout
	var fwd: Vector3 = -bus.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	player.global_position = bus.global_transform * Vector3(0.05, CityBus.FLOOR_Y + 0.10, -1.6)
	player.rotation.y = bus.rotation.y
	await create_timer(0.4).timeout
	var p0: Vector3 = player.global_position
	Input.action_press("move_up")
	await create_timer(0.6).timeout
	Input.action_release("move_up")
	var moved: Vector3 = player.global_position - p0
	moved.y = 0.0
	var align := moved.normalized().dot(fwd) if moved.length() > 0.05 else 0.0
	_ok(align > 0.8, "车内 W 朝车头走（align %.2f）" % align)

	# 行驶中也能下车（不再等到站）
	bus.state = "drive"
	bus.speed = 6.0
	await create_timer(0.3).timeout
	scene._exit_bus()
	_ok(scene._riding_bus == null, "行驶中也能下车")
	_ok(player.get_node("Camera3D").current, "下车后切回玩家视角")

	# 自动上车：开门且人站在门口，无需按 E
	scene.auto_transit = true
	# 先关门，制造“开门瞬间”
	bus.state = "drive"
	bus.dwell_timer = 0.0
	await create_timer(1.2).timeout
	_ok(not bus.is_boardable(), "行驶/关门状态")
	bus.arc_position = float(route.stops[1]["arc"])
	bus.speed = 0.0
	bus.state = "dwell"
	bus.dwell_timer = 99.0
	await create_timer(0.25).timeout
	player.global_position = bus.door_world_position() + bus.global_transform.basis.x * 1.2
	await create_timer(1.0).timeout
	_ok(scene._riding_bus == bus, "车门打开后自动上车（不用按 E）")

	# 自动下车：走到车门就走出去
	player.global_position = bus.door_world_position()
	await create_timer(0.6).timeout
	_ok(scene._riding_bus == null, "走到车门自动下车（不用等到站）")
	scene.auto_transit = false

	print("[bus] 失败项 %d" % fails)
	print("BUS TEST " + ("ALL PASS" if fails == 0 else "FAILED"))
	quit(0 if fails == 0 else 1)
