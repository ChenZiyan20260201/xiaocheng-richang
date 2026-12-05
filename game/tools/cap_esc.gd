extends SceneTree
## 扶梯专项诊断截图：SHOT_OUT 指定目录

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out == "":
		out = "/tmp/shots_esc"
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.near = 0.06
	cam.current = true
	var views := [
		["e1_down_top", Vector3(6.0, -2.30, 6.6), Vector3(-2.0, -4.0, 2.2)],
		["e2_top_side", Vector3(6.5, -2.20, -1.6), Vector3(-2.0, -3.8, 2.0)],
		["e3_bottom", Vector3(-8.0, -8.60, 6.2), Vector3(-2.0, -8.6, 2.0)],
		["e4_bottom_up", Vector3(-8.5, -8.40, 2.2), Vector3(-3.0, -6.8, 2.2)],
		["e5_hole_top", Vector3(0.0, 1.20, 2.2), Vector3(0.0, -9.0, 2.0)],
		["e6_hole_oblique", Vector3(9.0, 0.60, 8.0), Vector3(-2.0, -6.0, 2.0)],
		["e7_stair", Vector3(2.5, -7.70, -6.0), Vector3(-4.0, -6.2, -2.4)],
		["e8_route", Vector3(4.0, -2.55, 4.0), Vector3(10.6, -2.55, 4.6)],
		["e9_name", Vector3(2.0, -2.60, -1.0), Vector3(10.8, -2.60, -1.2)],
	]

	for v in views:
		cam.global_position = base + v[1]
		cam.look_at(base + v[2])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.save_png("%s/%s.png" % [out, v[0]])
		print("saved ", v[0])
	quit()
