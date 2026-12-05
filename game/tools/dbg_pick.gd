extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	var base: Vector3 = st.global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = base + Vector3(0.0, 1.3, 21.0)
	cam.look_at(base + Vector3(0.0, -6.0, 19.0))
	cam.current = true
	var space: PhysicsDirectSpaceState3D = st.get_world_3d().direct_space_state
	await RenderingServer.frame_post_draw
	for sy in [0.2, 0.35, 0.5, 0.65, 0.8]:
		for sx in [0.5]:
			var o: Vector3 = cam.project_ray_origin(Vector2(1280 * sx, 720 * sy))
			var d: Vector3 = cam.project_ray_normal(Vector2(1280 * sx, 720 * sy))
			var q := PhysicsRayQueryParameters3D.create(o, o + d * 80.0)
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				print("sy=", sy, " sx=", sx, " 无命中(看到天空/空洞)")
			else:
				print("sy=", sy, " sx=", sx, " 命中=", hit.collider.name, " 点=", hit.position)
	quit()
