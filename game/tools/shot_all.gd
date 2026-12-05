extends SceneTree
## 一次性输出地铁各视角截图：SHOT_OUT 指定目录

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out == "":
		out = "/tmp/shots"
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	scene.get_node("City").set("cull_radius", 100000.0)  # 截图时关掉远景裁剪
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	var views := [
		["01_street", Vector3(-10.0, 6.0, 44.0), Vector3(0.0, 2.2, 26.0)],
		["02_entrance", Vector3(0.0, 1.65, 27.0), Vector3(0.0, -2.0, 17.0)],
		["03_mouth", Vector3(0.0, 1.60, 21.6), Vector3(0.0, -3.4, 13.0)],
		["04_landing", Vector3(0.0, -2.0, 17.0), Vector3(0.0, -4.1, 10.6)],
		["05_concourse", Vector3(3.2, -2.52, 9.8), Vector3(-1.0, -3.6, 2.0)],
		["06_gates", Vector3(-8.2, -2.55, 8.9), Vector3(2.0, -3.3, 6.6)],
		["07_route", Vector3(6.4, -2.55, 6.2), Vector3(10.4, -2.55, 4.6)],
		["08_core", Vector3(5.6, -2.55, 6.4), Vector3(-5.0, -4.6, 0.8)],
		["09_platform", Vector3(-25.5, -7.95, 2.4), Vector3(4.0, -8.4, 1.4)],
		["10_doors", Vector3(4.0, -7.95, -1.5), Vector3(4.0, -8.6, 6.0)],
		["11_wall", Vector3(6.0, -7.95, 2.2), Vector3(6.0, -8.5, -6.0)],
		["12_endwall", Vector3(-22.0, -7.95, 1.8), Vector3(-31.0, -8.3, 1.8)],
		["13_core_side", Vector3(-1.0, -7.95, 3.2), Vector3(-9.0, -8.3, 0.0)],
		["14_ceiling", Vector3(6.0, -7.95, 0.4), Vector3(12.0, -6.3, 0.8)],
		["15_pids", Vector3(8.0, -8.10, 1.2), Vector3(13.4, -6.45, 5.98)],
		["16_esc_up", Vector3(2.6, -2.62, 0.6), Vector3(-9.0, -7.4, 0.6)],
		["17_esc_down", Vector3(-9.4, -8.65, 1.6), Vector3(2.2, -2.9, 1.6)],
		["18_route_board", Vector3(4.6, -2.45, 4.6), Vector3(10.6, -2.35, 4.6)],
		["19_name_wall", Vector3(-2.0, -2.45, -1.3), Vector3(-12.0, -2.30, -1.3)],
		["20_entrance_top", Vector3(9.0, 3.4, 30.0), Vector3(0.0, -0.6, 18.0)],
		["21_pids_wide", Vector3(4.0, -7.90, -2.2), Vector3(14.0, -6.9, 4.0)],
		["22_cpids", Vector3(0.0, -3.05, 2.6), Vector3(0.0, -3.45, 6.35)],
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
