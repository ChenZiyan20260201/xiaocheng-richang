extends Node3D
class_name Lift
## 真电梯：一台轿厢沿井道上下跑，门会开合。
## 呼叫 → 轿厢过来、门开；进去按楼层 → 门关、轿厢走；到站停稳再开门。

const SPEED := 3.0          # m/s 巡航（写字楼中速梯）
const ACCEL := 1.9          # m/s²
const DOOR_TIME := 0.55     # 门开/关用时
const DOOR_W := 1.07        # 单扇门宽
const DOOR_H := 2.24
const CAB_HALF := 1.15
const CAB_Z0 := 0.10
const CAB_Z1 := 2.55

var floors := 33
var fh := 3.4
var base_y := 0.12
var cx := -4.4
var door_z := 2.4
var tag := "A"

var cab: AnimatableBody3D
var panel_marker: Node3D
var at_floor := 1
var state := "idle"          # idle / moving / open
var _y := 0.0
var _target_floor := 1
var _vel := 0.0
var _door := 0.0
var _door_goal := 0.0
var _door_floor := 1
var _open_on_arrive := false
var _doors := {}
var _cab_blocker: CollisionShape3D
var _pending: Array = []
var _cab_doors: Array = []
var _hall_labels: Array = []      # 每层门楣的楼层显示（厅外也能看见轿厢在哪）
var _cab_floor_label: Label3D = null   # 轿厢里的大号楼层显示
var _shown_floor := -1
var _shown_dir := ""


func setup(cx_: float, door_z_: float, floors_: int, fh_: float, base_y_: float, tag_: String) -> void:
	cx = cx_
	door_z = door_z_
	floors = floors_
	fh = fh_
	base_y = base_y_
	tag = tag_
	name = "Lift%s" % tag
	_build_landings()
	_build_cab()
	_y = floor_y(1)
	at_floor = 1
	_apply_doors()
	cab.position = Vector3(cx, _y, 0.0)


func floor_y(f: int) -> float:
	return base_y + float(clampi(f, 1, floors) - 1) * fh


## 轿厢此刻停在（或路过）第几层：按高度算，跑动中楼层会一格一格跳
func car_floor() -> int:
	return clampi(int(round((_y - base_y) / fh)) + 1, 1, floors)


func _refresh_displays() -> void:
	var f: int = car_floor()
	var dir_txt := ""
	if state == "moving":
		dir_txt = "上" if _target_floor >= f else "下"
	if f == _shown_floor and dir_txt == _shown_dir:
		return
	_shown_floor = f
	_shown_dir = dir_txt
	var hall_text := "%dF" % f
	for lb in _hall_labels:
		(lb as Label3D).text = hall_text
	if _cab_floor_label != null:
		_cab_floor_label.text = ("%dF %s" % [f, dir_txt]) if dir_txt != "" else ("%dF" % f)


# ---------------------------------------------------------------- 建模
func _build_landings() -> void:
	for f in range(1, floors + 1):
		var y: float = floor_y(f)
		Bld.elevator_frame(self, cx, y, door_z)
		# 门楣那条黑底显示条上写字：本梯轿厢现在到几层，厅外一眼能看到
		var lb := Bld.label(self, "%dF" % 1, 0.0042, Vector3(cx, y + 2.70, door_z + 0.44),
			Vector3.ZERO, Color(0.60, 0.98, 0.92))
		lb.double_sided = true
		lb.render_priority = 2
		_hall_labels.append(lb)
		var pair: Array = []
		for side in 2:
			var body := AnimatableBody3D.new()
			body.name = "Door%d%s" % [f, "L" if side == 0 else "R"]
			body.collision_layer = 1
			body.collision_mask = 0
			var mesh := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(DOOR_W, DOOR_H, 0.10)
			mesh.mesh = bm
			mesh.material_override = Bld.m("steel")
			body.add_child(mesh)
			var col := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(DOOR_W, DOOR_H, 0.10)
			col.shape = sh
			body.add_child(col)
			add_child(body)
			pair.append(body)
		_doors[f] = {
			"bodies": pair,
			"closed": [cx - DOOR_W * 0.5, cx + DOOR_W * 0.5],
			"open": [cx - DOOR_W * 0.5 - 1.10, cx + DOOR_W * 0.5 + 1.10],
			"y": y + 0.03 + DOOR_H * 0.5,
			"z": door_z + 0.22,
		}
		for i in 2:
			pair[i].position = Vector3(_doors[f]["closed"][i], _doors[f]["y"], _doors[f]["z"])
		# 固定门套侧板：门滑开以后正好收在它后面，不会飘在半空
		for i in 2:
			Bld.box(self, Vector3(DOOR_W, DOOR_H, 0.06),
				Vector3(float(_doors[f]["open"][i]), float(_doors[f]["y"]), door_z + 0.12), "steel")


