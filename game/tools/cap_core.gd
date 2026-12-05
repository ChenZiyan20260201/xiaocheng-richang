extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.near = 0.06
	cam.current = true
	var views := [
		["core_top", Vector3(1.0, -1.2, 6.0), Vector3(-4.0, -7.5, 0.0)],
		["core_side", Vector3(-2.0, -4.0, 12.0), Vector3(-4.0, -5.0, 0.6)],
		["stair_face", Vector3(-1.0, -5.2, 3.6), Vector3(-6.0, -6.6, -2.5)],
	]
	for v in views:
		cam.global_position = base + (v[1] as Vector3)
		cam.look_at(base + (v[2] as Vector3), Vector3.UP)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.save_png("/tmp/shots2/%s.png" % v[0])
		print("saved ", v[0])
	quit()
