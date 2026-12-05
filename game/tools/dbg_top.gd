extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.global_position = Vector3(-36.0, 1.3, -82.0)
	cam.look_at(Vector3(-36.0, -6.0, -84.0))
	await RenderingServer.frame_post_draw
	var c0: Color = _px()
	print("base ", c0)
	for n in scene.get_children():
		if n is Node3D or n is Node:
			var was: bool = n.visible if n is Node3D else true
			if n is Node3D:
				(n as Node3D).visible = false
			else:
				n.process_mode = Node.PROCESS_MODE_DISABLED
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			print("hide ", n.name, " -> ", _px())
			if n is Node3D:
				(n as Node3D).visible = was
			else:
				n.process_mode = Node.PROCESS_MODE_INHERIT
	quit()

func _px() -> Color:
	return root.get_texture().get_image().get_pixel(640, 360)