func _build_cab() -> void:
	cab = AnimatableBody3D.new()
	cab.name = "Cab"
	cab.sync_to_physics = true
	cab.collision_layer = 1
	cab.collision_mask = 0
	add_child(cab)

	var depth: float = CAB_Z1 - CAB_Z0
	var zc: float = (CAB_Z0 + CAB_Z1) * 0.5

	# 地板（顶面与楼板齐平）
	_cab_solid(Vector3(CAB_HALF * 2.0, 0.12, depth), Vector3(0, -0.06, zc), "white")
	# 吊顶 + 灯
	_cab_solid(Vector3(CAB_HALF * 2.0, 0.08, depth), Vector3(0, 2.36, zc), "ceiling")
	Geo.light_strip(cab, Vector3(1.5, 0.05, 0.18), Vector3(0, 2.28, zc))
	Geo.omni(cab, Vector3(0, 2.10, zc), Color(1.0, 0.96, 0.90), 1.4, 6.0)
	# 后壁上方的楼层显示屏：运行时实时跳楼层，乘客不用猜
	Bld.box(cab, Vector3(1.06, 0.36, 0.06), Vector3(0, 2.00, CAB_Z0 + 0.13), "dark")
	_cab_floor_label = Bld.label(cab, "1F", 0.0078, Vector3(0, 2.00, CAB_Z0 + 0.21),
		Vector3.ZERO, Color(0.66, 1.0, 0.94))
	_cab_floor_label.double_sided = true
	_cab_floor_label.render_priority = 2
	# 背墙 + 两侧墙（都带碰撞，运行中不会掉出去）
	_cab_solid(Vector3(CAB_HALF * 2.0, 2.4, 0.10), Vector3(0, 1.18, CAB_Z0 + 0.05), "steel")
	for sx in [-1.0, 1.0]:
		_cab_solid(Vector3(0.08, 2.4, depth), Vector3(sx * (CAB_HALF - 0.04), 1.18, zc), "steel")
	# 扶手的金属条
	for sx in [-1.0, 1.0]:
		Bld.box(cab, Vector3(0.05, 0.05, depth - 0.5), Vector3(sx * (CAB_HALF - 0.12), 0.95, zc), "steel")
	# 门前挡板：跑动时挡住门洞，门开了就撤掉
	var blocker := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(CAB_HALF * 2.0, 2.4, 0.10)
	blocker.shape = bsh
	blocker.position = Vector3(0, 1.18, CAB_Z1 - 0.04)
	cab.add_child(blocker)
	_cab_blocker = blocker

	# 轿厢自己的门（跑动时挡住外面一层层掠过的层门，看着才像电梯）
	for i in 2:
		var dm := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = Vector3(DOOR_W, DOOR_H, 0.06)
		dm.mesh = dbm
		dm.material_override = Bld.m("steel")
		dm.position = Vector3(-DOOR_W * 0.5 if i == 0 else DOOR_W * 0.5, 1.15, CAB_Z1 - 0.14)
		cab.add_child(dm)
		_cab_doors.append(dm)
		# 门收进去以后靠它遮住，别露一条缝
		Bld.box(cab, Vector3(DOOR_W, DOOR_H, 0.05),
			Vector3((-1.0 if i == 0 else 1.0) * (DOOR_W * 0.5 + 1.02), 1.15, CAB_Z1 - 0.16), "steel")

	# 里面那块按钮面板 + 交互点
	Bld.box(cab, Vector3(0.06, 1.05, 0.34), Vector3(CAB_HALF - 0.14, 1.25, 2.10), "dark")
	Bld.box(cab, Vector3(0.03, 0.42, 0.22), Vector3(CAB_HALF - 0.18, 1.42, 2.10), "screen")
	Bld.label(cab, "%s" % tag, 0.0045, Vector3(CAB_HALF - 0.21, 1.42, 2.10), Vector3(0, 90, 0),
		Color(0.6, 0.95, 0.9))
	panel_marker = Node3D.new()
	panel_marker.name = "PanelMarker"
	panel_marker.position = Vector3(CAB_HALF - 0.55, 1.10, 1.90)
	cab.add_child(panel_marker)


