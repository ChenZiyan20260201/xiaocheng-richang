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
	await process_frame
	await process_frame
	var cur: Camera3D = root.get_viewport().get_camera_3d()
	print("current cam=", cur.global_position if cur else "NULL", " mine=", cam.global_position)
	for n in _all(scene):
		if n is CanvasLayer or (n is Control and (n as Control).anchor_right > 0.9 and (n as Control).anchor_bottom > 0.9):
			print("overlay? ", n.name, " class=", n.get_class(), " vis=", n.visible)
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
