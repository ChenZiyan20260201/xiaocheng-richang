extends SceneTree

func _initialize() -> void:
	var scn: PackedScene = load("res://scenes/game/game.tscn")
	var root_node := scn.instantiate()
	root.add_child(root_node)
	await process_frame
	await process_frame
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = Vector3(4.4, -2.55, 4.6)
	cam.look_at(Vector3(-4.0, -3.2, 0.6), Vector3.UP)
	await process_frame
	var vp := root.get_viewport()
	print("vp size=", vp.get_visible_rect().size)
	for py in [440, 470, 500, 530]:
		for px in [700, 850, 1000, 1150]:
			var o: Vector3 = cam.project_ray_origin(Vector2(px, py))
			var n: Vector3 = cam.project_ray_normal(Vector2(px, py))
			var q := PhysicsRayQueryParameters3D.create(o, o + n * 60.0)
			var hit: Dictionary = root_node.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				print("px=%d py=%d MISS" % [px, py])
			else:
				print("px=%d py=%d hit=%s at=%s" % [px, py, str(hit.get("collider")), str((hit.get("position") as Vector3).snapped(Vector3(0.01,0.01,0.01)))])
	quit()
