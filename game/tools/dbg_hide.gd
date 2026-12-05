extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.global_position = base + Vector3(0.0, 1.3, 21.0)
	cam.look_at(base + Vector3(0.0, -6.0, 19.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var c0: Color = _px()
	print("base color = ", c0)
	var kids: Array = st.get_children()
	for i in kids.size():
		var n: Node3D = kids[i]
		if not (n is Node3D):
			continue
		var was: bool = n.visible
		n.visible = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var c: Color = _px()
		n.visible = was
		if absf(c.r - c0.r) + absf(c.g - c0.g) + absf(c.b - c0.b) > 0.05:
			print("改变者 #", i, " ", n.name, " ", n.get_class(), " -> ", c)
	quit()

func _px() -> Color:
	var img: Image = root.get_texture().get_image()
	return img.get_pixel(640, 300)
