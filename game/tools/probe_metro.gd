extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var player: CharacterBody3D = scene.get_node("Player")
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var orig: Vector3 = st.global_position
	print("station origin ", orig)
	for z in [-3.0, -1.0, 0.0, 1.0, 3.0]:
		for x in [-10.0, 0.0, 10.0]:
			var p: Vector3 = orig + Vector3(x, -7.0, z)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, -6.0, 0), 255, [player.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			print("platform x=%.0f z=%.0f -> %s" % [x, z, str(hit.get("position", "MISS"))])
	# 站厅
	for pz in [-2.0, 0.0, 5.0, 9.0]:
		var p: Vector3 = orig + Vector3(-8.0, -2.5, pz)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -4.0, 0), 255, [player.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		print("concourse z=%.0f -> %s" % [pz, str(hit.get("position", "MISS"))])
	# 阶梯
	for sz in [21.0, 18.0, 14.0, 11.5]:
		var p: Vector3 = orig + Vector3(0.0, 1.0, sz)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p + Vector3(0, -6.0, 0), 255, [player.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		print("stairs z=%.1f -> %s" % [sz, str(hit.get("position", "MISS"))])
	quit()
