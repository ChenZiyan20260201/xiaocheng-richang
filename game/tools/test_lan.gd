extends SceneTree
## 局域网房间发现自检：
##   NETMODE=host xvfb-run -a godot --path . -s tools/test_lan.gd   （开一个房间并一直广播）
##   NETMODE=scan xvfb-run -a godot --path . -s tools/test_lan.gd   （只搜索，打印找到的房间）
var Net: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var net: Node = root.get_node_or_null("/root/Net")
	if net == null:
		print("LANTEST 没有 Net 节点")
		quit()
		return
	Net = net
	if OS.get_environment("NETMODE") == "host":
		var err: String = Net.host(34567, "房主阿豆")
		if err != "":
			print("LANTEST 开房失败 ", err)
		else:
			print("LANTEST HOST 已开房，开始广播")
			await create_timer(25.0).timeout
	else:
		var e: String = Net.start_discovery()
		if e != "":
			print("LANTEST 搜索失败 ", e)
			quit()
			return
		await create_timer(3.0).timeout
		var rooms: Array = Net.room_list()
		print("LANTEST SCAN 找到 %d 个房间" % rooms.size())
		for r in rooms:
			print("   %s · %d 人 · %s:%d" % [String(r["name"]), int(r["players"]), String(r["ip"]), int(r["port"])])
		print("LANTEST RESULT: %s" % ("PASS" if not rooms.is_empty() else "FAIL"))
	quit()
