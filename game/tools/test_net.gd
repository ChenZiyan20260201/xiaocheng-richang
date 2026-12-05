extends SceneTree
## 联机自检：一个进程当房主，一个进程当客户端，各自打印玩家数、远端位置、列车 x。
##   NETMODE=host xvfb-run -a godot --path . -s tools/test_net.gd
##   NETMODE=join NETIP=127.0.0.1 xvfb-run -a godot --path . -s tools/test_net.gd
var Net: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var net: Node = root.get_node_or_null("/root/Net")
	if net == null:
		print("NETTEST 没有 Net 自动加载节点")
		quit()
		return
	Net = net
	var mode: String = OS.get_environment("NETMODE")
	var err: String = ""
	if mode == "host":
		err = String(Net.host(34567, "房主阿豆"))
	else:
		err = String(Net.join(OS.get_environment("NETIP"), 34567, "客人小城"))
	if err != "":
		print("NETTEST 建链失败 ", err)
		quit()
		return
	await create_timer(0.4).timeout
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(6.0).timeout

	Net.chat_received.connect(func(id: int, text: String) -> void:
		print("CHATTEST 收到 %d: %s" % [id, text]))
	if mode != "host":
		Net.send_chat("你好，我是客人小城")
	else:
		Net.send_chat("房主在此")
	var avatars: Dictionary = scene.get("_avatars")
	print("NETTEST mode=%s players=%d avatars=%d myid=%d" % [
		String(Net.mode), Net.players.size(), avatars.size(), int(Net.my_id())])
	for id in Net.players.keys():
		print("  玩家 %d = %s" % [int(id), String(Net.players[id].get("name", "?"))])

	var ids: Array = avatars.keys()
	var first := Vector3.ZERO
	if not ids.is_empty():
		first = (avatars[ids[0]] as Node3D).global_position
	# 客户端的人自己把玩家挪 6 米，房主那边应该看到远端跟着走
	if mode != "host":
		var pl: Node3D = scene.get_node("Player")
		pl.global_position += Vector3(6.0, 0.0, 0.0)
	await create_timer(2.0).timeout
	if not ids.is_empty():
		var moved: float = first.distance_to((avatars[ids[0]] as Node3D).global_position)
		print("NETTEST 远端 %d 位移 %.2f m（客户端挪了 6 m）" % [int(ids[0]), moved])

	var metro: Node = scene.get("metro")
	if metro != null:
		var xs: Array = []
		for tr in metro.get("trains"):
			xs.append("%.1f" % float(tr.x))
		print("NETTEST 列车 x = %s" % str(xs))

	print("NETTEST DONE")
	quit()
