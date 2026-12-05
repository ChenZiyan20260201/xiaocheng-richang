extends SceneTree
func _init(): call_deferred("_run")
func _run():
	# 第一次：从家里走到街道某处，记下站位后退出
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var town = scene.get_node("Neighborhood")
	var player: CharacterBody3D = scene.get_node("Player")
	print("spawn1 y=", player.global_position.y, " resumed=", scene._resumed, " zone=", town.zone_info(player.global_position))
	player.global_position = Vector3(-300.0, 0.30, -70.0)
	player.velocity = Vector3.ZERO
	await create_timer(1.6).timeout
	scene._track_last()
	scene.get_node("/root/Profile").save_profile()
	print("saved last=", scene.get_node("/root/Profile").last_pos, " zone=", scene.get_node("/root/Profile").last_zone)
	scene.queue_free()
	await create_timer(0.5).timeout
	# 第二次：重开场景，应当接着上次的位置
	var scene2: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene2)
	await create_timer(2.0).timeout
	var p2: CharacterBody3D = scene2.get_node("Player")
	print("spawn2 pos=", p2.global_position, " resumed=", scene2._resumed)
	quit()
