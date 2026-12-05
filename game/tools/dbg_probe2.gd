extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var base: Vector3 = st.global_position
	# 找一个台阶 mesh
	var tread: MeshInstance3D = null
	for n in st.get_children():
		if n is MeshInstance3D and absf((n as MeshInstance3D).global_position.y + 0.3) < 0.02:
			tread = n
			break
	if tread != null:
		print("tread surfaces=", tread.mesh.get_surface_count(), " vis_range_end=", tread.visibility_range_end,
			" layers=", tread.layers, " cast_shadow=", tread.cast_shadow, " visible=", tread.is_visible_in_tree(),
			" mat=", tread.material_override.get_class(), " draw=", tread.get_aabb())
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(1, 0, 0)
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var probe := Geo.box(st, Vector3(8.8, 0.3, 0.414), Vector3(0.0, -0.3, 21.2), red)
	print("probe pos=", probe.global_position)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.global_position = base + Vector3(0.0, 1.3, 21.0)
	cam.look_at(base + Vector3(0.0, -6.0, 19.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("/tmp/probe2.png")
	for y in [200, 300, 400, 500]:
		print("px y=", y, " = ", img.get_pixel(640, y))
	quit()
