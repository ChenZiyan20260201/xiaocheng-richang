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
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = base + Vector3(4.4, -2.55, 4.6)
	cam.look_at(base + Vector3(-4.0, -3.2, 0.6), Vector3.UP)
	await process_frame
	var all_mesh := _all_mesh(st)
	print("station meshes=", all_mesh.size())
	for px in [760, 900, 1100]:
		var o: Vector3 = cam.project_ray_origin(Vector2(px, 470))
		var n: Vector3 = cam.project_ray_normal(Vector2(px, 470))
		var t := 0.3
		while t < 30.0:
			var p: Vector3 = o + n * t
			var found: Array = []
			for mi in all_mesh:
				var bb: AABB = mi.global_transform * mi.get_aabb()
				if bb.has_point(p):
					found.append("%s size=%s c=%s mat=%s" % [mi.get_path(), str(mi.get_aabb().size.snapped(Vector3(0.01,0.01,0.01))), str((bb.get_center() - base).snapped(Vector3(0.1,0.1,0.1))), str(mi.material_override)])
					if found.size() >= 3:
						break
			if not found.is_empty():
				print("px=%d t=%.2f local=%s" % [px, t, str((p - base).snapped(Vector3(0.1,0.1,0.1)))])
				for f in found:
					print("   ", f)
				break
			t += 0.25
	quit()

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
