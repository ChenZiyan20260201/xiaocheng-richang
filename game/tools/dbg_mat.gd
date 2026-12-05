extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var p: Vector3 = st.global_position + Vector3(-5.0, -7.0, 1.0)
	var found: Array = []
	for n in _all(st):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			if mi.global_position.distance_to(p) < 3.0:
				found.append(mi)
	found.sort_custom(func(a, b): return a.global_position.distance_to(p) < b.global_position.distance_to(p))
	for mi in found.slice(0, 14):
		var mat: Material = mi.material_override
		var desc := "?"
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			desc = "std %s metal=%.2f" % [str(sm.albedo_color), sm.metallic]
		elif mat is ShaderMaterial:
			desc = "shader %s" % str((mat as ShaderMaterial).get_shader_parameter("base_color"))
		print("%.2f %s %s size=%s" % [mi.global_position.distance_to(p), mi.global_position, desc, str(mi.get_aabb().size)])
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
