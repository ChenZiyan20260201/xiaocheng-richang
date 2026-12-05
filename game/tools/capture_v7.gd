extends SceneTree
## v7 截图：前门通道、后门通道、站牌实时信息、触屏 UI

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
	var stop: BusStop = transit.stops[0]
	bus.arc_position = float(transit.route.stops[0]["arc"])
	bus.state = "dwell"
	bus.dwell_timer = 999.0
	await create_timer(1.2).timeout

	var player: CharacterBody3D = scene.get_node("Player")
	player.set_control_enabled(false)
	var body: Node3D = bus.get_node("Body")
	var cam: Camera3D = player.get_node("Camera3D")

	# 1) 前门：从门口看向驾驶区（中控台应只占左侧）
	player.reparent(body, false)
	var free := Camera3D.new()
	free.fov = 88.0
	free.near = 0.03
	body.add_child(free)
	free.current = true
	free.position = Vector3(1.02, 1.62, -5.35)
	free.look_at(body.global_transform * Vector3(0.85, 1.20, -3.20))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v7_front_door.png")

	# 2) 后门：从门口看向车厢（门洞前后不应有座椅）
	free.position = Vector3(1.05, 1.62, 2.55)
	free.look_at(body.global_transform * Vector3(0.10, 1.25, 0.40))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v7_rear_door.png")
	free.queue_free()

	# 3) 站牌实时信息特写
	player.reparent(scene, true)
	player.set_physics_process(false)
	var board: Node3D = stop.get_node("SignBoard")
	cam.current = true
	cam.fov = 46.0
	cam.global_position = board.global_position + stop.global_transform.basis.z * 2.6 + Vector3(0.0, 1.72, 0.0)
	cam.look_at(board.global_position + Vector3(0.0, 1.60, 0.0))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v7_stop_live.png")

	# 4) 触屏 UI（虚拟摇杆 + 按钮）
	var layer: CanvasLayer = scene.touch_ui
	if layer == null:
		layer = load("res://scripts/touch_controls.gd").new()
		scene.add_child(layer)
		layer.setup(player, scene)
		scene.touch_ui = layer
	layer.set_action_text("乘车")
	scene.hint_label.text = "摇杆移动 · 右侧拖动转视角 · 跳 / 跑 / 乘车"
	player.set_physics_process(true)
	cam.fov = 78.0
	cam.global_position = transit.spawn_position + Vector3(0.0, 1.62, 0.0)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/v7_touch_ui.png")
	quit()
