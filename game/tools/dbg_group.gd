extends SceneTree
## 打印指定索引区间的网格信息

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var range_s: String = OS.get_environment("IDX")
	var i0 := int(range_s.split("..")[0])
	var i1 := int(range_s.split("..")[1])
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var meshes := _all_mesh(st)
	print("total=", meshes.size())
	for i in range(i0, mini(i1, meshes.size())):
		var mi: MeshInstance3D = meshes[i]
		var bb: AABB = mi.get_aabb()
		var m: Material = mi.material_override
		var col := Color(0, 0, 0)
		var em := Color(0, 0, 0)
		var alpha := 1.0
		if m is StandardMaterial3D:
			col = (m as StandardMaterial3D).albedo_color
			em = (m as StandardMaterial3D).emission
			alpha = (m as StandardMaterial3D).albedo_color.a
		print("%d size=%s c=%s col=(%.2f,%.2f,%.2f,%.2f) em=(%.2f,%.2f,%.2f) rot=%s" % [i, str(bb.size.snapped(Vector3(0.01,0.01,0.01))), str(mi.position.snapped(Vector3(0.1,0.1,0.1))), col.r, col.g, col.b, alpha, em.r, em.g, em.b, str(mi.rotation_degrees.snapped(Vector3(0.1,0.1,0.1)))])
	quit()

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
