extends Node3D
class_name HouseTower
## 小城·云栖里 —— 33 层住宅塔楼（全新楼型，不复用写字楼那套幕墙）。
## 平面：中间一个核心筒（2 台电梯 + 2 部双跑楼梯），外面一圈 2.4 米宽环形走道，
## 走道外侧是 4 户 L 形大平层（每户约 133 ㎡，南北通透）。
## 立面：住宅做法——米白墙 + 竖向窗带 + 南向阳台 + 北向空调板，屋顶带水箱和机房。

const W := 30.0
const D := 24.0
const FH := 3.15
const FLOORS := 33
const Y0 := 0.12
const TOP_FLOOR := 33

const UNITS_PER_FLOOR := 4
const UNIT_AREA := 133          # 每户建筑面积（㎡）

## 核心筒（本地坐标）
const CX0 := -5.0
const CX1 := 5.0
const CZ0 := -4.0
const CZ1 := 4.5
## 环形走道外边界
const RX0 := -7.4
const RX1 := 7.4
const RZ0 := -6.4
const RZ1 := 6.9
## 电梯：两台并排，轿厢门朝 +z 开向走道
const LCX := [-2.2, 1.0]
const LIFT_Z := 1.95
const LIFT_DOOR_Z := 2.4
## 楼梯：两部并排，都在核心筒北半边，从北走道进
const STX := [[-5.0, -1.0], [1.0, 5.0]]
const STZ := -4.0
const STW := 4.0
const STD := 4.8

var _body: StaticBody3D
var lifts: Array = []
var hall_points: Array = []


func build() -> void:
	_body = Geo.solid(self, "HouseBody", 1)
	_ground()
	_facade()
	_stairs_and_plates()
	for f in range(2, FLOORS + 1):
		_unit_floor(f)
	_lobby()
	_roof()
	# 电梯最后装，电梯井已经挖好
	for i in LCX.size():
		var lift := Lift.new()
		add_child(lift)
		lift.position = Vector3(0.0, 0.0, LIFT_Z)
		lift.setup(LCX[i], LIFT_DOOR_Z, FLOORS, FH, Y0, "A" if i == 0 else "B")
		lifts.append(lift)
	for f in range(1, FLOORS + 1):
		hall_points.append(Vector3(-0.6, fy(f) + 0.06, 5.55))


func fy(f: int) -> float:
	return Y0 + float(f - 1) * FH


## 走道里的一处站位（看房传送 / 电梯厅提示用）
func corridor_point(f: int) -> Vector3:
	return Vector3(0.0, fy(f) + 0.06, 5.55)


func unit_name(f: int, i: int) -> String:
	return "%d%02d" % [f, i + 1]


# ---------------------------------------------------------------- 地基
func _ground() -> void:
	# 三层台基（比人行道高一阶，像新盘的入口大台阶）
	Bld.solid(self, _body, Vector3(W + 3.2, 0.24, D + 3.2), Vector3(0, Y0 - 0.12, 0), "conc_dark")
	Bld.solid(self, _body, Vector3(W + 1.0, 0.10, D + 1.0), Vector3(0, Y0 - 0.05, 0), "conc")
	# 入口台阶（+z 侧）
	Bld.solid(self, _body, Vector3(11.0, 0.08, 2.6), Vector3(0, 0.04, D * 0.5 + 1.6), "conc")
	Bld.solid(self, _body, Vector3(13.0, 0.16, 1.2), Vector3(0, 0.02, D * 0.5 + 3.4), "conc")


