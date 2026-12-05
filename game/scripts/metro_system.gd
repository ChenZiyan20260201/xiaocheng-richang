extends Node3D
class_name MetroSystem
## 1 号线：三座车站 + 双线隧道 + 双向列车，负责屏蔽门、到站信息与上车点查询。

const LINE_Z := -100.6
const STATION_X := [-252.0, 28.0, 308.0]
const BLOCK_CENTER_Z := -84.0   # 出入口正好落在街区正中（城市 10 倍后仍是街区中心）
const STATION_NAMES := ["小城广场", "市图书馆", "滨河公园"]
const LINE_LABEL := "1 号线"

const PLATFORM_Y := -9.6
const TRACK_Y := -10.75
const TRACK_Z := 7.7
const BOX_HALF_X := 32.0
const BOX_HALF_Z := 11.4
const CEIL_Y := -5.85
const LINE_X0 := -500.0
const LINE_X1 := 540.0
const TRAIN_FLOOR_Y := -9.72

var stations: Array = []
var trains: Array = []
var _tunnel: StaticBody3D


func build() -> void:
	_build_tunnel()
	for i in STATION_X.size():
		var st := MetroStation.new()
		st.name = "Station%d" % i
		add_child(st)
		st.setup(i, float(STATION_X[i]), LINE_Z, STATION_NAMES[i], STATION_NAMES)
		stations.append(st)

	var xs: Array = []
	for v in STATION_X:
		xs.append(float(v))
	xs.sort()
	# 上行（+z 轨，向东）与下行（-z 轨，向西）
	var east := MetroTrain.new()
	east.name = "TrainEast"
	add_child(east)
	east.setup(xs, STATION_NAMES, float(xs[0]) - 96.0, 1, LINE_Z + TRACK_Z, TRAIN_FLOOR_Y, 1.0)
	trains.append(east)
	var west := MetroTrain.new()
	west.name = "TrainWest"
	add_child(west)
	west.setup(xs, STATION_NAMES, float(xs[xs.size() - 1]) + 96.0, -1, LINE_Z - TRACK_Z, TRAIN_FLOOR_Y, -1.0)
	trains.append(west)


func _build_tunnel() -> void:
	_tunnel = Geo.solid(self, "Tunnel", 1)
	var spans: Array = []
	var cursor := LINE_X0
	var cuts: Array = []
	for sx in STATION_X:
		cuts.append([float(sx) - BOX_HALF_X, float(sx) + BOX_HALF_X])
	cuts.sort()
	for c in cuts:
		if float(c[0]) > cursor + 0.5:
			spans.append([cursor, float(c[0])])
		cursor = maxf(cursor, float(c[1]))
	if LINE_X1 > cursor + 0.5:
		spans.append([cursor, LINE_X1])

	for sp in spans:
		var x0: float = sp[0]
		var x1: float = sp[1]
		var w: float = x1 - x0
		var cx: float = (x0 + x1) * 0.5
		# 道床底板
		Geo.slab(self, _tunnel, Vector3(w, 0.4, BOX_HALF_Z * 2.0), Vector3(cx, TRACK_Y - 0.2, LINE_Z), _concrete())
		# 两侧隧道墙
		for side in [-1.0, 1.0]:
			Geo.slab(self, _tunnel, Vector3(w, CEIL_Y - TRACK_Y, 0.4),
				Vector3(cx, (CEIL_Y + TRACK_Y) * 0.5, LINE_Z + side * BOX_HALF_Z), _tunnel_wall())
		# 顶板
		Geo.slab(self, _tunnel, Vector3(w, 0.4, BOX_HALF_Z * 2.0), Vector3(cx, CEIL_Y + 0.2, LINE_Z), Geo.mat("mt_ceil", Color(0.40, 0.41, 0.42), 0.92, 0.0, Color(0.18, 0.19, 0.20), 0.25))
		# 两轨之间的分隔墙（把上下行分开，并作为电缆廊道）
		Geo.slab(self, _tunnel, Vector3(w, 0.5, 2.0), Vector3(cx, TRACK_Y + 0.25, LINE_Z), _concrete())
		for side in [-1.0, 1.0]:
			Geo.box(self, Vector3(w, 0.20, 0.36), Vector3(cx, TRACK_Y + 0.62, LINE_Z + side * 0.95), _cable())
		# 隧道照明与疏散指示
		var count: int = maxi(1, int(w / 13.0))
		for i in count:
			var lx: float = x0 + (float(i) + 0.5) * w / float(count)
			Geo.light_strip(self, Vector3(0.9, 0.10, 0.30), Vector3(lx, CEIL_Y - 0.16, LINE_Z))
			if i % 2 == 0:
				Geo.omni(self, Vector3(lx, CEIL_Y - 0.9, LINE_Z), Color(1.0, 0.86, 0.62), 0.9, 9.0)
			for side in [-1.0, 1.0]:
				Geo.box(self, Vector3(0.34, 0.34, 0.06), Vector3(lx, PLATFORM_Y + 1.9, LINE_Z + side * (BOX_HALF_Z - 0.26)),
					Geo.mat("mt_exit", Color(0.10, 0.48, 0.26), 0.5, 0.0, Color(0.10, 0.55, 0.28), 1.4))
	# 钢轨（全线连续）
	for side in [-1.0, 1.0]:
		for rz in [-0.72, 0.72]:
			Geo.box(self, Vector3(LINE_X1 - LINE_X0, 0.14, 0.09),
				Vector3((LINE_X0 + LINE_X1) * 0.5, TRACK_Y + 0.33, LINE_Z + side * TRACK_Z + rz), _rail())
	# 隧道两端封头 + 信号灯
	for end in [LINE_X0, LINE_X1]:
		Geo.box(self, Vector3(0.5, CEIL_Y - TRACK_Y, BOX_HALF_Z * 2.0),
			Vector3(end + (0.25 if end < 0 else -0.25), (CEIL_Y + TRACK_Y) * 0.5, LINE_Z), _concrete())
		for side in [-1.0, 1.0]:
			Geo.box(self, Vector3(0.16, 0.16, 0.16),
				Vector3(end + (0.5 if end < 0 else -0.5), TRACK_Y + 2.2, LINE_Z + side * TRACK_Z),
				Geo.mat("mt_signal", Color(0.85, 0.12, 0.10), 0.3, 0.0, Color(1.0, 0.12, 0.10), 3.0))


