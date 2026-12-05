extends Node
## 联机核心：ENet 主机/客户端、玩家表、世界快照（地铁/公交位置）
## 设计取舍：位置由各客户端自己算，主机只做转发；车辆状态由主机定时广播，客户端跟随后修正。
## 局域网发现：房主每秒广播一次；找房的一方除了听广播，还会对同网段逐个单播探测（很多路由器会丢广播）。

signal players_changed
signal notice(text: String)
signal state_received(id: int, pos: Vector3, yaw: float, moving: bool)
signal world_received(data: Dictionary)
signal chat_received(id: int, text: String)
signal room_list_changed(rooms: Array)
## 连接结果：ok=true 才算真连上，ok=false 带原因（超时 / 端口不通 / 网页版不支持）
signal connect_result(ok: bool, message: String)

const PORT := 34567
const DISCOVERY_PORT := 34568   # 局域网找房间用的广播端口（UDP）
const MAX_PLAYERS := 8
const CONNECT_TIMEOUT := 6.0

var mode := "off"                # off / host / connecting / client
var my_name := "玩家"
var my_color := Color(0.36, 0.68, 0.95)
var players := {}                # id -> {"name": String, "color": Color}
var last_error := ""
var connecting_ip := ""

# --- 局域网发现
var _beacon: PacketPeerUDP = null
var _beacon_timer := 0.0
var _listen: PacketPeerUDP = null          # 常驻 34568：收广播 / 收探测
var _probe_sock: PacketPeerUDP = null      # 临时端口：收「探测应答」的单播
var _rooms := {}                # "ip:port" -> {"ip","name","players","port","seen"}
var _room_dirty := false
var _discovery_active := false
var _probe_timer := 0.0
var _connect_left := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_online() -> bool:
	return mode == "host" or mode == "client"


func _process(delta: float) -> void:
	if mode == "host":
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = 1.0
			_send_beacon()
	elif mode == "connecting":
		_connect_left -= delta
		if _connect_left <= 0.0:
			_fail_connect("连不上 %s（%d 秒没回应：房主没开房、IP/端口不对，或两台不在同一个 Wi-Fi）" % [connecting_ip, int(CONNECT_TIMEOUT)])
	poll_discovery(delta)
	if _discovery_active:
		_probe_timer -= delta
		if _probe_timer <= 0.0:
			_probe_timer = 3.0
			_probe_lan()


# ---------------------------------------------------------------- 本机地址
## 列出能用来说「来连我」的局域网 IPv4，优先 192.168 / 10 / 172.16-31，排除回环、链路本地
func local_ips() -> Array:
	var out: Array = []
	var others: Array = []
	for info in IP.get_local_interfaces():
		var ifname := String(info.get("name", "")).to_lower()
		if ifname == "lo" or ifname.begins_with("rmnet") or ifname.begins_with("dummy"):
			continue
		for raw_addr in info.get("addresses", []):
			var addr := String(raw_addr)
			if addr.count(".") != 3 or addr.begins_with("127.") or addr.begins_with("169.254.") or addr == "0.0.0.0":
				continue
			if _is_private(addr):
				if not out.has(addr):
					out.append(addr)
			elif not others.has(addr):
				others.append(addr)
	if out.is_empty():
		# 接口名拿不到时退回全量列表，规则同上
		for raw_addr in IP.get_local_addresses():
			var addr := String(raw_addr)
			if addr.count(".") != 3 or addr.begins_with("127.") or addr.begins_with("169.254.") or addr == "0.0.0.0":
				continue
			if _is_private(addr) and not out.has(addr):
				out.append(addr)
	out.append_array(others)
	return out


func _is_private(addr: String) -> bool:
	if addr.begins_with("192.168.") or addr.begins_with("10."):
		return true
	if addr.begins_with("172."):
		var second := int(addr.split(".")[1])
		return second >= 16 and second <= 31
	return false


func local_ip() -> String:
	var ips := local_ips()
	return String(ips[0]) if not ips.is_empty() else "127.0.0.1"


## 给玩家看的一行地址；一个都没有时说明原因
func address_hint() -> String:
	var ips := local_ips()
	if ips.is_empty():
		if OS.has_feature("web"):
			return "网页版没有局域网权限，联机请用 Windows / Android 客户端"
		return "没拿到局域网地址：手机请先连 Wi-Fi（不是流量），并确认装的是 2.4.2 之后的客户端"
	return "本机地址 %s（端口 %d）" % [", ".join(ips), PORT]


# ---------------------------------------------------------------- 局域网发现
func _ensure_beacon() -> PacketPeerUDP:
	if _beacon == null:
		_beacon = PacketPeerUDP.new()
		_beacon.set_broadcast_enabled(true)
	return _beacon


func _beacon_payload() -> PackedByteArray:
	return JSON.stringify({
		"app": "xcrc",
		"kind": "beacon",
		"name": my_name,
		"players": players.size(),
		"port": PORT,
	}).to_utf8_buffer()