# ---------------------------------------------------------------- 立面（住宅做法）
func _facade() -> void:
	var h: float = float(FLOORS) * FH
	# 四角竖向线条，拉高比例
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Bld.box(self, Vector3(0.9, h, 0.9), Vector3(sx * (W * 0.5 - 0.45), Y0 + h * 0.5, sz * (D * 0.5 - 0.45)), "conc")
	# 两道深青色的竖向色带（南 / 北立面各两条），33 层一条通上去
	for f in range(1, FLOORS + 1):
		pass
	Bld.box(self, Vector3(1.5, h, 0.30), Vector3(-14.1, Y0 + h * 0.5, D * 0.5 + 0.10), "accent")
	Bld.box(self, Vector3(1.5, h, 0.30), Vector3(14.1, Y0 + h * 0.5, D * 0.5 + 0.10), "accent")
	Bld.box(self, Vector3(1.5, h, 0.30), Vector3(-14.1, Y0 + h * 0.5, -D * 0.5 - 0.10), "accent")
	Bld.box(self, Vector3(1.5, h, 0.30), Vector3(14.1, Y0 + h * 0.5, -D * 0.5 - 0.10), "accent")
	# 顶部深色压顶：33 层收头
	Bld.solid(self, _body, Vector3(W + 1.2, 1.0, D + 1.2), Vector3(0, Y0 + h + 0.30, 0), "conc_dark")
	for f in range(1, FLOORS + 1):
		var y: float = fy(f)
		# 南立面：按「阳台门厅 / 实墙开窗」分五段，不做整条窗带
		if f == 1:
			Bld.door_wall(self, _body, Vector3(-W * 0.5, 0, D * 0.5), Vector3(W * 0.5, 0, D * 0.5),
				y, FH, 9.0, 2.95, 0.5)
		else:
			for seg in _bays_south():
				var sill: float = 0.02 if seg[2] else 0.96
				var head: float = 2.42 if seg[2] else 2.30
				Bld.wall_band(self, _body, Vector3(seg[0], 0, D * 0.5), Vector3(seg[1], 0, D * 0.5),
					y, sill, head, FH, Bld.T, "glass_facade")
		# 北立面：每户两组窗 + 实墙垛
		Bld.wall_band(self, _body, Vector3(-W * 0.5, 0, -D * 0.5), Vector3(W * 0.5, 0, -D * 0.5),
			y, 0.96, 2.28, FH, Bld.T, "glass_facade")
		# 东西山墙：窗洞更小，一间一洞
		for sx in [-1.0, 1.0]:
			Bld.wall_band(self, _body, Vector3(sx * W * 0.5, 0, -D * 0.5), Vector3(sx * W * 0.5, 0, D * 0.5),
				y, 0.98, 2.24, FH, Bld.T, "glass_facade")
		# 层间腰线：住宅靠这道横向分缝才不像玻璃盒子
		for sz in [-1.0, 1.0]:
			Bld.box(self, Vector3(W + 0.24, 0.30, 0.30), Vector3(0, y + 0.94, sz * (D * 0.5 + 0.02)), "conc")
		for sx in [-1.0, 1.0]:
			Bld.box(self, Vector3(0.30, 0.30, D + 0.24), Vector3(sx * (W * 0.5 + 0.02), y + 0.94, 0), "conc")
		# 竖向墙垛：把长窗带切成一个个窗洞，住宅的节奏就出来了
		for px in [-13.55, -6.05, 6.05, 13.55]:
			Bld.box(self, Vector3(0.62, 1.40, 0.34), Vector3(px, y + 1.68, D * 0.5 + 0.03), "wall")
			Bld.box(self, Vector3(0.62, 1.40, 0.34), Vector3(px, y + 1.68, -D * 0.5 - 0.03), "wall")
		for pz in [-6.0, 0.6, 6.4]:
			for sx in [-1.0, 1.0]:
				Bld.box(self, Vector3(0.34, 1.40, 0.62), Vector3(sx * (W * 0.5 + 0.03), y + 1.68, pz), "wall")
		if f >= 2:
			_balcony(f)
			_ac_units(f)


## 南立面分格：从左到右 5 段，第 3 个值 true 表示这一段是阳台推拉门洞
func _bays_south() -> Array:
	return [
		[-W * 0.5, -13.2, false],
		[-13.2, -6.0, true],
		[-6.0, 6.0, false],
		[6.0, 13.2, true],
		[13.2, W * 0.5, false],
	]


## 南向阳台：每层两个，客厅外挑 1.35 米
func _balcony(f: int) -> void:
	var y: float = fy(f)
	for sx in [-1.0, 1.0]:
		var cx: float = sx * 9.6
		# 阳台板
		Bld.solid(self, _body, Vector3(7.2, 0.16, 1.45), Vector3(cx, y + 0.08, D * 0.5 + 0.72), "conc")
		# 实心栏板（远看是一道道白阳台）+ 深色扶手压顶
		Bld.box(self, Vector3(7.2, 0.92, 0.12), Vector3(cx, y + 0.60, D * 0.5 + 1.40), "white")
		Bld.box(self, Vector3(7.3, 0.08, 0.20), Vector3(cx, y + 1.10, D * 0.5 + 1.40), "conc_dark")
		for side in [-1.0, 1.0]:
			Bld.box(self, Vector3(0.12, 0.92, 1.34), Vector3(cx + side * 3.6, y + 0.60, D * 0.5 + 0.72), "white")
		# 阳台里侧的推拉门（只是造型，房间本身关着）
		Bld.box(self, Vector3(6.4, 2.30, 0.05), Vector3(cx, y + 1.30, D * 0.5 + 0.02), "glass_clear")
		Bld.box(self, Vector3(0.08, 2.30, 0.10), Vector3(cx, y + 1.30, D * 0.5 + 0.06), "steel")


