extends SceneTree
## 联机握手自检（不加载游戏场景，只看网络层）：
##   CHECKMODE=host godot --headless --path . -s tools/check_connect.gd
##   CHECKMODE=join godot --headless --path . -s tools/check_connect.gd
var Net: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Net = root.get_node_or_null("/root/Net")
	var mode := OS.get_environment("CHECKMODE")
	if mode == "host":
		var err := String(Net.host(34567, "房主甲"))
		print("CONN host err='%s' ip=%s mode=%s" % [err, Net.local_ip(), Net.mode])
		await create_timer(10.0).timeout
		print("CONN host players=%d" % Net.players.size())
		quit()
		return
	Net.connect_result.connect(func(ok: bool, msg: String) -> void:
		print("CONN join result ok=%s mode=%s msg='%s'" % [str(ok), Net.mode, msg]))
	var err2 := String(Net.join("127.0.0.1", 34567, "客人乙"))
	print("CONN join returned '%s' mode=%s" % [err2, Net.mode])
	await create_timer(4.0).timeout
	print("CONN join players=%d myid=%d" % [Net.players.size(), int(Net.my_id())])
	Net.send_chat("握手测试")
	await create_timer(1.0).timeout
	quit()
