extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var player: CharacterBody3D = scene.get_node("Player")
	player.global_position = st.global_position + Vector3(0.0, 0.3, 20.8)
	player.velocity = Vector3.ZERO
	await create_timer(0.4).timeout
	var cam: Camera3D = player.get_node("Camera3D")
	player.rotation.y = 0.0
	Input.action_press("move_up")
	for i in 300:
		await physics_frame
		if i % 15 == 0:
			var l: Vector3 = st.to_local(player.global_position)
			var cols := []
			for k in player.get_slide_collision_count():
				var c := player.get_slide_collision(k)
				var col: Object = c.get_collider()
				cols.append((col.name if col else "?") + " n=" + str(c.get_normal().snapped(Vector3(0.1,0.1,0.1))))
			print("t=%.2f local=(%.2f,%.2f,%.2f) floor=%s %s" % [i/60.0, l.x, l.y, l.z, player.is_on_floor(), ", ".join(cols)])
	Input.action_release("move_up")
	quit()
