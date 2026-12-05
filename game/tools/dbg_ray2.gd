extends SceneTree

func _initialize() -> void:
	var scn: PackedScene = load("res://scenes/game/game.tscn")
	var root_node := scn.instantiate()
	root.add_child(root_node)
	await process_frame
	await process_frame
	var cam := Camera3D.new()
	root_node.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = Vector3(4.4, -2.55, 4.6)
	cam.look_at(Vector3(-4.0, -3.2, 0.6), Vector3.UP)
	await process_frame
	var o: Vector3 = cam.project_ray_origin(Vector2(900, 470))
	var n: Vector3 = cam.project_ray_normal(Vector2(900, 470))
	print("origin=", o, " dir=", n)
	var all_mesh := _all_mesh(root_node)
	print("meshes=", all_mesh.size())
	var hits: Array = []
	var shown := 0
	for mi in all_mesh:
		var bb: AABB = mi.global_transform * mi.get_aabb()
		var t: float = _ray_aabb(o, n, bb)
		if shown < 3:
			print("DBG bb=", bb, " t=", t)
			shown += 1
		if t > 0.05:
			hits.append({"t": t, "pos": bb.get_center(), "size": bb.size, "name": str(mi.name)})
	print("hits=", hits.size())
	hits.sort_custom(func(a, b): return a["t"] < b["t"])
	for i in mini(6, hits.size()):
		var h: Dictionary = hits[i]
		print("t=%.2f center=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) %s" % [h["t"], h["pos"].x, h["pos"].y, h["pos"].z, h["size"].x, h["size"].y, h["size"].z, h["name"]])
	quit()

func _ray_aabb(o: Vector3, d: Vector3, bb: AABB) -> float:
	var tmin := -1e9
	var tmax := 1e9
	for i in 3:
		var oi: float = o.x if i == 0 else (o.y if i == 1 else o.z)
		var di: float = d.x if i == 0 else (d.y if i == 1 else d.z)
		var lo: float = bb.position.x if i == 0 else (bb.position.y if i == 1 else bb.position.z)
		var hs: float = bb.size.x if i == 0 else (bb.size.y if i == 1 else bb.size.z)
		var hi: float = lo + hs
		if absf(di) < 1e-6:
			if oi < lo or oi > hi:
				return -1.0
		else:
			var t1: float = (lo - oi) / di
			var t2: float = (hi - oi) / di
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
	if tmax < tmin or tmax < 0.0:
		return -1.0
	return maxf(tmin, 0.0)

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
