extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var tr: MetroTrain = scene.get_node("Metro").trains[0]
	_walk(tr, tr)

func _walk(n: Node, tr: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			var aabb: AABB = mi.get_aabb()
			var box: Vector3 = aabb.size
			var gp: Vector3 = mi.global_position
			if box.x > 3.0 or box.z > 3.0:
				var m: Material = mi.material_override
				if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
					m = mi.mesh.surface_get_material(0)
				var col := Color.MAGENTA
				var nm := "?"
				if m is StandardMaterial3D:
					col = (m as StandardMaterial3D).albedo_color
					nm = "std"
				elif m is ShaderMaterial:
					nm = "shader"
				print("BIG %s size=(%.1f,%.1f,%.1f) localpos=(%.2f,%.2f,%.2f) mat=%s col=%s" % [mi.name, box.x, box.y, box.z, mi.position.x, mi.position.y, mi.position.z, nm, col])
		_walk(c, tr)
