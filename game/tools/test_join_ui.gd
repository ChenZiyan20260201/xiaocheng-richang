extends SceneTree
## 主菜单「局域网房间」点一下能不能直接进：
##   NETMODE=host …（开房等 25 秒）   NETMODE=menu …（开菜单 → 等房间出现 → 点第一个 → 看是否连上）
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var net: Node = root.get_node_or_null("/root/Net")
	if net == null:
		print("JOINTEST 无 Net")
		quit()
		return
	if OS.get_environment("NETMODE") == "host":
		print("JOINTEST host err=", net.host(34567, "房主阿豆"))
		await create_timer(25.0).timeout
		quit()
		return
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await create_timer(0.6).timeout
	menu.call("_open_multiplayer")
	var btn: Button = null
	for i in 30:
		await create_timer(0.5).timeout
		var box: Node = menu.get("_rooms_box")
		if box != null and box.get_child_count() > 0 and box.get_child(0) is Button:
			btn = box.get_child(0)
			break
	if btn == null:
		print("JOINTEST 没等到房间按钮 FAIL")
		quit()
		return
	print("JOINTEST 点到房间：", btn.text)
	btn.pressed.emit()
	await create_timer(2.5).timeout
	print("JOINTEST mode=%s players=%d FAIL?%s" % [String(net.mode), net.players.size(), str(net.mode != "client" or net.players.size() < 2)])
	print("JOINTEST RESULT: %s" % ("PASS" if net.mode == "client" and net.players.size() >= 2 else "FAIL"))
	quit()
