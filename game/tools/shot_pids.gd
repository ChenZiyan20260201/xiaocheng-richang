extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	for v in [["15_pids", Vector3(8.0, -8.10, 1.2), Vector3(13.4, -6.45, 5.98)],
			["21_pids_wide", Vector3(4.0, -7.90, -2.2), Vector3(14.0, -6.9, 4.0)],
			["22_cpids", Vector3(0.0, -3.05, 2.0), Vector3(0.0, -3.60, 6.35)],
			["23_pids_front", Vector3(13.4, -6.72, 2.30), Vector3(13.4, -6.72, 5.98)]]:
		cam.global_position = base + v[1]
		cam.look_at(base + v[2])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
		print("saved ", v[0])
	quit()
