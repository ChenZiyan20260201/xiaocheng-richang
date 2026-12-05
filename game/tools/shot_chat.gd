extends SceneTree
## v2.1.0 效果图：房间聊天记录 / 聊天输入框 / 主菜单局域网房间列表
func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String, out: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name)


func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var net: Node = root.get_node_or_null("/root/Net")
	if net != null:
		net.host(34567, "阿豆")
	await create_timer(0.3).timeout
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	scene.get_node("City").set("cull_radius", 100000.0)
	scene.call("_push_chat", "· 小城阿花 加入了房间")
	scene.call("_push_chat", "小城阿花：这站台门上的线路图终于看得清了")
	scene.call("_push_chat", "图书馆常客：一起去坐 1 号线？")
	scene.call("_push_chat", "阿豆：等我，屏蔽门开了")
	await create_timer(0.4).timeout
	await _shot("net_chat", out)

	scene.call("_open_chat")
	await create_timer(0.3).timeout
	var inp: LineEdit = scene.get("_chat_input")
	if inp != null:
		inp.text = "马上来，我在 3 号门"
	await _shot("net_chat_input", out)
	scene.call("_close_chat")

	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await create_timer(1.0).timeout
	menu.call("_open_multiplayer")
	await create_timer(2.0).timeout
	var rooms: Node = menu.get("_rooms_box")
	print("菜单房间按钮数 = ", rooms.get_child_count() if rooms != null else -1)
	await _shot("net_menu_rooms", out)
	quit()
