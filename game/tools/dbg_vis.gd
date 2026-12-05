extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	for n in _all(st):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			if absf(mi.global_position.z + 81.2) < 0.3 and absf(mi.global_position.x + 36.0) < 0.3:
				print("mesh pos=", mi.global_position, " visible=", mi.visible, " in_tree_vis=", mi.is_visible_in_tree(),
					" layers=", mi.layers, " aabb=", mi.get_aabb(), " mat=", mi.material_override,
					" mesh=", mi.mesh, " parent=", mi.get_parent().name)
				break
	var body: Node = st.get_node("EntranceBody")
	print("body children meshes: ", body.get_child_count(), " visible=", body.visible)
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
