extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var base: Vector3 = st.global_position
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(1, 0, 0)
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.global_position = base + Vector3(0.0, 1.2, 19.5)
	cam.look_at(base + Vector3(0.0, -1.2, 15.0))
	# 正前方 1.2m 放个红块
	var fwd: Vector3 = (base + Vector3(0.0, -1.2, 15.0) - cam.global_position).normalized()
	Geo.box(st, Vector3(1.0, 1.0, 1.0), (cam.global_position + fwd * 1.2) - base, red)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("/tmp/probe3.png")
	for p in [Vector2(640, 360), Vector2(640, 500), Vector2(640, 200)]:
		print("px ", p, " = ", img.get_pixel(int(p.x), int(p.y)))
	quit()
