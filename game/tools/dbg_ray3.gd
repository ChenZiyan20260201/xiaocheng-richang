extends SceneTree

func _initialize() -> void:
	var scn: PackedScene = load("res://scenes/game/game.tscn")
	var root_node := scn.instantiate()
	root.add_child(root_node)
	await create_timer(2.0).timeout
	var metro: Node = root_node.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position
	print("base=", base)
	var cam := Camera3D.new()
	root_node.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = base + Vector3(4.4, -2.55, 4.6)
	cam.look_at(base + Vector3(-4.0, -3.2, 0.6), Vector3.UP)
	await process_frame
	var o: Vector3 = cam.project_ray_origin(Vector2(900, 470))
	var n: Vector3 = cam.project_ray_normal(Vector2(900, 470))
	var all_mesh := _all_mesh(root_node)
	var t := 0.2
	while t < 30.0:
		var p: Vector3 = o + n * t
		var names: Array = []
		for mi in all_mesh:
			var bb: AABB = mi.global_transform * mi.get_aabb()
			if bb.has_point(p):
				names.append("%s@%s#%s" % [mi.name, str(bb.get_center().snapped(Vector3(0.1,0.1,0.1))), str(bb.size.snapped(Vector3(0.1,0.1,0.1)))])
				if names.size() >= 4:
					break
		if not names.is_empty():
			print("t=%.2f p=%s  %s" % [t, str(p.snapped(Vector3(0.1,0.1,0.1))), " | ".join(names)])
			break
		t += 0.2
	quit()

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