## 北向空调机位：一小块挑板 + 百叶，住宅味道就出来了
func _ac_units(f: int) -> void:
	var y: float = fy(f)
	for sx in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(2.0, 0.10, 0.75), Vector3(sx * 6.0, y + 0.10, -D * 0.5 - 0.40), "conc")
		for i in 4:
			Bld.box(self, Vector3(1.9, 0.05, 0.03), Vector3(sx * 6.0, y + 0.24 + float(i) * 0.14, -D * 0.5 - 0.76), "steel")


# ---------------------------------------------------------------- 楼梯 / 楼板 / 核心筒墙
func _stairs_and_plates() -> void:
	for i in STX.size():
		Bld.stairs(self, _body, Vector3(float(STX[i][0]), Y0, STZ), FLOORS - 1, FH, STW, STD, false)
	for f in range(1, FLOORS + 1):
		var y: float = fy(f)
		var holes: Array = []
		for cxv in LCX:
			holes.append([float(cxv) - 1.16, float(cxv) + 1.16, LIFT_Z + 0.05, LIFT_Z + 2.60])
		for sx in STX:
			holes.append([float(sx[0]), float(sx[1]), STZ + 1.2, STZ + STD])
		Bld.plate_holes(self, _body, -W * 0.5, W * 0.5, -D * 0.5, D * 0.5, holes, y, 0.20, "tile")
		_core_walls(y)
		# 走道灯
		Geo.omni(self, Vector3(-4.0, y + FH - 0.45, 5.4), Color(1.0, 0.95, 0.87), 1.6, 8.0)
		Geo.omni(self, Vector3(4.0, y + FH - 0.45, 5.4), Color(1.0, 0.95, 0.87), 1.6, 8.0)
		Geo.omni(self, Vector3(0.0, y + FH - 0.45, -5.2), Color(1.0, 0.96, 0.90), 1.4, 7.0)
		Geo.omni(self, Vector3(-6.3, y + FH - 0.45, 0.2), Color(1.0, 0.96, 0.90), 1.2, 6.0)
		Geo.omni(self, Vector3(6.3, y + FH - 0.45, 0.2), Color(1.0, 0.96, 0.90), 1.2, 6.0)
		Geo.light_strip(self, Vector3(6.0, 0.05, 0.14), Vector3(0.0, y + FH - 0.22, 5.6))


## 核心筒外墙：北面两个楼梯门，南面两个电梯门洞
func _core_walls(y: float) -> void:
	var door_h := 2.15
	# 北墙 z=CZ0：楼梯门 x=-3 / x=3
	var north_segs := [[-5.0, -3.55], [-2.45, 2.45], [3.55, 5.0]]
	for s in north_segs:
		Bld.solid(self, _body, Vector3(float(s[1]) - float(s[0]), FH, 0.24),
			Vector3((float(s[0]) + float(s[1])) * 0.5, y + FH * 0.5, CZ0), "wall")
	for cx in [-3.0, 3.0]:
		Bld.solid(self, _body, Vector3(1.10, FH - door_h, 0.24),
			Vector3(cx, y + door_h + (FH - door_h) * 0.5, CZ0), "wall")
		Bld.box(self, Vector3(1.16, 0.10, 0.30), Vector3(cx, y + door_h + 0.05, CZ0), "steel")
		# 常开的防火门：门扇挂在一边，开着 78°，人随便进出
		var hinge := Node3D.new()
		hinge.position = Vector3(cx - 0.56, y, CZ0 + 0.16)
		hinge.rotation_degrees.y = -78.0
		add_child(hinge)
		Bld.box(hinge, Vector3(1.06, door_h - 0.04, 0.05), Vector3(0.53, door_h * 0.5, 0), "glass_clear")
		Bld.box(hinge, Vector3(0.05, door_h - 0.04, 0.08), Vector3(1.02, door_h * 0.5, 0.02), "steel")
		Bld.box(hinge, Vector3(0.60, 0.05, 0.05), Vector3(0.78, 1.02, 0.06), "steel")
	# 南墙 z=CZ1：两个电梯门洞
	var south_segs := [[-5.0, -3.35], [-1.05, -0.15], [2.15, 5.0]]
	for s in south_segs:
		Bld.solid(self, _body, Vector3(float(s[1]) - float(s[0]), FH, 0.24),
			Vector3((float(s[0]) + float(s[1])) * 0.5, y + FH * 0.5, CZ1), "wall")
	for cxv in LCX:
		Bld.solid(self, _body, Vector3(2.30, FH - 2.35, 0.24),
			Vector3(float(cxv), y + 2.35 + (FH - 2.35) * 0.5, CZ1), "wall")
	# 东西墙 + 楼梯之间的隔墙
	for sx in [CX0, CX1]:
		Bld.solid(self, _body, Vector3(0.24, FH, CZ1 - CZ0), Vector3(float(sx), y + FH * 0.5, (CZ0 + CZ1) * 0.5), "wall")
	Bld.solid(self, _body, Vector3(0.24, FH, STD - 1.2), Vector3(0.0, y + FH * 0.5, STZ + 1.2 + (STD - 1.2) * 0.5), "wall")


