extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	var views := [
		["ent_far", Vector3(-9.0, 6.5, 40.0), Vector3(0.0, 1.0, 24.0)],
		["ent_eye", Vector3(0.0, 1.65, 26.0), Vector3(0.0, -2.0, 17.0)],
		["ent_mouth", Vector3(0.0, 1.65, 21.5), Vector3(0.0, -3.2, 13.0)],
		["ent_plaza", Vector3(11.0, 1.7, 34.0), Vector3(0.0, 1.6, 24.0)],
	]
	for v in views:
		cam.global_position = base + v[1]
		cam.look_at(base + v[2])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.save_png("/tmp/mv_%s.png" % v[0])
		print("saved ", v[0])
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
