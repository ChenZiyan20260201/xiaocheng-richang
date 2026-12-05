extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(2.0).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var tr: MetroTrain = metro.trains[0]
	tr.x = float(st.position.x)
	tr.state = "dwell"
	tr.dwell_timer = 999.0
	tr._door_open = 1.0
	tr._door_target = 1.0
	tr._apply_transform()
	await create_timer(0.8).timeout
	scene.get_node("Player").set_control_enabled(false)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	scene.add_child(cam)
	cam.current = true
	cam.global_position = tr.body_transform() * Vector3(-6.2, 1.60, tr.platform_side_sign() * 0.55)
	cam.look_at(tr.body_transform() * Vector3(8.0, 1.32, -0.2))
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/one.png")
	quit()