func _send_beacon() -> void:
	var sock := _ensure_beacon()
	var bytes := _beacon_payload()
	# 全网广播 + 每个网段的定向广播 + 回环（同机双开自测）
	for target in _broadcast_targets():
		sock.set_dest_address(String(target), DISCOVERY_PORT)
		sock.put_packet(bytes)


func _broadcast_targets() -> Array:
	var out: Array = ["255.255.255.255", "127.0.0.1"]
	for ip in local_ips():
		var parts := String(ip).split(".")
		if parts.size() == 4:
			var bcast := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if not out.has(bcast):
				out.append(bcast)
	return out


## 房主收到「找房探测」后单播回一份，比广播可靠
func _reply_beacon(to_ip: String, to_port: int) -> void:
	var sock := _ensure_beacon()
	sock.set_dest_address(to_ip, to_port)
	sock.put_packet(_beacon_payload())


## 对每个同网段 1..254 逐个单播探测，绕开路由器丢广播
func _probe_lan() -> void:
	if _probe_sock == null:
		_probe_sock = PacketPeerUDP.new()
		_probe_sock.set_broadcast_enabled(true)
		var err := _probe_sock.bind(0)
		if err != OK:
			_probe_sock = null
			return
	var back_port := _probe_sock.get_local_port()
	var probe := JSON.stringify({"app": "xcrc", "kind": "probe", "back": back_port}).to_utf8_buffer()
	for ip in local_ips():
		var parts := String(ip).split(".")
		if parts.size() != 4:
			continue
		var prefix := "%s.%s.%s." % [parts[0], parts[1], parts[2]]
		for h in range(1, 255):
			var target := prefix + str(h)
			if target == String(ip):
				continue
			_probe_sock.set_dest_address(target, DISCOVERY_PORT)
			_probe_sock.put_packet(probe)


func _open_listener() -> String:
	if _listen != null:
		return ""
	var sock := PacketPeerUDP.new()
	sock.set_broadcast_enabled(true)
	var err := sock.bind(DISCOVERY_PORT, "*")
	if err != OK:
		return "局域网搜索端口 %d 打不开（可能被别的程序占用，或多个实例同时开着）" % DISCOVERY_PORT
	_listen = sock
	return ""


func start_discovery() -> String:
	"""打开局域网房间列表（主菜单「多人模式」面板里调用）"""
	_rooms.clear()
	_room_dirty = true
	_discovery_active = true
	_probe_timer = 0.0
	var err := _open_listener()
	if err != "":
		return err
	return ""


func stop_discovery() -> void:
	_discovery_active = false
	_rooms.clear()
	_room_dirty = true
	if mode != "host" and _listen != null:
		_listen.close()
		_listen = null
	if _probe_sock != null:
		_probe_sock.close()
		_probe_sock = null


func poll_discovery(delta: float) -> void:
	if _listen != null:
		_drain(_listen)
	if _probe_sock != null:
		_drain(_probe_sock)
	var now := Time.get_ticks_msec()
	for key in _rooms.keys():
		if now - int(_rooms[key]["seen"]) > 4500:
			_rooms.erase(key)
			_room_dirty = true
	if _room_dirty:
		_room_dirty = false
		room_list_changed.emit(room_list())


func _drain(sock: PacketPeerUDP) -> void:
	while sock.get_available_packet_count() > 0:
		var raw := sock.get_packet()
		var ip := sock.get_packet_ip()
		var info = JSON.parse_string(raw.get_string_from_utf8())
		if typeof(info) != TYPE_DICTIONARY or String(info.get("app", "")) != "xcrc":
			continue
		var kind := String(info.get("kind", "beacon"))
		if kind == "probe":
			if mode == "host":
				_reply_beacon(ip, int(info.get("back", DISCOVERY_PORT)))
			continue
		if ip == "" or ip == "0.0.0.0":
			continue
		var port := int(info.get("port", PORT))
		_add_room(ip, port, info)
		_room_dirty = true


func _add_room(ip: String, port: int, info: Dictionary) -> void:
	var key := "%s:%d" % [ip, port]
	_rooms[key] = {
		"ip": ip,
		"port": port,
		"name": String(info.get("name", "房主")).substr(0, 12),
		"players": int(info.get("players", 1)),
		"seen": Time.get_ticks_msec(),
	}
	# 同一台机器既从回环又从真实地址收到，真实地址留下，回环丢掉
	if not ip.begins_with("127."):
		_rooms.erase("127.0.0.1:%d" % port)


func room_list() -> Array:
	var out: Array = []
	for key in _rooms.keys():
		out.append(_rooms[key])
	out.sort_custom(func(a, b): return int(a["players"]) > int(b["players"]))
	return out


func my_id() -> int:
	if mode == "host":
		return 1
	return multiplayer.get_unique_id()


# ---------------------------------------------------------------- 建立 / 加入 / 退出
func host(port: int = PORT, player_name: String = "") -> String:
	leave()
	if player_name != "":
		my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		last_error = "开房失败：端口 %d 可能被占用（错误码 %d）" % [port, err]
		return last_error
	multiplayer.multiplayer_peer = peer
	mode = "host"
	players = {1: {"name": my_name, "color": my_color}}
	# 房主进了游戏也要继续应答找房探测，不然别人搜不到
	if _open_listener() == "":
		_send_beacon()
	notice.emit("房间已建立 · %s:%d" % [local_ip(), port])
	players_changed.emit()
	return ""


