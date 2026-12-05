extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(2.0).timeout
	var metro = scene.get_node("Metro")
	print("trains=", metro.trains.size(), " stations=", metro.stations.size())
	for t in metro.trains:
		print(t.name, " x=", t.x, " dir=", t.dir, " state=", t.state, " speed=", t.speed,
			" stop=", t.stop_index, " door=", t._door_open, " init=", t._initialised,
			" phys_process=", t.is_physics_processing(), " z=", t.track_z)
	for i in 8:
		await create_timer(1.0).timeout
		var s := ""
		for t in metro.trains:
			s += "%s[x=%.1f st=%s v=%.1f door=%.2f] " % [t.name.left(5), t.x, t.state, t.speed, t._door_open]
		print(i, " ", s)
	quit()
