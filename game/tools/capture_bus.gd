extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	if out == "":
		out = "/tmp"
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(2.0).timeout

	var transit: TransitSystem = scene.get_node("Transit")
	var bus: CityBus = transit.buses[0]
	var stop: BusStop = transit.stops[0]
	bus.arc_position = float(transit.route.stops[0]["arc"])
	bus.state = "dwell"
	bus.dwell_timer = 999.0
	bus.next_stop = 1
	await create_timer(1.4).timeout

	var cam := Camera3D.new()
	cam.fov = 62.0
	scene.add_child(cam)
	var bfwd := -bus.global_transform.basis.z
	var bright := bus.global_transform.basis.x
	cam.global_position = bus.global_position + bright * 12.5 - bfwd * 8.0 + Vector3(0.0, 3.6, 0.0)
	cam.look_at(bus.global_position + Vector3(0.0, 1.5, 0.0))

	# 1) 站台看车
	cam.current = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_ext.png")

	# 2) 车头 45 度
	var fwd := -bus.global_transform.basis.z
	var right := bus.global_transform.basis.x
	cam.global_position = bus.global_position + fwd * 11.0 + right * 8.0 + Vector3(0.0, 2.4, 0.0)
	cam.look_at(bus.global_position + Vector3(0.0, 1.5, 0.0))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_front.png")

	# 3) 车门特写（看是否穿模）
	cam.global_position = bus.global_position + right * 5.0 + fwd * 3.0 + Vector3(0.0, 2.2, 0.0)
	cam.look_at(bus.global_position + right * 1.2 + fwd * 3.6 + Vector3(0.0, 1.4, 0.0))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_door.png")

	# 4) 站牌
	var board: Node3D = stop.get_node("SignBoard")
	cam.fov = 48.0
	cam.global_position = board.global_position + stop.global_transform.basis.z * 3.2 + Vector3(0.0, 1.66, 0.0)
	cam.look_at(board.global_position + Vector3(0.0, 1.62, 0.0))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_sign.png")

	# 5) 车厢内（玩家真上车走进去）
	var player: CharacterBody3D = scene.get_node("Player")
	scene._board_bus(bus)
	await create_timer(0.6).timeout
	player.get_node("Camera3D").rotation = Vector3(-0.02, 0.0, 0.0)
	cam.current = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_int.png")

	# 6) 车内看向窗外（验证玻璃通透）
	player.rotation = Vector3(0.0, bus.rotation.y - PI * 0.5, 0.0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bus_window.png")
	quit()