# ---------------------------------------------------------------- 标准层：环形走道 + 4 户
func _unit_floor(f: int) -> void:
	var y: float = fy(f)
	# 顶棚
	Bld.box(self, Vector3(W - 0.5, 0.03, D - 0.5), Vector3(0, y + FH - 0.20, 0), "ceiling")
	# 走道内侧墙（贴着核心筒外侧，留出电梯厅）
	# 走道外侧墙：北 / 南各一道，各开两户门
	_wall_x(RZ0, RX0, RX1, y, [[-6.0, 1.05], [6.0, 1.05]])
	_wall_x(RZ1, RX0, RX1, y, [[-6.0, 1.05], [6.0, 1.05]])
	# 走道东西两端的墙
	_wall_z(RX0, RZ0, RZ1, y, [])
	_wall_z(RX1, RZ0, RZ1, y, [])
	# 户与户之间的分户墙
	_wall_z(0.0, -D * 0.5, RZ0, y, [])
	_wall_z(0.0, RZ1, D * 0.5, y, [])
	_wall_x(0.0, -W * 0.5, RX0, y, [])
	_wall_x(0.0, RX1, W * 0.5, y, [])
	# 入户门 + 门牌
	_door_leaf(Vector3(-6.0, y, RZ0), 0.0, unit_name(f, 0))
	_door_leaf(Vector3(6.0, y, RZ0), 0.0, unit_name(f, 1))
	_door_leaf(Vector3(-6.0, y, RZ1), 180.0, unit_name(f, 2))
	_door_leaf(Vector3(6.0, y, RZ1), 180.0, unit_name(f, 3))
	# 电梯厅楼层牌
	Bld.box(self, Vector3(1.30, 0.46, 0.06), Vector3(-0.6, y + 2.62, CZ1 + 0.14), "dark")
	Bld.label(self, "%dF" % f, 0.0085, Vector3(-0.6, y + 2.62, CZ1 + 0.20), Vector3(0, 180, 0),
		Color(0.62, 0.88, 0.80))
	# 消防前室标识
	Bld.box(self, Vector3(0.60, 0.30, 0.04), Vector3(-4.2, y + 1.85, RZ0 - 0.14), "sign")
	Bld.label(self, "安全出口", 0.0026, Vector3(-4.2, y + 1.85, RZ0 - 0.17), Vector3(0, 0, 0),
		Color(0.85, 1.0, 0.92))
	# 走道尽头的小窗景（不然一圈全封闭）
	Bld.plant(self, Vector3(5.6, y, 5.8), 0.95)


## 沿 x 走向的墙：z 固定
func _wall_x(zv: float, x0: float, x1: float, y: float, doors: Array) -> void:
	var segs := _segments(x0, x1, doors)
	for s in segs:
		var a: float = s[0]
		var b: float = s[1]
		if b - a < 0.02:
			continue
		Bld.solid(self, _body, Vector3(b - a, FH, 0.22), Vector3((a + b) * 0.5, y + FH * 0.5, zv), "wall_warm")
	for d in doors:
		var c: float = d[0]
		var w: float = d[1]
		Bld.solid(self, _body, Vector3(w, FH - 2.15, 0.22), Vector3(c, y + 2.15 + (FH - 2.15) * 0.5, zv), "wall")
		# 门套
		for side in [-1.0, 1.0]:
			Bld.box(self, Vector3(0.09, 2.18, 0.30), Vector3(c + side * (w * 0.5 + 0.04), y + 1.09, zv), "wood_dark")


