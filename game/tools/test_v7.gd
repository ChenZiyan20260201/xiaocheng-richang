extends SceneTree
## v7 验收：转弯平滑、上下台阶、车门通道净空、站牌实时信息

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String, extra: String = "") -> void:
	if ok:
		print("  PASS  ", label, "  ", extra)
	else:
		fails += 1
		print("  FAIL  ", label, "  ", extra)


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(1.2).timeout

	var transit: TransitSystem = scene.get_node("Transit")
	var bus: CityBus = transit.buses[0]

	# ---- 1. 转弯平滑：记录每帧航向变化，找最大跳变 ----
	bus.state = "drive"
	bus.speed = CityBus.CRUISE_SPEED
	var prev_yaw: float = bus.rotation.y
	var max_step := 0.0
	var max_jerk := 0.0
	var prev_step := 0.0
	for i in 2400:
		await physics_frame
		var yaw: float = bus.rotation.y
		var step: float = absf(wrapf(yaw - prev_yaw, -PI, PI))
		max_step = maxf(max_step, step)
		if i > 1:
			max_jerk = maxf(max_jerk, absf(step - prev_step))
		prev_step = step
		prev_yaw = yaw
	check(max_step < 0.04, "转向每帧角度变化平滑（rad/帧）", "max=%.4f" % max_step)
	check(max_jerk < 0.02, "转向无明显突变", "jerk=%.4f" % max_jerk)

	# ---- 2. 站台台阶不用跳 ----
	var stop: BusStop = transit.stops[0]
	var player: CharacterBody3D = scene.get_node("Player")
	player.set_control_enabled(false)
	var to_road: Vector3 = stop.global_transform.basis.z  # 站台局部 +Z 朝马路
	player.global_position = stop.global_position + to_road * 2.35 + Vector3(0, 0.06, 0)
	player.rotation.y = atan2(-(-to_road).x, -(-to_road).z)
	await create_timer(0.3).timeout
	player.set_control_enabled(true)
	Input.action_press("move_up")
	await create_timer(1.6).timeout
	Input.action_release("move_up")
	await create_timer(0.4).timeout
	var platform_y: float = stop.global_position.y + 0.18
	check(player.global_position.y > platform_y - 0.10, "走上站台不用跳",
		"y=%.2f 台面=%.2f" % [player.global_position.y, platform_y])
	check(player.is_on_floor(), "上台阶后仍在地面", str(player.is_on_floor()))

	# ---- 3. 车门通道净空（车内侧射线不应撞到中控台/座椅）----
	bus.state = "dwell"
	bus.dwell_timer = 999.0
	bus.arc_position = float(transit.route.stops[0]["arc"])
	await physics_frame
	var space := bus.get_world_3d().direct_space_state
	var body: Node3D = bus.get_node("Body")
	for door in [{"z": -4.72, "name": "前门"}, {"z": 1.35, "name": "后门"}]:
		var from: Vector3 = body.global_transform * Vector3(1.20, 1.10, float(door["z"]))
		var to: Vector3 = body.global_transform * Vector3(-0.95, 1.10, float(door["z"]))
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 2
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		check(hit.is_empty(), "%s 车内侧到过道无遮挡" % door["name"],
			"" if hit.is_empty() else str(hit.get("collider")))

	# ---- 4. 站牌实时信息 ----
	await create_timer(0.8).timeout
	var texts := []
	for s in transit.stops:
		texts.append(s._live_label.text if s._live_label != null else "")
	check(texts.size() == 4 and String(texts[0]).length() > 4, "站牌有实时信息", String(texts[0]))
	var changed := false
	for i in 40:
		await create_timer(0.25).timeout
		if transit.stops[1]._live_label.text != texts[1]:
			changed = true
			break
	check(changed, "实时信息持续刷新")

	# ---- 5. 自动上车只在门口触发（不会远距离吸附）----
	var door_pos: Vector3 = bus.door_world_position()
	player.set_control_enabled(false)
	player.global_position = door_pos + Vector3(0, 1.11, 0) + body.global_transform.basis.z * 2.6
	await create_timer(0.4).timeout
	check(player.get_parent() == scene, "离车门 2.6m 不会被吸附")
	scene._door_open.clear()
	scene.auto_transit = true
	print("    [dbg] riding=", scene._riding_bus, " boardable=", bus.is_boardable(),
		" state=", bus.state, " door=", bus._door_angle, " dist=",
		scene._flat_distance(player.global_position, bus.door_world_position()))
	player.global_position = door_pos + Vector3(0, 1.11, 0) + body.global_transform.basis.z * 0.55
	await create_timer(0.5).timeout
	check(player.get_parent() == bus, "走到门口才自动上车")

	print("=== RESULT: %s ===" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails))
	quit(0 if fails == 0 else 1)
