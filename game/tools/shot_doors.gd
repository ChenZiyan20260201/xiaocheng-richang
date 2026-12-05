extends SceneTree
## 让西行列车（dir=-1，停在南侧轨道）停在市图书馆站开门，
## 从站台南侧拍：开门的必须是朝站台这一侧。

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out == "":
		out = "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.get_node("City").set("cull_radius", 100000.0)
	scene.get_node("Metro").set_process(false)
	await create_timer(2.0).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[1]
	var tr: MetroTrain = null
	for t in metro.trains:
		if t.dir < 0:
			tr = t
	tr.x = float(st.position.x)
	tr.state = "dwell"
	tr.dwell_timer = 120.0
	tr._door_target = 1.0
	tr._door_open = 1.0
	tr._apply_transform()
	for t2 in metro.trains:
		t2._animate_doors()
	st.set_screen_doors(true, float(tr.track_side))
	await create_timer(1.2).timeout

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 72.0
	cam.near = 0.06
	cam.current = true
	var base: Vector3 = st.global_position
	cam.global_position = base + Vector3(12.0, MetroStation.PLATFORM_Y + 1.62, -4.3)
	cam.look_at(base + Vector3(12.0, MetroStation.PLATFORM_Y + 1.30, -7.4))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/40_west_train_platform_side.png" % out)

	cam.global_position = base + Vector3(13.4, MetroStation.PLATFORM_Y + 1.62, -3.2)
	cam.look_at(base + Vector3(-6.0, MetroStation.PLATFORM_Y + 1.40, -4.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/41_west_train_along.png" % out)
	print("saved west-door shots")
	quit()