func _concrete() -> StandardMaterial3D:
	return Geo.mat("mt_tunnel", Color(0.34, 0.35, 0.36), 0.94)


func _tunnel_wall() -> StandardMaterial3D:
	return Geo.mat("mt_tunnel_wall", Color(0.40, 0.41, 0.42), 0.85)


func _cable() -> StandardMaterial3D:
	return Geo.mat("mt_cable", Color(0.12, 0.13, 0.14), 0.7)


func _rail() -> StandardMaterial3D:
	return Geo.mat("st_rail", Color(0.62, 0.63, 0.66), 0.28, 0.9)


# ---------------------------------------------------------------- 每帧：屏蔽门 + 到站信息
func _process(_delta: float) -> void:
	for st in stations:
		var train: MetroTrain = null
		for tr in trains:
			if tr.dwelling_at(float(st.position.x)):
				train = tr
				break
		st.set_screen_doors(train != null, float(train.track_side) if train != null else 0.0)
		# 门楣导向牌的箭头 / 终点站跟着这条轨道上那列车当前的开行方向
		for sd in [-1.0, 1.0]:
			for tr in trains:
				if is_equal_approx(float(tr.track_side), sd):
					st.set_face_direction(sd, int(tr.dir))
					break
		var sx: float = float(st.position.x)
		for side in [-1, 1]:
			st.set_pids(side, _pids_rows(sx, float(side)), "")


func _headway() -> float:
	## 单列车往返一趟的间隔（用作「次班 / 三班」的预计）
	var span: float = LINE_X1 - LINE_X0
	return 2.0 * span / MetroTrain.CRUISE + float(stations.size()) * MetroTrain.DWELL


func _eta_seconds(sx: float, side: float) -> float:
	var track: float = LINE_Z + side * TRACK_Z
	for tr in trains:
		if absf(tr.track_z - track) > 0.5:
			continue
		if tr.dwelling_at(sx):
			return 0.0
		var v: float = maxf(tr.speed, 7.0)
		var d: float = (sx - tr.x) * float(tr.dir)
		if d >= -2.0:
			return maxf(d, 0.0) / v
		return (2.0 * (LINE_X1 - LINE_X0) + d) / v + 20.0
	return -1.0


func _min_text(sec: float) -> String:
	if sec < 0.0:
		return "--"
	if sec <= 30.0:
		return "进站中"
	return "%d 分钟" % maxi(int(sec / 60.0), 1)


