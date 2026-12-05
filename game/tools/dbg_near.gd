extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var p := Vector3(-36.0, 0.6, -82.0)
	var found: Array = []
	for n in _all(scene):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var d: float = mi.global_position.distance_to(p)
			if d < 7.0:
				found.append([d, mi])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for e in found:
		var mi: MeshInstance3D = e[1]
		var mat: Material = mi.material_override
		var desc := ""
		if mat is StandardMaterial3D:
			desc = "std %s" % str((mat as StandardMaterial3D).albedo_color)
		elif mat is ShaderMaterial:
			var sm := mat as ShaderMaterial
			desc = "shader %s base=%s" % [sm.shader.resource_path, str(sm.get_shader_parameter("base_color"))]
		print("%.2f  %s  pos=%s  aabb=%s  %s" % [e[0], mi.name, mi.global_position, str(mi.get_aabb().size), desc])
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
