extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.5).timeout
	var town = scene.get_node("Neighborhood")
	var player: CharacterBody3D = scene.get_node("Player")
	var office = town.office
	print("lifts=", office.lifts.size())
	var lift: Lift = office.lifts[0]
	print("status0=", lift.status_text())
	# 站到 1F 电梯厅
	player.set_control_enabled(false)
	player.global_position = office.to_global(Vector3(lift.cx, office.fy(1) + 0.10, 3.6))
	player.velocity = Vector3.ZERO
	await create_timer(0.6).timeout
	var hit = town.nearest(player.global_position)
	print("nearest=", hit.get("kind", "none"), " hint=", hit.get("hint", ""))
	town.try_interact()
	await create_timer(1.2).timeout
	print("after call status=", lift.status_text(), " door=", lift._door)
	# 走进轿厢
	player.global_position = office.to_global(Vector3(lift.cx, office.fy(1) + 0.10, 1.6))
	player.velocity = Vector3.ZERO
	await create_timer(0.5).timeout
	print("inside=", lift.contains(player.global_position), " player y=", player.global_position.y)
	var hit2 = town.nearest(player.global_position)
	print("nearest inside=", hit2.get("kind", "none"), " hint=", hit2.get("hint", ""))
	town.try_interact()
	await create_timer(0.4).timeout
	if town.floor_ui.is_open():
		town.floor_ui._on_pick(5)
	await create_timer(0.8).timeout
	print("door closed? ", lift._door, " state=", lift.state)
	for i in 40:
		await create_timer(0.4).timeout
		if lift.at_floor == 5 and lift._door > 0.9:
			break
	print("arrived=", lift.at_floor, " status=", lift.status_text(), " door=", lift._door)
	print("player y=", player.global_position.y, " expect=", office.fy(5), " inside=", lift.contains(player.global_position))
	quit()
