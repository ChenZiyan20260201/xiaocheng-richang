extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.0).timeout
	var city = scene.get_node("City")
	var transit = scene.get_node("Transit")
	print("extent=", city.city_extent(), " street_start_z=", city.street_start_z(), " pitch=", city.block_size + city.road_width)
	print("spawn=", transit.spawn_position)
	for s in transit.stops:
		print("busstop ", s.name, " ", s.global_position)
	print("player=", scene.get_node("Player").global_position)
	quit()