## 沿 z 走向的墙：x 固定
func _wall_z(xv: float, z0: float, z1: float, y: float, doors: Array) -> void:
	var segs := _segments(z0, z1, doors)
	for s in segs:
		var a: float = s[0]
		var b: float = s[1]
		if b - a < 0.02:
			continue
		Bld.solid(self, _body, Vector3(0.22, FH, b - a), Vector3(xv, y + FH * 0.5, (a + b) * 0.5), "wall_warm")


func _segments(a0: float, a1: float, doors: Array) -> Array:
	var cuts: Array = [[a0, a1]]
	for d in doors:
		var c: float = d[0]
		var w: float = d[1]
		var out: Array = []
		for s in cuts:
			var a: float = s[0]
			var b: float = s[1]
			if c - w * 0.5 > a + 0.02:
				out.append([a, minf(c - w * 0.5, b)])
			if c + w * 0.5 < b - 0.02:
				out.append([maxf(c + w * 0.5, a), b])
		cuts = out
	return cuts


## 入户门（关上的一扇门，房间本身不开放）
func _door_leaf(pos: Vector3, yaw_deg: float, code: String) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	add_child(holder)
	Bld.box(holder, Vector3(1.00, 2.10, 0.07), Vector3(0, 1.05, 0.0), "wood_dark")
	Bld.box(holder, Vector3(0.16, 0.05, 0.05), Vector3(0.34, 1.05, 0.06), "steel")
	# 门牌
	Bld.box(holder, Vector3(0.42, 0.16, 0.03), Vector3(0, 2.24, 0.02), "sign")
	Bld.label(holder, code, 0.0026, Vector3(0, 2.24, 0.05), Vector3.ZERO, Color(0.92, 0.96, 1.0))


# ---------------------------------------------------------------- 1F 大堂
func _lobby() -> void:
	var y: float = fy(1)
	# 大堂地面（绕开电梯井与楼梯洞）
	var holes: Array = []
	for cxv in LCX:
		holes.append([float(cxv) - 1.16, float(cxv) + 1.16, LIFT_Z + 0.05, LIFT_Z + 2.60])
	for sx in STX:
		holes.append([float(sx[0]), float(sx[1]), STZ + 1.2, STZ + STD])
	Bld.plate_holes(self, _body, -W * 0.5 + 0.2, W * 0.5 - 0.2, -D * 0.5 + 0.2, D * 0.5 - 0.2,
		holes, y + 0.05, 0.06, "tile_warm")
	# 入口雨棚
	Bld.box(self, Vector3(11.6, 0.28, 3.0), Vector3(0, y + 3.65, D * 0.5 + 1.35), "conc_dark")
	for sx in [-5.2, 5.2]:
		Bld.box(self, Vector3(0.26, 3.6, 0.26), Vector3(sx, y + 1.80, D * 0.5 + 2.65), "steel")
	# 楼名（门头）
	Bld.box(self, Vector3(9.6, 1.25, 0.26), Vector3(0, y + 4.55, D * 0.5 + 0.30), "sign")
	Bld.label(self, "小城 · 云栖里", 0.0068, Vector3(0, y + 4.62, D * 0.5 + 0.45), Vector3(0, 180, 0))
	Bld.label(self, "YUNQI RESIDENCE · 33F", 0.0024, Vector3(0, y + 4.10, D * 0.5 + 0.45), Vector3(0, 180, 0),
		Color(0.66, 0.88, 0.86))
	# 入口玻璃门（两侧外开）
	for sgn in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sgn * 4.4, y + 1.48, D * 0.5)
		piv.rotation.y = deg_to_rad(sgn * 72.0)
		add_child(piv)
		Bld.box(piv, Vector3(4.2, 2.90, 0.05), Vector3(-sgn * 2.10, 0, 0), "glass_clear")
		Bld.box(piv, Vector3(0.09, 1.15, 0.07), Vector3(-sgn * 4.05, 0, 0), "steel")
	# 前台（西侧）
	Bld.solid(self, _body, Vector3(4.4, 1.10, 0.85), Vector3(-10.4, y + 0.55, 8.2), "wood_dark")
	Bld.box(self, Vector3(4.6, 0.10, 1.0), Vector3(-10.4, y + 1.15, 8.2), "white")
	Bld.box(self, Vector3(5.0, 0.62, 0.10), Vector3(-10.4, y + 2.70, 9.4), "sign")
	Bld.label(self, "云栖里 · 物业服务中心", 0.0034, Vector3(-10.4, y + 2.70, 9.32), Vector3(0, 180, 0),
		Color(0.92, 0.96, 1.0))
	Bld.label(self, "PROPERTY SERVICE", 0.0018, Vector3(-10.4, y + 2.38, 9.32), Vector3(0, 180, 0),
		Color(0.62, 0.86, 0.84))
	# 信箱墙（东侧）
	Bld.solid(self, _body, Vector3(0.34, 2.10, 4.6), Vector3(12.6, y + 1.05, 8.0), "steel")
	for r in 6:
		for c in 3:
			Bld.box(self, Vector3(0.06, 0.24, 0.55), Vector3(12.40, y + 0.50 + float(r) * 0.28, 6.1 + float(c) * 0.62), "dark")
	# 休息区
	Bld.solid(self, _body, Vector3(3.0, 0.42, 1.0), Vector3(-2.0, y + 0.21, 9.2), "fabric_warm")
	Bld.solid(self, _body, Vector3(3.0, 0.42, 1.0), Vector3(2.0, y + 0.21, 9.2), "fabric_warm")
	Bld.solid(self, _body, Vector3(1.5, 0.38, 0.9), Vector3(0, y + 0.19, 10.4), "wood_dark")
	Bld.plant(self, Vector3(-6.4, y, 9.6), 1.3)
	Bld.plant(self, Vector3(6.4, y, 9.6), 1.3)
	# 电梯厅导视（立牌，靠东侧，不挡进门视线）
	Bld.box(self, Vector3(1.30, 1.90, 0.14), Vector3(7.8, y + 1.05, 7.6), "sign")
	Bld.label(self, "电梯\n1-33F", 0.0042, Vector3(7.8, y + 1.28, 7.52), Vector3(0, 180, 0), Color(0.92, 0.96, 1.0))
	Bld.box(self, Vector3(1.40, 0.10, 0.50), Vector3(7.8, y + 0.06, 7.6), "steel")
	# 大堂灯
	for lx in [-9.0, 0.0, 9.0]:
		Geo.light_strip(self, Vector3(6.0, 0.06, 0.20), Vector3(lx, y + FH - 0.18, 8.4))
		Geo.omni(self, Vector3(lx, y + FH - 0.55, 8.4), Color(1.0, 0.94, 0.86), 2.0, 13.0)


