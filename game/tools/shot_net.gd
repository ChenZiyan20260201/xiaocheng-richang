extends SceneTree
## 联机效果图：开房 + 放两个远端小人在身边，从侧后方取景
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var net: Node = root.get_node_or_null("/root/Net")
	if net != null:
		net.host(34567, "阿豆")
	await create_timer(0.3).timeout
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	scene.get_node("City").set("cull_radius", 100000.0)

	var player: Node3D = scene.get_node("Player")
	var base: Vector3 = player.global_position
	var rp_script: Script = load("res://scripts/remote_player.gd")
	var spots := [
		[Vector3(-1.9, 0.05, -2.2), Color(0.95, 0.55, 0.42), "小城阿花", 0.9],
		[Vector3(1.6, 0.05, -3.0), Color(0.45, 0.85, 0.62), "图书馆常客", -0.7],
	]
	for sp in spots:
		var rp: Node3D = rp_script.new()
		scene.add_child(rp)
		rp.setup(String(sp[2]), sp[1])
		rp.apply_state(base + (sp[0] as Vector3) + Vector3(0.0, 0.0, 0.0), float(sp[3]), true, true)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62.0
	cam.current = true
	cam.global_position = base + Vector3(-5.4, 2.10, 3.6)
	cam.look_at(base + Vector3(0.4, 1.40, -2.2))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/net_scene.png" % out)
	print("saved net_scene")

	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await create_timer(1.2).timeout
	menu.call("_open_multiplayer")
	await create_timer(0.4).timeout
	var cam2 := Camera3D.new()
	root.add_child(cam2)
	cam2.name = "ShotCam2"
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/net_menu.png" % out)
	print("saved net_menu")
	quit()
