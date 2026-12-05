extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var cam := Camera3D.new()
	root3d.add_child(cam)
	cam.position = Vector3(0, 0, 6)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	var a := Label3D.new()
	a.text = "ABC 正面0"
	a.pixel_size = 0.01
	a.position = Vector3(-1.5, 0.5, 0)
	root3d.add_child(a)
	var b := Label3D.new()
	b.text = "ABC 转180"
	b.pixel_size = 0.01
	b.position = Vector3(1.5, 0.5, 0)
	b.rotation_degrees.y = 180
	root3d.add_child(b)
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/label_probe.png")
	quit()
