extends SceneTree
## 第一人称巡检：模拟玩家在街上 / 楼梯 / 站厅 / 站台看到的样子

func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_OUT") + "/" + name + ".png")


func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.auto_transit = false
	await create_timer(1.8).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var player: CharacterBody3D = scene.get_node("Player")
	var cam: Camera3D = player.get_node("Camera3D")
	player.set_control_enabled(false)

	# 1 街面：站在出入口正前方看雨棚
	player.global_position = st.global_transform * Vector3(0.0, 0.2, 30.0)
	player.rotation.y = 0.0
	cam.rotation.x = -0.02
	await _shot("fp_entrance")

	# 2 楼梯口向下看
	player.global_position = st.global_transform * Vector3(0.0, 0.1, 21.6)
	player.rotation.y = 0.0
	cam.rotation.x = -0.35
	await _shot("fp_stairs")

	# 3 站厅闸机前
	player.global_position = st.global_transform * Vector3(0.0, MetroStation.CONCOURSE_Y + 0.1, 9.2)
	player.rotation.y = 0.0
	cam.rotation.x = -0.05
	await _shot("fp_gates")

	# 4 站厅看核心筒
	player.global_position = st.global_transform * Vector3(6.4, MetroStation.CONCOURSE_Y + 0.1, -1.0)
	player.rotation.y = PI * 0.5
	cam.rotation.x = -0.15
	await _shot("fp_core")

	# 5 站台上，列车停靠 + 屏蔽门开
	var tr: MetroTrain = metro.trains[0]
	tr.x = float(st.position.x)
	tr.state = "dwell"
	tr.dwell_timer = 999.0
	tr._door_open = 1.0
	tr._door_target = 1.0
	tr._apply_transform()
	st.set_screen_doors(true)
	await create_timer(0.8).timeout
	player.global_position = st.global_transform * Vector3(-4.0, MetroStation.PLATFORM_Y + 0.1, 0.5)
	player.rotation.y = -PI * 0.5
	cam.rotation.x = -0.05
	await _shot("fp_platform")

	# 6 从站台看车门（正对开门）
	player.global_position = st.global_transform * Vector3(0.0, MetroStation.PLATFORM_Y + 0.1, 2.6)
	player.rotation.y = PI
	cam.rotation.x = -0.05
	await _shot("fp_door")
	quit()
