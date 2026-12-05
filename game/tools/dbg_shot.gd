extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var office = scene.get_node("Neighborhood").office
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 50.0; cam.current = true
	# 17F 厅正对两樘门
	cam.global_position = office.to_global(Vector3(-2.9, office.fy(17) + 1.62, 8.0))
	cam.look_at(office.to_global(Vector3(-2.9, office.fy(17) + 2.1, 2.4)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/hall_pair.png")
	# 轿厢内部
	var lift: Lift = office.lifts[0]
	lift.go(17)
	var w := 0.0
	while w < 40.0:
		await create_timer(0.2).timeout
		w += 0.2
		if lift.at_floor == 17 and lift._door > 0.9:
			break
	cam.global_position = office.to_global(Vector3(lift.cx, lift.cab.position.y + 1.55, 2.25))
	cam.look_at(office.to_global(Vector3(lift.cx, lift.cab.position.y + 2.05, 0.2)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/cab_display2.png")
	print("ok")
	quit()
