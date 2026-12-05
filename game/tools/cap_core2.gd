extends SceneTree
## 隐藏可疑网格后再出图：HIDE_MODE=soffit|glass|rail

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var mode: String = OS.get_environment("HIDE_MODE")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position
	var hidden := 0
	for mi in _all_mesh(st):
		var bb: AABB = mi.get_aabb()
		var sz: Vector3 = bb.size
		var hide := false
		if mode == "soffit" and sz.z > 3.5 and sz.y > 0.4 and sz.y < 0.9 and sz.x > 8.0:
			hide = true
		elif mode == "glass" and sz.z < 0.2 and sz.y > 0.3 and sz.x > 5.0:
			hide = true
		elif mode == "rail" and sz.x > 10.0 and sz.y < 0.15:
			hide = true
		if hide:
			mi.visible = false
			hidden += 1
	print("hidden=", hidden, " mode=", mode)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = base + Vector3(1.0, -1.2, 6.0)
	cam.look_at(base + Vector3(-4.0, -7.5, 0.0), Vector3.UP)
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shots2/core_%s.png" % mode)
	quit()

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
