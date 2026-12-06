extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(4.0).timeout
	var city = scene.get_node("City") if scene.has_node("City") else null
	print("city children=", city.get_child_count() if city else -1)
	if city:
		for ch in city.get_children():
			if ch is Node3D:
				var p: Vector3 = ch.global_position
				if p.distance_to(Vector3(-306,0,-70)) < 45.0:
					print("near: ", ch.name, " pos=", p, " kids=", ch.get_child_count())
	quit()