# ---------------------------------------------------------------- 屋顶
func _roof() -> void:
	var y: float = fy(FLOORS) + FH
	var holes: Array = []
	for cxv in LCX:
		holes.append([float(cxv) - 1.16, float(cxv) + 1.16, LIFT_Z + 0.05, LIFT_Z + 2.60])
	for sx in STX:
		holes.append([float(sx[0]), float(sx[1]), STZ + 1.2, STZ + STD])
	Bld.plate_holes(self, _body, -W * 0.5, W * 0.5, -D * 0.5, D * 0.5, holes, y + 0.15, 0.30, "conc")
	# 女儿墙
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(W, 1.25, 0.26), Vector3(0, y + 0.62, sgn * D * 0.5), "conc")
		Bld.solid(self, _body, Vector3(0.26, 1.25, D), Vector3(sgn * W * 0.5, y + 0.62, 0), "conc")
	# 电梯机房
	Bld.box(self, Vector3(8.0, 3.2, 6.0), Vector3(0, y + 1.60, 1.5), "wall")
	Bld.box(self, Vector3(8.3, 0.18, 6.3), Vector3(0, y + 3.28, 1.5), "conc_dark")
	# 楼梯出屋面小房
	Bld.box(self, Vector3(9.0, 2.8, 4.4), Vector3(0, y + 1.40, -7.0), "wall")
	Bld.box(self, Vector3(9.2, 0.16, 4.6), Vector3(0, y + 2.88, -7.0), "conc_dark")
	# 水箱 + 天线 + 航标
	Bld.cyl(self, 1.5, 2.2, Vector3(10.0, y + 1.10, -8.0), "steel", Vector3.ZERO, 14)
	Bld.cyl(self, 0.09, 7.0, Vector3(-11.0, y + 3.5, 5.0), "steel", Vector3.ZERO, 8)
	Bld.box(self, Vector3(0.32, 0.32, 0.32), Vector3(-11.0, y + 7.1, 5.0), "beacon")
	Bld.label(self, "云栖里 · 33F", 0.0060, Vector3(0, y + 4.1, -D * 0.5 - 0.20), Vector3(0, 180, 0),
		Color(0.95, 0.96, 1.0))