func join(ip: String, port: int = PORT, player_name: String = "") -> String:
	leave()
	if OS.has_feature("web"):
		last_error = "网页版没有局域网联机能力，请用 Windows / Android 客户端"
		return last_error
	if player_name != "":
		my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		last_error = "连接失败（错误码 %d）：IP/端口格式不对" % err
		return last_error
	multiplayer.multiplayer_peer = peer
	# 先挂「连接中」，等真握手成功才进游戏，避免进到空房间
	mode = "connecting"
	connecting_ip = ip
	_connect_left = CONNECT_TIMEOUT
	players = {}
	notice.emit("正在连接 %s:%d …" % [ip, port])
	return ""


func _fail_connect(text: String) -> void:
	last_error = text
	connecting_ip = ""
	_connect_left = 0.0
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "off"
	players.clear()
	players_changed.emit()
	connect_result.emit(false, text)
	notice.emit(text)


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "off"
	players.clear()
	connecting_ip = ""
	_connect_left = 0.0
	players_changed.emit()


# ---------------------------------------------------------------- 连接事件
func _on_connected() -> void:
	mode = "client"
	_connect_left = 0.0
	players[multiplayer.get_unique_id()] = {"name": my_name, "color": my_color}
	_register.rpc_id(1, my_name, my_color)
	notice.emit("已连上房主")
	connect_result.emit(true, "")


func _on_peer_connected(id: int) -> void:
	if mode != "host":
		return
	# 先把现有玩家表发给新来的人（他登记后会再同步一次）
	_sync_players.rpc_id(id, players)


func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	if mode == "host":
		_sync_players.rpc(players)
	players_changed.emit()
	if mode == "client" and id == 1:
		notice.emit("房主已关闭房间")
		mode = "off"
		multiplayer.multiplayer_peer = null


func _on_connection_failed() -> void:
	_fail_connect("连不上 %s：端口不通 / 房主没开房（%d 秒内没握手）" % [connecting_ip, int(CONNECT_TIMEOUT)])


func _on_server_disconnected() -> void:
	if mode == "connecting":
		_fail_connect("连不上 %s：对方没有开房" % connecting_ip)
		return
	notice.emit("与房主的连接已断开")
	mode = "off"
	multiplayer.multiplayer_peer = null


# ---------------------------------------------------------------- 玩家表同步
@rpc("any_peer", "reliable")
func _register(player_name: String, color: Color) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.size() >= MAX_PLAYERS + 1:
		return
	players[id] = {"name": player_name, "color": color}
	_sync_players.rpc(players)
	players_changed.emit()


@rpc("authority", "reliable")
func _sync_players(table: Dictionary) -> void:
	players = table
	players_changed.emit()


# ---------------------------------------------------------------- 玩家位姿
## 客户端每 20 Hz 发自己的位置给房主，房主再转发给其他人
var _dbg_sent := 0
var _dbg_got := 0

func send_state(pos: Vector3, yaw: float, moving: bool) -> void:
	_dbg_sent += 1
	if OS.has_environment("NETDEBUG") and _dbg_sent % 40 == 0:
		print("[net] send_state #%d mode=%s pos=%s peers=%d" % [_dbg_sent, mode, str(pos), multiplayer.get_peers().size()])
	if mode == "host":
		_relay_state.rpc(my_id(), pos, yaw, moving)
	elif mode == "client":
		_state.rpc_id(1, pos, yaw, moving)


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, moving: bool) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	_relay_state.rpc(id, pos, yaw, moving)


@rpc("authority", "unreliable_ordered", "call_local")
func _relay_state(id: int, pos: Vector3, yaw: float, moving: bool) -> void:
	_dbg_got += 1
	if OS.has_environment("NETDEBUG") and _dbg_got % 20 == 0:
		print("[net] relay #%d id=%d pos=%s" % [_dbg_got, id, str(pos)])
	state_received.emit(id, pos, yaw, moving)


# ---------------------------------------------------------------- 房间聊天
func send_chat(text: String) -> void:
	var clean: String = text.strip_edges()
	if clean == "" or not is_online():
		return
	clean = clean.substr(0, 120)
	if mode == "host":
		_relay_chat.rpc(my_id(), clean)
	else:
		_chat.rpc_id(1, clean)


@rpc("any_peer", "reliable")
func _chat(text: String) -> void:
	if not multiplayer.is_server():
		return
	_relay_chat.rpc(multiplayer.get_remote_sender_id(), text)


@rpc("authority", "reliable", "call_local")
func _relay_chat(id: int, text: String) -> void:
	chat_received.emit(id, text)


# ---------------------------------------------------------------- 世界（地铁 / 公交）快照
func push_world(data: Dictionary) -> void:
	if mode != "host":
		return
	_world.rpc(data)


@rpc("authority", "reliable")
func _world(data: Dictionary) -> void:
	world_received.emit(data)
