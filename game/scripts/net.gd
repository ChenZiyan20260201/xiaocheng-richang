extends Node
## 联机核心：ENet 主机/客户端、玩家表、世界快照（地铁/公交位置）
## 设计取舍：位置由各客户端自己算，主机只做转发；车辆状态由主机定时广播，客户端跟随后修正。

signal players_changed
signal notice(text: String)
signal state_received(id: int, pos: Vector3, yaw: float, moving: bool)
signal world_received(data: Dictionary)
signal chat_received(id: int, text: String)
signal room_list_changed(rooms: Array)

const PORT := 34567
const DISCOVERY_PORT := 34568   # 局域网找房间用的广播端口（UDP）
const MAX_PLAYERS := 8

var mode := "off"                # off / host / client
var my_name := "玩家"
var my_color := Color(0.36, 0.68, 0.95)
var players := {}                # id -> {"name": String, "color": Color}
var last_error := ""
var connecting_ip := ""

# --- 局域网发现
var _beacon: PacketPeerUDP = null
var _beacon_timer := 0.0
var _listen: PacketPeerUDP = null
var _rooms := {}                # "ip:port" -> {"ip","name","players","port","seen"}
var _room_dirty := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_online() -> bool:
	return mode != "off"


func _process(delta: float) -> void:
	if mode == "host":
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = 1.0
			_send_beacon()
	poll_discovery(delta)


# ---------------------------------------------------------------- 局域网发现
func _send_beacon() -> void:
	if _beacon == null:
		_beacon = PacketPeerUDP.new()
		_beacon.set_broadcast_enabled(true)
	var payload := JSON.stringify({
		"app": "xcrc",
		"name": my_name,
		"players": players.size(),
		"port": PORT,
	})
	var bytes := payload.to_utf8_buffer()
	# 广播给局域网，再补一份回环，方便同一台机器开两个窗口自测
	_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_beacon.put_packet(bytes)
	_beacon.set_dest_address("127.0.0.1", DISCOVERY_PORT)
	_beacon.put_packet(bytes)


func start_discovery() -> String:
	"""打开局域网房间列表（主菜单「多人模式」面板里调用）"""
	_rooms.clear()
	_room_dirty = true
	if _listen != null:
		return ""
	_listen = PacketPeerUDP.new()
	var err := _listen.bind(DISCOVERY_PORT)
	if err != OK:
		_listen = null
		return "局域网搜索端口 %d 打不开（可能被别的程序占用）" % DISCOVERY_PORT
	return ""


func stop_discovery() -> void:
	if _listen != null:
		_listen.close()
		_listen = null
	_rooms.clear()


func poll_discovery(delta: float) -> void:
	if _listen == null:
		return
	while _listen.get_available_packet_count() > 0:
		var raw := _listen.get_packet()
		var ip := _listen.get_packet_ip()
		var info = JSON.parse_string(raw.get_string_from_utf8())
		if typeof(info) != TYPE_DICTIONARY or String(info.get("app", "")) != "xcrc":
			continue
		var port: int = int(info.get("port", PORT))
		var rname := String(info.get("name", "房主"))
		# 同一个房间可能同时从回环和真实地址收到广播，按「房名+端口」合并，优先真实地址
		var key := "%s#%d" % [rname, port]
		if _rooms.has(key) and ip.begins_with("127."):
			continue
		_rooms[key] = {
			"ip": ip,
			"port": port,
			"name": rname,
			"players": int(info.get("players", 1)),
			"seen": Time.get_ticks_msec(),
		}
		_room_dirty = true
	var now := Time.get_ticks_msec()
	for key in _rooms.keys():
		if now - int(_rooms[key]["seen"]) > 4000:
			_rooms.erase(key)
			_room_dirty = true
	if _room_dirty:
		_room_dirty = false
		room_list_changed.emit(room_list())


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


func local_ip() -> String:
	var best := ""
	for addr in IP.get_local_addresses():
		if addr.begins_with("127.") or ":" in addr:
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
		if best == "":
			best = addr
	return best if best != "" else "127.0.0.1"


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
	players_changed.emit()
	notice.emit("房间已建立 · 端口 %d" % port)
	return ""


func join(ip: String, port: int = PORT, player_name: String = "") -> String:
	leave()
	if player_name != "":
		my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		last_error = "连接失败（错误码 %d）" % err
		return last_error
	multiplayer.multiplayer_peer = peer
	mode = "client"
	connecting_ip = ip
	players = {}
	notice.emit("正在连接 %s:%d …" % [ip, port])
	return ""


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "off"
	players.clear()
	connecting_ip = ""
	players_changed.emit()


# ---------------------------------------------------------------- 连接事件
func _on_connected() -> void:
	players[multiplayer.get_unique_id()] = {"name": my_name, "color": my_color}
	_register.rpc_id(1, my_name, my_color)
	notice.emit("已连上房主")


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
	last_error = "连不上 %s（房主没开房 / IP 不对 / 防火墙拦了）" % connecting_ip
	mode = "off"
	multiplayer.multiplayer_peer = null
	notice.emit(last_error)


func _on_server_disconnected() -> void:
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
