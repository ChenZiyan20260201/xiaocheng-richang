extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.6).timeout
	var transit: TransitSystem = scene.get_node("Transit")
	var stop: BusStop = transit.stops[0]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 46.0
	scene.add_child(cam)
	cam.global_position = stop.global_position + Vector3(0.0, 40.0, 0.0)
	cam.look_at(stop.global_position)
	cam.current = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/top_stop.png")

	# 角落俯视
	var corner := Vector3(-56.0, 0.0, -56.0)
	cam.size = 64.0
	cam.global_position = corner + Vector3(0.0, 45.0, 0.0)
	cam.look_at(corner)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/top_corner.png")
	quit()
