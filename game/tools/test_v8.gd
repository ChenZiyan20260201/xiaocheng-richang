extends SceneTree
## v8 验收：从后门/前门迈出车厢能正常下车（不掉出世界）、坠落兜底、全平台统一版本号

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
	await create_timer(1.2).timeout
	scene.auto_transit = true

	var transit: TransitSystem = scene.get_node("Transit")
	var bus: CityBus = transit.buses[0]
	var player: CharacterBody3D = scene.get_node("Player")
	var body: Node3D = bus.get_node("Body")

	bus.state = "dwell"
	bus.dwell_timer = 9999.0
	bus.arc_position = float(transit.route.stops[0]["arc"])
	bus._door_angle = 1.0
	bus._door_target = 1.0
	await create_timer(0.3).timeout

	for door in [{"z": 1.35, "name": "后门"}, {"z": -4.72, "name": "前门"}]:
		# 上车
		scene._door_open.clear()
		scene._board_bus(bus)
		await create_timer(0.4).timeout
		var floor_y: float = bus.body_transform().origin.y + CityBus.FLOOR_Y
		check(scene._riding_bus == bus, "%s：先上车" % door["name"], str(scene._riding_bus))
		check(absf(player.global_position.y - floor_y) < 0.25, "%s：站在车厢地板上" % door["name"],
			"y=%.2f 地板=%.2f" % [player.global_position.y, floor_y])
		check(player.is_on_floor(), "%s：脚踩实了" % door["name"], str(player.is_on_floor()))

		# 直接迈出门框（不按任何下车键）
		player.global_position = body.global_transform * Vector3(1.55, CityBus.FLOOR_Y + 0.10, float(door["z"]))
		player.velocity = Vector3.ZERO
		await create_timer(0.35).timeout

		check(scene._riding_bus == null, "%s：迈出去就下车（无需按键）" % door["name"])
		check(scene._riding_bus == null, "%s：riding 已清空" % door["name"])
		check(player.collision_mask == 3, "%s：恢复世界碰撞" % door["name"], str(player.collision_mask))
		check(player.global_position.y > -0.5 and player.global_position.y < 1.2, "%s：落点在地面高度" % door["name"],
			"y=%.2f" % player.global_position.y)

		# 继续跑 1 秒，确认不会穿地掉出世界
		for i in 60:
			await physics_frame
		check(player.global_position.y > -0.6, "%s：下车后没有掉出世界" % door["name"],
			"y=%.2f floor=%s" % [player.global_position.y, player.is_on_floor()])

	# 坠落兜底：硬塞到地面以下，应当被拉回站台
	scene._door_open.clear()
	player.global_position = Vector3(0.0, -12.0, 0.0)
	player.velocity = Vector3.ZERO
	await create_timer(0.5).timeout
	check(player.global_position.y > -1.0, "掉出世界后被拉回地面", "y=%.2f" % player.global_position.y)

	# 版本号：project.godot 与 game/VERSION 必须一致
	var version_file := FileAccess.get_file_as_string("res://VERSION").strip_edges()
	var project_version: String = ProjectSettings.get_setting("application/config/version", "")
	check(version_file != "" and project_version == version_file, "Windows / Android 共用同一版本号",
		"VERSION=%s project=%s" % [version_file, project_version])

	print("=== RESULT: %s ===" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails))
	quit(0 if fails == 0 else 1)
