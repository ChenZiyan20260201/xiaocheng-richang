extends SceneTree

func _initialize() -> void:
	var scn: PackedScene = load("res://scenes/game/game.tscn")
	var root_node := scn.instantiate()
	root.add_child(root_node)
	await process_frame
	var st: Node = root_node.find_child("MetroStation*", true, false)
	if st == null:
		for c in root_node.get_children():
			if c.name.begins_with("Metro"):
				st = c
	print("station=", st)
	var found := 0
	for mi in _all_mesh(root_node):
		var bb: AABB = mi.global_transform * mi.get_aabb()
		var cpos := bb.get_center()
		if true:
			if bb.size.x > 2.5 or bb.size.z > 2.5:
				print("MESH pos=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f) mat=%s" % [cpos.x,cpos.y,cpos.z,bb.size.x,bb.size.y,bb.size.z, str(mi.material_override)])
				found += 1
	print("found=", found)
	quit()

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