func _eta_text(sx: float, side: float) -> String:
	var eta: float = _eta_seconds(sx, side)
	if eta <= 0.01:
		return "已到站"
	return _min_text(eta)


func _eta_tint(sx: float, side: float) -> Color:
	var eta: float = _eta_seconds(sx, side)
	if eta <= 0.01:
		return Color(0.04, 0.40, 0.18)
	if eta <= 30.0:
		return Color(0.72, 0.34, 0.02)
	return Color(0.06, 0.16, 0.36)


func _pids_rows(sx: float, side: float) -> Array:
	## 三行：本侧下一班 / 对侧下一班 / 本侧再下一班
	## 行尾圆形徽标是该行列车所在站台号（1 号 / 2 号），不再整屏都写 1
	var hw: float = _headway()
	var rows: Array = []
	for item in [[side, false], [-side, false], [side, true]]:
		var sd: float = float(item[0])
		var second: bool = bool(item[1])
		var dest: String = STATION_NAMES[STATION_NAMES.size() - 1] if sd > 0.0 else STATION_NAMES[0]
		var eta: float = _eta_seconds(sx, sd)
		var base: float = 0.0 if eta < 0.0 else eta
		rows.append({
			"dest": dest,
			"min": _min_text(base + hw) if second else _eta_text(sx, sd),
			"tint": Color(0.06, 0.16, 0.36) if second else _eta_tint(sx, sd),
			"plat": 1 if sd < 0.0 else 2,
		})
	return rows


func _next_text(sx: float, side: float) -> String:
	## 某一方向下一班的状态文本：到站 / 进站 / 剩余 m:ss
	## tr.track_z 是世界 z（LINE_Z ± TRACK_Z），这里也换到世界坐标比较
	var track: float = LINE_Z + side * TRACK_Z
	for tr in trains:
		if absf(tr.track_z - track) > 0.5:
			continue
		if tr.dwelling_at(sx):
			return "已到站"
		var d: float = absf(tr.x - sx)
		if d > 480.0:
			continue
		var eta: float = d / maxf(tr.speed, 6.0)
		if eta < 25.0:
			return "进站中"
		return "%d:%02d" % [int(eta) / 60, int(eta) % 60]
	return "--:--"


func _pids_info(st: MetroStation, side: float) -> Dictionary:
	var sx: float = float(st.position.x)
	var dest: String = STATION_NAMES[STATION_NAMES.size() - 1] if side > 0.0 else STATION_NAMES[0]
	var head: String = "1 号线   开往 %s" % dest
	var txt: String = _next_text(sx, side)
	if txt == "已到站":
		return {"head": head, "main": "列车已到站", "foot": "车门开启 · 请先下后上", "tint": Color(0.45, 0.95, 0.55)}
	if txt == "进站中":
		return {"head": head, "main": "列车进站", "foot": "请站在黄线内候车", "tint": Color(1.0, 0.72, 0.25)}
	if txt == "--:--":
		return {"head": head, "main": "下一班  --:--", "foot": "首班 06:10 · 末班 23:20", "tint": Color(0.82, 0.82, 0.82)}
	return {"head": head, "main": "下一班  %s" % txt, "foot": "列车运行中 · 请站在黄线内候车", "tint": Color(1.0, 0.80, 0.32)}


# ---------------------------------------------------------------- 对外接口
func nearest_boarding(world_pos: Vector3, max_dist: float = 2.4) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for tr in trains:
		if not tr.is_boardable():
			continue
		for door in tr.door_world_positions():
			var d: float = world_pos.distance_to(door)
			if d < best_d:
				best_d = d
				best = {"train": tr, "door": door}
	return best


func station_at(x: float, tol: float = BOX_HALF_X) -> MetroStation:
	for st in stations:
		if absf(float(st.position.x) - x) <= tol:
			return st
	return null


func line_center_z() -> float:
	return LINE_Z


func station_world_positions() -> Array:
	var out: Array = []
	for st in stations:
		out.append(st.global_transform * Vector3(0.0, PLATFORM_Y, 0.0))
	return out


func nearest_station(world_pos: Vector3) -> MetroStation:
	var best: MetroStation = null
	var best_d := 1e18
	for st in stations:
		var d: float = world_pos.distance_to(st.global_transform * Vector3(0.0, PLATFORM_Y, 0.0))
		if d < best_d:
			best_d = d
			best = st
	return best