func _cab_solid(size: Vector3, pos: Vector3, key: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = Bld.m(key)
	mesh.position = pos
	cab.add_child(mesh)
	# 碰撞放在轿厢（AnimatableBody3D）自己身上，跟着一起动
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	col.position = pos
	cab.add_child(col)


# ---------------------------------------------------------------- 交互
func contains(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	return absf(l.x - cx) < CAB_HALF + 0.05 and l.z > CAB_Z0 - 0.05 and l.z < CAB_Z1 + 0.25 \
		and absf(l.y - _y) < 2.2


func is_moving() -> bool:
	return state == "moving"


func status_text() -> String:
	if state == "moving":
		var dir_txt: String = "上行" if _target_floor >= car_floor() else "下行"
		return "电梯 %s · 运行中 · %dF %s → %dF" % [tag, car_floor(), dir_txt, _target_floor]
	return "电梯 %s · %dF · 门%s" % [tag, car_floor(), "已开" if _door > 0.5 else "已关"]


## 外面呼叫：轿厢不在本层就开过来，到了自动开门
func call_to(f: int) -> void:
	f = clampi(f, 1, floors)
	if state == "moving":
		if not _pending.has(f):
			_pending.append(f)
		return
	if at_floor == f and absf(_y - floor_y(f)) < 0.02:
		if _door_goal < 1.0:
			_open_doors(f)
		return
	_travel(f, true)


## 里面选楼层：先关门，再走
func go(f: int) -> void:
	f = clampi(f, 1, floors)
	if f == at_floor and not is_moving():
		_open_doors(at_floor)
		return
	_travel(f, true)


func _travel(f: int, open_on_arrive: bool) -> void:
	_target_floor = f
	_open_on_arrive = open_on_arrive
	_vel = 0.0
	state = "moving"
	_door_goal = 0.0
	_refresh_displays()


func _open_doors(f: int) -> void:
	_door_floor = f
	_door_goal = 1.0
	state = "open"
	_refresh_displays()


func _next_pending() -> void:
	while not _pending.is_empty():
		var f: int = int(_pending.pop_front())
		if f != at_floor:
			_travel(f, true)
			return


func _physics_process(delta: float) -> void:
	# 门
	if not is_equal_approx(_door, _door_goal):
		_door = move_toward(_door, _door_goal, delta / DOOR_TIME)
		_apply_doors()
		if _cab_blocker != null:
			_cab_blocker.disabled = _door > 0.55
		_refresh_displays()
	# 走车
	if state != "moving":
		return
	if _door > 0.01:
		return
	var ty: float = floor_y(_target_floor)
	var dy: float = ty - _y
	if absf(dy) < 0.001:
		_arrive()
		return
	var dir: float = signf(dy)
	var brake: float = _vel * _vel / (2.0 * ACCEL)
	if absf(dy) <= maxf(brake + _vel * delta, 0.012):
		_y = ty
		_vel = 0.0
		cab.position.y = _y
		_arrive()
		return
	_vel = minf(SPEED, _vel + ACCEL * delta)
	_y += dir * minf(_vel * delta, absf(dy))
	cab.position.y = _y
	_refresh_displays()


func _arrive() -> void:
	_y = floor_y(_target_floor)
	cab.position.y = _y
	at_floor = _target_floor
	state = "idle"
	_refresh_displays()
	if _open_on_arrive:
		_open_doors(at_floor)
	else:
		_next_pending()


func _apply_doors() -> void:
	var t: float = _door
	# 轿厢门
	for i in _cab_doors.size():
		var cx_closed: float = -DOOR_W * 0.5 if i == 0 else DOOR_W * 0.5
		var cx_open: float = (cx_closed - 1.02) if i == 0 else (cx_closed + 1.02)
		var d2: MeshInstance3D = _cab_doors[i]
		d2.position.x = lerpf(cx_closed, cx_open, t)
	# 层门（只动当前这一层）
	var d: Dictionary = _doors.get(_door_floor, {})
	if d.is_empty():
		return
	var bodies: Array = d["bodies"]
	for i in 2:
		var x: float = lerpf(float(d["closed"][i]), float(d["open"][i]), t)
		(bodies[i] as Node3D).position = Vector3(x, float(d["y"]), float(d["z"]))
