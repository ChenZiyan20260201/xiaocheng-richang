extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	scene.get_node("Player").set_control_enabled(false)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	scene.add_child(cam)
	cam.current = true
	var base: Vector3 = st.global_position
	cam.global_position = base + Vector3(0.0, 1.9, 25.5)
	cam.look_at(base + Vector3(0.0, -2.2, 13.0))
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/stairs_free.png")
	quit()
