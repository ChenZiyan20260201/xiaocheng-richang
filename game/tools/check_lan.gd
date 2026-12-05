extends SceneTree
## 局域网找房自检：
##   CHECKMODE=beacon godot --headless --path . -s tools/check_lan.gd   # 假房主，持续发广播
##   CHECKMODE=scan   godot --headless --path . -s tools/check_lan.gd   # 真·找房
##   CHECKMODE=failjoin godot --headless --path . -s tools/check_lan.gd # 连不存在的房
var Net: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Net = root.get_node_or_null("/root/Net")
	if Net == null:
		print("LANTEST 没有 Net 节点")
		quit()
		return
	var mode := OS.get_environment("CHECKMODE")
	if mode == "beacon":
		var sock := PacketPeerUDP.new()
		sock.set_broadcast_enabled(true)
		var payload := JSON.stringify({"app": "xcrc", "kind": "beacon", "name": "假房主", "players": 2, "port": 34567})
		for i in range(8):
			sock.set_dest_address("127.0.0.1", 34568)
			sock.put_packet(payload.to_utf8_buffer())
			await create_timer(0.5).timeout
		print("LANTEST beacon sent")
		quit()
		return
	if mode == "failjoin":
		Net.connect_result.connect(func(ok: bool, msg: String) -> void:
			print("LANTEST failjoin ok=%s mode=%s msg=%s" % [str(ok), Net.mode, msg]))
		var t0 := Time.get_ticks_msec()
		var err := String(Net.join("127.0.0.1", 34599, "测试"))
		print("LANTEST join returned '%s' mode=%s" % [err, Net.mode])
		await create_timer(9.0).timeout
		print("LANTEST after %.1fs mode=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, Net.mode])
		quit()
		return
	# scan
	Net.room_list_changed.connect(func(rooms: Array) -> void:
		print("LANTEST rooms_changed %d" % rooms.size()))
	var err := String(Net.start_discovery())
	print("LANTEST ips=%s hint=%s discovery_err='%s'" % [str(Net.local_ips()), Net.address_hint(), err])
	await create_timer(4.0).timeout
	var rooms: Array = Net.room_list()
	print("LANTEST rooms=%d" % rooms.size())
	for r in rooms:
		print("  room %s:%d %s %d人" % [String(r["ip"]), int(r["port"]), String(r["name"]), int(r["players"])])
	Net.stop_discovery()
	quit()
