extends SceneTree
## 云栖里出图：外观 / 大堂 / 18F 走道 / 售楼处 / 售楼界面

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(3.0).timeout
	var town: Node = null
	for c in scene.get_children():
		if c.get("tower") != null and c.get("sales") != null:
			town = c
	var tower = town.tower
	var sales = town.sales
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.fov = 62.0
	cam.current = true

	# 1) 街景：从东南高处看售楼处 + 塔楼 + 站台
	cam.global_position = Vector3(-252.0, 26.0, -98.0)
	cam.look_at(Vector3(-306.0, 24.0, -52.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/street.png")

	# 2) 塔楼外观（从中庭空地仰视）
	cam.global_position = Vector3(-330.0, 20.0, -108.0)
	cam.look_at(Vector3(-306.0, 26.0, -30.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/tower.png")

	# 2b) 站在人行道上正对售楼处
	cam.global_position = Vector3(-302.6, 1.75, -62.9)
	cam.look_at(Vector3(-306.6, 2.95, -70.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/shop_front.png")

	# 2c) 站在街上仰看塔楼入口
	cam.global_position = Vector3(-292.0, 1.75, -50.0)
	cam.look_at(Vector3(-308.0, 9.0, -38.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/tower_base.png")

	# 3) 1F 大堂
	var lp: Vector3 = tower.to_global(Vector3(5.6, 1.78, 8.6))
	var la: Vector3 = tower.to_global(Vector3(-1.6, 1.42, 2.4))
	cam.global_position = lp
	cam.look_at(la)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/lobby.png")

	# 4) 18F 走道 + 电梯厅
	var cp: Vector3 = tower.to_global(Vector3(-6.8, tower.fy(18) + 1.72, 5.9))
	var ca: Vector3 = tower.to_global(Vector3(4.0, tower.fy(18) + 1.45, 4.6))
	cam.global_position = cp
	cam.look_at(ca)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/floor18.png")

	# 5) 售楼处内景
	var sp: Vector3 = sales.to_global(Vector3(-3.4, 1.70, 3.4))
	var sa: Vector3 = sales.to_global(Vector3(1.0, 1.25, -2.6))
	cam.global_position = sp
	cam.look_at(sa)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/sales.png")

	# 6) 售楼界面
	town.house_ui.open()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/ui.png")
	print("shots ok")
	quit()
