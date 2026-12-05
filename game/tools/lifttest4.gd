extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var out: String = OS.get_environment("SHOT_OUT")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var town = scene.get_node("Neighborhood")
	var office = town.office
	var lift: Lift = office.lifts[0]
	scene.get_node("Player").set_control_enabled(false)
	lift.go(5)
	for i in 40:
		await create_timer(0.3).timeout
		if lift.at_floor == 5 and lift._door > 0.95: break
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 68.0
	# 正面看两樘门
	cam.global_position = office.to_global(Vector3(-2.9, office.fy(5) + 1.55, 9.5))
	cam.look_at(office.to_global(Vector3(-2.9, office.fy(5) + 1.3, 2.4)))
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/front5.png" % out)
	# 轿厢里朝外
	cam.global_position = office.to_global(Vector3(lift.cx, office.fy(5) + 1.55, 2.35))
	cam.look_at(office.to_global(Vector3(lift.cx + 0.4, office.fy(5) + 1.15, 9.0)))
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/inside5.png" % out)
	# 关门运行中，从轿厢里看
	lift.go(12)
	await create_timer(1.4).timeout
	cam.global_position = office.to_global(Vector3(lift.cx, lift.cab.position.y + 1.55, 0.9))
	cam.look_at(office.to_global(Vector3(lift.cx, lift.cab.position.y + 1.0, 6.0)))
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/run.png" % out)
	print("ok cab y=", lift.cab.position.y, " state=", lift.state)
	quit()
