extends SceneTree
## 在出入口/广场范围里向下打射线，找出没有碰撞的「洞」

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position
	var space := st.get_world_3d().direct_space_state
	var holes: Array = []
	var z := 8.0
	while z <= 24.0:
		var x := -8.0
		while x <= 8.0:
			var p: Vector3 = base + Vector3(x, 4.0, z)
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -40, 0))
			q.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				holes.append(Vector3(x, 0.0, z))
			x += 0.5
		z += 0.5
	print("holes=", holes.size())
	var s := ""
	for h in holes:
		s += "(%.1f,%.1f) " % [h.x, h.z]
	print(s)
	quit()
