extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(4.0).timeout
	for c in scene.get_children():
		if c.get("tower") != null:
			var lift = c.tower.lifts[0]
			var d: Dictionary = lift._doors[18]
			for b in d["bodies"]:
				print("door18 pos=", b.global_position, " layer=", b.collision_layer, " shapes=", b.get_child_count(), " visible=", b.visible)
			print("lift pos=", lift.global_position, " door18 floor_y=", lift.floor_y(18))
			print("ray from outside=", scene.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(lift.to_global(Vector3(lift.cx, lift.floor_y(18)+1.1, 3.6)), lift.to_global(Vector3(lift.cx, lift.floor_y(18)+1.1, 2.9)))))
	quit()
