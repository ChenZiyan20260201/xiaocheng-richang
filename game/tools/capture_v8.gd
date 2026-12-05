extends SceneTree
## v8 截图：上车后的车厢视角、前门通道、后门通道

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	if out == "":
		out = "/tmp"
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(1.6).timeout

	var transit: TransitSystem = scene.get_node("Transit")
	var bus: CityBus = transit.buses[0]
	var player: CharacterBody3D = scene.get_node("Player")
	bus.arc_position = float(transit.route.stops[0]["arc"])
	bus.state = "dwell"
	bus.dwell_timer = 9999.0
	await create_timer(1.0).timeout

	# 上车站好，直接用玩家相机看（这就是玩家按下车键后看到的画面）
	scene._board_bus(bus)
	player.set_control_enabled(false)
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v8_boarding_view.png")

	# 前门：站在门口看驾驶区
	var body: Node3D = bus.get_node("Body")
	var free := Camera3D.new()
	free.fov = 86.0
	free.near = 0.03
	scene.add_child(free)
	free.current = true
	free.global_position = body.global_transform * Vector3(0.72, 1.55, -4.55)
	free.look_at(body.global_transform * Vector3(0.10, 1.25, -4.95))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v8_front_door.png")

	# 后门：站在车厢中段看后门洞
	free.global_position = body.global_transform * Vector3(0.20, 1.62, -0.30)
	free.look_at(body.global_transform * Vector3(1.10, 1.20, 1.45))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v8_rear_door.png")

	# 过道：从车头看整车（确认座椅/隔断没挡过道）
	free.global_position = body.global_transform * Vector3(0.08, 1.60, -3.20)
	free.look_at(body.global_transform * Vector3(0.06, 1.30, 4.50))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v8_aisle.png")
	quit()
