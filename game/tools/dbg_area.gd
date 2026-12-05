extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var pos: Vector3 = st.global_transform * Vector3(0.0, 0.1, 21.6)
	print("player pos ", pos, " st origin ", st.global_position, " rot ", st.rotation_degrees)
	# 附近可见网格
	var found := 0
	for n in _all(st):
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var d: float = mi.global_position.distance_to(pos)
			if d < 3.5:
				found += 1
				if found < 12:
					print("  mesh ", mi.name, " at ", mi.global_position.snapped(Vector3(0.1,0.1,0.1)))
	print("meshes within 3.5m: ", found)
	# 向下射线
	var space: PhysicsDirectSpaceState3D = st.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 2.0, pos + Vector3.DOWN * 8.0)
	var hit: Dictionary = space.intersect_ray(q)
	print("ray down hit: ", hit.get("collider"), " at ", hit.get("position"))
	quit()

func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out
