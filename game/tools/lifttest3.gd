extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var town = scene.get_node("Neighborhood")
	var office = town.office
	var lift: Lift = office.lifts[0]
	var p = scene.get_node("Player")
	p.set_control_enabled(false)
	print("CAB z range world:", office.to_global(Vector3(lift.cx, 0, 0.1)), office.to_global(Vector3(lift.cx, 0, 2.7)))
	lift.go(5)
	for i in 40:
		await create_timer(0.3).timeout
		if lift.at_floor == 5 and lift._door > 0.95: break
	print("door floor=", lift._door_floor, " door=", lift._door, " at=", lift.at_floor)
	for f in [4,5,6]:
		var d: Dictionary = lift._doors[f]
		var b: Array = d["bodies"]
		print("floor", f, " L=", (b[0] as Node3D).position, " R=", (b[1] as Node3D).position)
	print("cab pos=", lift.cab.position, " cabinet children=", lift.cab.get_child_count())
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	cam.global_position = office.to_global(Vector3(1.6, office.fy(5) + 1.6, 7.2))
	cam.look_at(office.to_global(Vector3(-3.0, office.fy(5) + 1.2, 2.4)))
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/hall5.png" % OS.get_environment("SHOT_OUT"))
	print("shot ok")
	quit()
