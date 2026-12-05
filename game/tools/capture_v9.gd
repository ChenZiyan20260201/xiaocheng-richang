extends SceneTree
## v9 地铁截图巡检

func _initialize() -> void:
	_run.call_deferred()


func _shot(cam: Camera3D, out: String, name: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	if out == "":
		out = "/tmp"
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(2.0).timeout

	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var player: CharacterBody3D = scene.get_node("Player")
	player.set_control_enabled(false)

	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	scene.add_child(cam)
	cam.current = true
	var base: Vector3 = st.global_position

	cam.global_position = base + Vector3(-11.0, 1.75, 31.0)
	cam.look_at(base + Vector3(0.0, 2.2, 18.0))
	await _shot(cam, out, "v9_entrance")

	cam.global_position = base + Vector3(0.0, -1.0, 20.0)
	cam.look_at(base + Vector3(0.0, -4.4, 6.0))
	await _shot(cam, out, "v9_stairs_down")

	cam.global_position = base + Vector3(9.6, -1.6, 9.2)
	cam.look_at(base + Vector3(-6.0, -3.6, -1.0))
	await _shot(cam, out, "v9_concourse")

	cam.global_position = base + Vector3(10.6, -2.1, -3.2)
	cam.look_at(base + Vector3(-4.0, -4.6, 1.2))
	await _shot(cam, out, "v9_concourse_core")

	var tr: MetroTrain = metro.trains[0]
	tr.x = float(st.position.x)
	tr.state = "dwell"
	tr.dwell_timer = 999.0
	tr._door_open = 1.0
	tr._door_target = 1.0
	tr._apply_transform()
	await create_timer(1.0).timeout

	cam.global_position = base + Vector3(-21.0, -7.6, -3.4)
	cam.look_at(base + Vector3(8.0, -8.8, 1.0))
	await _shot(cam, out, "v9_platform")

	cam.global_position = base + Vector3(-14.0, -7.3, 3.6)
	cam.look_at(base + Vector3(6.0, -8.2, 6.6))
	await _shot(cam, out, "v9_platform_train")

	cam.global_position = base + Vector3(12.0, -8.2, -2.2)
	cam.look_at(base + Vector3(-6.0, -7.4, 0.4))
	await _shot(cam, out, "v9_platform_core")

	cam.global_position = tr.body_transform() * Vector3(-6.2, 1.60, tr.platform_side_sign() * 0.55)
	cam.look_at(tr.body_transform() * Vector3(8.0, 1.32, -0.2))
	await _shot(cam, out, "v9_train_inside")

	cam.global_position = tr.body_transform() * Vector3(1.5, 1.62, 0.0)
	cam.look_at(tr.body_transform() * Vector3(20.0, 1.1, 0.0))
	await _shot(cam, out, "v9_train_inside2")

	cam.global_position = base + Vector3(-16.0, -7.5, 11.0)
	cam.look_at(base + Vector3(-2.0, -8.2, 7.9))
	await _shot(cam, out, "v9_train_outside")

	cam.global_position = base + Vector3(-30.0, -7.6, -1.0)
	cam.look_at(base + Vector3(-70.0, -8.6, -5.0))
	await _shot(cam, out, "v9_tunnel")
	quit()
