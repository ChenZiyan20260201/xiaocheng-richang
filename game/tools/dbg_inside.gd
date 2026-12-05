extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var p := Vector3(-36.0, 1.3, -82.0)
	for n in _all(scene):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var xf: Transform3D = mi.global_transform
			var ab: AABB = xf * mi.get_aabb()
			if ab.has_point(p):
				var mat: Material = mi.material_override
				var desc := "?"
				if mat is StandardMaterial3D:
					desc = "std %s" % str((mat as StandardMaterial3D).albedo_color)
				elif mat is ShaderMaterial:
					desc = "shader"
				print("包含相机: ", mi.name, " path=", str(mi.get_path()).substr(0, 90), " size=", ab.size, " center=", ab.get_center(), " ", desc)
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
