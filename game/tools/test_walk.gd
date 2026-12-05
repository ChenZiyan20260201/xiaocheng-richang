extends SceneTree
## 走一遍：街面 → 楼梯 → 站厅 → 楼梯 → 站台（真实输入驱动）

var fails := 0

func check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _walk(sec: float, yaw: float) -> void:
	var scene: Node = current_scene
	var player: CharacterBody3D = scene.get_node("Player")
	player.rotation.y = yaw
	Input.action_press("move_up")
	await create_timer(sec).timeout
	Input.action_release("move_up")

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var player: CharacterBody3D = scene.get_node("Player")

	player.global_position = st.global_position + Vector3(0.0, 0.3, 20.8)
	player.velocity = Vector3.ZERO
	await create_timer(0.5).timeout
	var y0: float = player.global_position.y
	await _walk(4.5, 0.0)
	var y1: float = player.global_position.y
	var l1: Vector3 = st.to_local(player.global_position)
	check(y1 < y0 - 3.0, "从街面走下入口楼梯（%.2f → %.2f, z=%.1f）" % [y0, y1, l1.z])
	check(l1.z < 12.5, "走到了楼梯底部（local z=%.1f）" % l1.z)

	# 站厅：走向闸机（+z 方向）
	player.global_position = st.global_transform * Vector3(0.0, MetroStation.CONCOURSE_Y + 0.2, 4.6)
	player.velocity = Vector3.ZERO
	await create_timer(0.4).timeout
	await _walk(0.9, PI)
	var g: Vector3 = st.to_local(player.global_position)
	check(g.z > 8.0, "穿过闸机走到售检票区（local z=%.1f）" % g.z)
	check(absf(g.y - MetroStation.CONCOURSE_Y) < 0.5, "站在站厅地面上（y=%.2f）" % g.y)

	# 站厅 → 楼梯下站台（-x 方向）
	player.global_position = st.global_transform * Vector3(3.2, MetroStation.CONCOURSE_Y + 0.2, -1.6)
	player.velocity = Vector3.ZERO
	await create_timer(0.4).timeout
	await _walk(5.5, PI * 0.5)
	var p2: Vector3 = st.to_local(player.global_position)
	check(absf(p2.y - MetroStation.PLATFORM_Y) < 0.7, "沿楼梯下到站台（local y=%.2f）" % p2.y)

	print("")
	print("RESULT: " + ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	quit(0 if fails == 0 else 1)
