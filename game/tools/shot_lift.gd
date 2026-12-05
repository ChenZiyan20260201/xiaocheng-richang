extends SceneTree
## 电梯出图：SHOT_OUT 目录
func _init(): call_deferred("_run")
func _run():
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var town = scene.get_node("Neighborhood")
	var office = town.office
	var player: CharacterBody3D = scene.get_node("Player")
	var lift: Lift = office.lifts[0]
	player.set_control_enabled(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	town.floor_ui.close()
	town.pc_ui.close()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.05
	cam.current = true

	# 1F 厅：门关着，叫梯柱在那儿
	player.global_position = office.to_global(Vector3(-3.4, office.fy(1) + 0.10, 4.6))
	await create_timer(0.5).timeout
	await _shot(office, cam, out, "hall_closed", Vector3(-8.4, 1.62, 8.2), Vector3(-2.9, 1.30, 2.4))

	# 按 E 叫梯 → 门开
	scene._interact()
	for i in 20:
		await create_timer(0.1).timeout
		if lift._door > 0.9:
			break
	await create_timer(0.3).timeout
	await _shot(office, cam, out, "hall_open", Vector3(-7.6, 1.58, 6.4), Vector3(-3.2, 1.30, 2.2))

	# 进轿厢选 33F，到站后从厅里看
	player.global_position = office.to_global(Vector3(lift.cx, office.fy(1) + 0.10, 1.7))
	await create_timer(0.4).timeout
	scene._interact()
	await create_timer(0.3).timeout
	town.floor_ui._on_pick(33)
	var w := 0.0
	while w < 60.0:
		await create_timer(0.2).timeout
		w += 0.2
		if lift.at_floor == 33 and lift._door > 0.9:
			break
	player.global_position = office.to_global(Vector3(lift.cx + 0.9, office.fy(33) + 0.10, 3.4))
	await create_timer(0.5).timeout
	await _shot(office, cam, out, "hall33_open", Vector3(1.6, office.fy(33) + 1.60, 7.6), Vector3(-2.4, office.fy(33) + 1.25, 2.2))

	# 轿厢里往 33F 厅看
	await _shot(office, cam, out, "cab33", Vector3(lift.cx - 0.2, office.fy(33) + 1.55, 2.30),
		Vector3(lift.cx + 0.6, office.fy(33) + 1.05, 8.0))

	# 关门下行，运行中
	lift.go(12)
	await create_timer(2.0).timeout
	player.global_position = office.to_global(Vector3(lift.cx, lift.cab.position.y + 0.10, 1.6))
	await create_timer(0.3).timeout
	var caby: float = lift.cab.position.y
	await _shot(office, cam, out, "cab_run", Vector3(lift.cx, caby + 1.55, 1.05),
		Vector3(lift.cx, caby + 1.05, 6.0))
	print("ok")
	quit()


func _shot(office: Node3D, cam: Camera3D, out: String, name: String, from: Vector3, to: Vector3) -> void:
	cam.global_position = office.to_global(from)
	cam.look_at(office.to_global(to))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name)
