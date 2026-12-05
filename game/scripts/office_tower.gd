extends Node3D
class_name OfficeTower
## 33 层写字楼：1F 大堂 + 2~32F 空置办公层 + 33F 公司（工位 / 老板办公室 / 会议室 / 茶水间）。
## 两台电梯（门厅感应呼叫 + 楼层选择）+ 贯通 1~33F 的双跑楼梯。

const W := 26.0
const D := 20.0
const FH := 3.4
const FLOORS := 33
const Y0 := 0.12
const TOP_FLOOR := 33

## 楼梯核心筒（本地坐标）
const SX0 := 1.8
const SX1 := 7.2
const SZ0 := -1.6
const SZ1 := 4.4

## 电梯：两台，轿厢门面朝 +z
const CAB_X := [-4.4, -1.4]
const CAB_Z := 2.4
const HALL_Z := 3.6

var _body: StaticBody3D
var pc_points: Array = []
var pc_labels: Array = []
var elev_points: Array = []
var lifts: Array = []

## 井道洞（楼板要挖掉，轿厢才好上下跑）
func _shaft_holes() -> Array:
	var out: Array = []
	for cxv in CAB_X:
		out.append([cxv - 1.16, cxv + 1.16, -0.05, 2.55])
	return out


func build() -> void:
	_body = Geo.solid(self, "OfficeBody", 1)
	_shell()
	_stairs_and_plates()
	_lobby()
	for f in range(2, FLOORS):
		_floor_shell(f)
	_office_floor()
	_roof()
	for f in range(1, FLOORS + 1):
		elev_points.append(_hall_local(f))
	for i in CAB_X.size():
		var lift := Lift.new()
		add_child(lift)
		lift.setup(CAB_X[i], CAB_Z, FLOORS, FH, Y0, "A" if i == 0 else "B")
		lifts.append(lift)


func fy(f: int) -> float:
	return Y0 + float(f - 1) * FH


func _hall_local(f: int) -> Vector3:
	return Vector3(-2.9, fy(f) + 0.06, HALL_Z + 0.55)


# ---------------------------------------------------------------- 外壳与幕墙
func _shell() -> void:
	var h: float = float(FLOORS) * FH
	# 首层基座（顶面与 1F 楼面齐平，不能高过楼梯第一跑）
	Bld.solid(self, _body, Vector3(W + 0.8, 0.5, D + 0.8), Vector3(0, Y0 - 0.25, 0), "conc_dark")
	# 竖向幕墙竖梃（通高，省面数）
	for i in 7:
		var x: float = -W * 0.5 + float(i) * (W / 6.0)
		Bld.box(self, Vector3(0.30, h, 0.30), Vector3(x, Y0 + h * 0.5, -D * 0.5 - 0.06), "steel")
		Bld.box(self, Vector3(0.30, h, 0.30), Vector3(x, Y0 + h * 0.5, D * 0.5 + 0.06), "steel")
	for i in 6:
		var z: float = -D * 0.5 + float(i) * (D / 5.0)
		Bld.box(self, Vector3(0.30, h, 0.30), Vector3(-W * 0.5 - 0.06, Y0 + h * 0.5, z), "steel")
		Bld.box(self, Vector3(0.30, h, 0.30), Vector3(W * 0.5 + 0.06, Y0 + h * 0.5, z), "steel")
	# 每层立面：窗下墙 1.05 + 玻璃带 + 窗顶过梁（别做成整层实墙，不然看上去是个白柱子）
	for f in range(1, FLOORS + 1):
		var y: float = fy(f)
		var g0 := 1.05
		var g1: float = FH - 0.45
		var gh: float = g1 - g0
		# 1F 南面（-z）是入口，不做窗下墙、不封玻璃，否则门洞被腰墙堵死进不去
		var entry_side: bool = (f == 1)
		for sgn in [-1.0, 1.0]:
			if not (entry_side and sgn < 0.0):
				Bld.solid(self, _body, Vector3(W, g0, 0.42), Vector3(0, y + g0 * 0.5, sgn * (D * 0.5 + 0.05)), "conc")
				Bld.solid(self, _body, Vector3(W, FH - g1, 0.42), Vector3(0, y + (FH + g1) * 0.5, sgn * (D * 0.5 + 0.05)), "conc")
				Bld.box(self, Vector3(W - 0.6, gh, 0.06), Vector3(0, y + (g0 + g1) * 0.5, sgn * (D * 0.5 + 0.05)), "glass_facade")
			else:
				# 入口那面只留门洞上方的过梁
				Bld.solid(self, _body, Vector3(W, FH - 2.9, 0.42), Vector3(0, y + (FH + 2.9) * 0.5, -D * 0.5 - 0.05), "conc")
			Bld.solid(self, _body, Vector3(0.42, g0, D), Vector3(sgn * (W * 0.5 + 0.05), y + g0 * 0.5, 0), "conc")
			Bld.solid(self, _body, Vector3(0.42, FH - g1, D), Vector3(sgn * (W * 0.5 + 0.05), y + (FH + g1) * 0.5, 0), "conc")
		# 玻璃带（窗下墙与过梁之间）
		Bld.box(self, Vector3(W - 0.6, gh, 0.06), Vector3(0, y + (g0 + g1) * 0.5, D * 0.5 + 0.05), "glass_facade")
		Bld.box(self, Vector3(0.06, gh, D - 0.6), Vector3(-W * 0.5 - 0.05, y + (g0 + g1) * 0.5, 0), "glass_facade")
		Bld.box(self, Vector3(0.06, gh, D - 0.6), Vector3(W * 0.5 + 0.05, y + (g0 + g1) * 0.5, 0), "glass_facade")
	# 首层入口（南面 -z）：门洞 + 雨棚
	Bld.door_wall(self, _body, Vector3(-6.0, 0, -D * 0.5), Vector3(6.0, 0, -D * 0.5), Y0, FH, 5.2, 2.9, 0.5)
	# 门廊地面 + 两级台阶（室内楼面 0.12，室外 0 → 一级就够，做宽一点像样）
	Bld.solid(self, _body, Vector3(12.0, 0.12, 3.2), Vector3(0, 0.06, -D * 0.5 - 1.5), "conc")
	Bld.solid(self, _body, Vector3(12.0, 0.06, 0.7), Vector3(0, 0.03, -D * 0.5 - 3.4), "conc")
	# 入口两侧玻璃门扇（外开，留出通行口）
	for sgn in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sgn * 2.55, Y0 + 1.45, -D * 0.5)
		piv.rotation.y = deg_to_rad(sgn * 74.0)
		add_child(piv)
		Bld.box(piv, Vector3(2.5, 2.86, 0.05), Vector3(-sgn * 1.25, 0, 0), "glass_clear")
		Bld.box(piv, Vector3(0.10, 1.10, 0.07), Vector3(-sgn * 2.30, 0, 0), "steel")
	Bld.box(self, Vector3(14.0, 0.22, 3.4), Vector3(0, Y0 + 3.9, -D * 0.5 - 1.6), "conc_dark")
	for sx in [-6.4, 6.4]:
		Bld.box(self, Vector3(0.28, 3.9, 0.28), Vector3(sx, Y0 + 1.95, -D * 0.5 - 2.9), "steel")
	# 楼名（入口上方）
	Bld.box(self, Vector3(7.6, 1.1, 0.24), Vector3(0, Y0 + 4.8, -D * 0.5 - 0.32), "sign")
	Bld.label(self, "小城国际  33F", 0.0075, Vector3(0, Y0 + 4.8, -D * 0.5 - 0.48), Vector3(0, 180, 0))
	Bld.label(self, "XIAOCHENG TOWER", 0.0030, Vector3(0, Y0 + 4.34, -D * 0.5 - 0.48), Vector3(0, 180, 0),
		Color(0.62, 0.85, 0.88))


# ---------------------------------------------------------------- 楼板 + 楼梯 + 核心筒
func _stairs_and_plates() -> void:
	Bld.stairs(self, _body, Vector3(SX0, Y0, SZ0), FLOORS - 1, FH, SX1 - SX0, SZ1 - SZ0, false)
	for f in range(1, FLOORS + 1):
		var y: float = fy(f)
		# 楼板铺满到达平台（楼梯不再另建平台），只挖梯段+中间平台的洞口
		var hole_z0: float = SZ0 + 1.2
		var hole_z1: float = SZ0 + 4.8
		var holes: Array = [[SX0, SX1, hole_z0, hole_z1]]
		for h in _shaft_holes():
			holes.append(h)
		Bld.plate_holes(self, _body, -W * 0.5, W * 0.5, -D * 0.5, D * 0.5,
			holes, y, 0.22, "tile")
		Geo.omni(self, Vector3((SX0 + SX1) * 0.5, y + FH - 0.6, SZ0 + 2.4),
			Color(1.0, 0.95, 0.88), 1.7, 10.0)
		# 楼梯间西侧与南侧墙
		Bld.solid(self, _body, Vector3(0.22, FH, SZ1 - SZ0), Vector3(SX0 - 0.11, y + FH * 0.5, (SZ0 + SZ1) * 0.5), "wall")
		Bld.solid(self, _body, Vector3(SX1 - SX0, FH, 0.22), Vector3((SX0 + SX1) * 0.5, y + FH * 0.5, SZ1 + 0.11), "wall")
		# 电梯井：两台之间的隔墙 + 背墙 + 前墙（带门洞）
		Bld.solid(self, _body, Vector3(0.22, FH, CAB_Z), Vector3(-2.9, y + FH * 0.5, CAB_Z * 0.5), "wall")
		Bld.solid(self, _body, Vector3(6.6, FH, 0.22), Vector3(-3.2, y + FH * 0.5, -0.11), "wall")
		Bld.solid(self, _body, Vector3(0.22, FH, CAB_Z), Vector3(-6.6, y + FH * 0.5, CAB_Z * 0.5), "wall")
		# 楼梯间西侧已是通高隔墙，这里不再另加：到达平台从北侧直接进楼层


# ---------------------------------------------------------------- 1F 大堂
func _lobby() -> void:
	var y: float = fy(1)
	Bld.solid(self, _body, Vector3(W - 0.4, 0.10, D - 0.4), Vector3(0, y + 0.05, 0), "tile")
	# 前台
	Bld.solid(self, _body, Vector3(4.6, 1.10, 0.85), Vector3(-7.2, y + 0.55, -5.4), "wood_dark")
	Bld.box(self, Vector3(4.8, 0.10, 1.0), Vector3(-7.2, y + 1.15, -5.4), "white")
	Bld.label(self, "小城国际 · 前台", 0.0042, Vector3(-7.2, y + 1.60, -5.9), Vector3(0, 0, 0),
		Color(0.9, 0.95, 1.0))
	Bld.box(self, Vector3(9.0, 0.60, 0.12), Vector3(-7.2, y + 3.05, -7.4), "sign")
	Bld.label(self, "小 城 国 际", 0.0075, Vector3(-7.2, y + 3.05, -7.47), Vector3(0, 0, 0))
	# 闸机（三台，摆在入口内侧，别挡住楼梯间的到达平台）
	for i in 3:
		var zx: float = -0.8 + float(i) * 1.5
		Bld.solid(self, _body, Vector3(0.42, 1.05, 1.30), Vector3(zx, y + 0.52, -8.4), "steel")
		Bld.box(self, Vector3(0.06, 0.28, 0.06), Vector3(zx, y + 1.20, -8.4), "screen")
	# 大堂绿植 / 休息区
	for p in [Vector3(-11.4, y, -7.6), Vector3(11.4, y, -7.6), Vector3(11.4, y, 7.6), Vector3(-11.4, y, 7.6)]:
		Bld.plant(self, p, 1.35)
	Bld.solid(self, _body, Vector3(2.6, 0.42, 0.90), Vector3(9.4, y + 0.21, 6.2), "fabric")
	Bld.solid(self, _body, Vector3(0.24, 0.90, 0.90), Vector3(8.2, y + 0.45, 6.2), "fabric")
	# 大堂吊顶
	Bld.box(self, Vector3(W - 0.6, 0.03, D - 0.6), Vector3(0, y + FH - 0.25, 0), "ceiling")
	# 大堂灯（4 组灯带 + 筒灯），电梯厅再补一盏
	for lp in [Vector3(-8.0, 0, -5.5), Vector3(8.0, 0, -5.5), Vector3(-8.0, 0, 6.0), Vector3(8.0, 0, 6.0)]:
		Geo.light_strip(self, Vector3(3.4, 0.06, 0.22), Vector3(lp.x, y + FH - 0.16, lp.z))
		Geo.omni(self, Vector3(lp.x, y + FH - 0.62, lp.z), Color(1.0, 0.95, 0.88), 2.0, 16.0)
	Geo.light_strip(self, Vector3(4.4, 0.06, 0.20), Vector3(-2.9, y + FH - 0.16, 3.4))
	Geo.omni(self, Vector3(-2.9, y + FH - 0.60, 3.4), Color(1.0, 0.96, 0.90), 2.4, 12.0)
	# 楼层导视
	Bld.box(self, Vector3(0.16, 2.2, 1.4), Vector3(-2.9, y + 1.35, 6.9), "sign")
	Bld.label(self, "电梯\n1-33F", 0.0040, Vector3(-2.9, y + 1.55, 6.18), Vector3(0, 180, 0), Color(0.92, 0.96, 1.0))
	Bld.label(self, "ELEVATOR", 0.0022, Vector3(-2.9, y + 1.05, 6.18), Vector3(0, 180, 0), Color(0.6, 0.85, 0.9))
	# 电梯门 + 按钮
	Bld.label(self, "%dF" % 1, 0.012, Vector3(-2.9, y + 2.85, CAB_Z + 0.02), Vector3(0, 180, 0),
		Color(0.45, 0.78, 0.72))
	# 大堂灯
	for lz in [-6.0, 0.0, 6.0]:
		Geo.light_strip(self, Vector3(9.0, 0.06, 0.22), Vector3(0.0, y + FH - 0.16, lz))
		Geo.omni(self, Vector3(0.0, y + FH - 0.5, lz), Color(1.0, 0.96, 0.90), 1.8, 13.0)


# ---------------------------------------------------------------- 2~32F：空置办公层
func _floor_shell(f: int) -> void:
	var y: float = fy(f)
	# 顶棚（贴楼板下皮）
	Bld.box(self, Vector3(W - 0.6, 0.03, D - 0.6), Vector3(0, y + FH - 0.25, 0), "ceiling")
	for lz in [-6.0, 0.0, 6.0]:
		Geo.light_strip(self, Vector3(9.0, 0.06, 0.22), Vector3(0.0, y + FH - 0.16, lz))
	# 电梯门（简化版）+ 呼叫柱
	# 楼层牌
	Bld.box(self, Vector3(1.2, 0.42, 0.06), Vector3(-2.9, y + 2.86, CAB_Z + 0.32), "dark")
	Bld.label(self, "%dF" % f, 0.009, Vector3(-2.9, y + 2.86, CAB_Z + 0.36), Vector3(0, 180, 0),
		Color(0.55, 0.86, 0.78))
	# 空置提示
	if f not in [2, 3, 32]:
		Bld.box(self, Vector3(2.6, 0.5, 0.06), Vector3(6.5, y + 1.9, SZ1 + 1.7), "sign")
		Bld.label(self, "本层空置 · 待租", 0.0038, Vector3(6.5, y + 1.9, SZ1 + 1.66), Vector3(0, 180, 0),
			Color(0.90, 0.94, 1.0))
	# 每层补两盏主灯（原来只有 2/3/32F 有 omni，其余整层全黑）
	Geo.omni(self, Vector3(-9.0, y + FH - 0.6, -3.0), Color(1.0, 0.96, 0.90), 2.0, 16.0)
	Geo.omni(self, Vector3(9.0, y + FH - 0.6, -3.0), Color(1.0, 0.96, 0.90), 2.0, 16.0)
	# 附近几层摆点家具，别太空
	if f in [2, 3, 32]:
		for i in 4:
			var dx: float = -9.6 + float(i) * 2.6
			Bld.desk(self, Vector3(dx, y, -6.4), Vector3(1.5, 0.74, 0.75), "white")
			Bld.monitor(self, Vector3(dx, y + 0.74, -6.4), 0.5, 0.32, "screen_dim")
			Bld.chair(self, Vector3(dx, y, -5.3), "dark", 180.0)
			pc_points.append(Vector3(dx, y + 0.12, -5.3))
			pc_labels.append("小城国际 %dF · 工位电脑" % f)
		for i in 2:
			Bld.plant(self, Vector3(-11.6 + float(i) * 23.0, y, 7.4), 1.2)
		Geo.omni(self, Vector3(0.0, y + FH - 0.5, -4.0), Color(1.0, 0.95, 0.88), 1.6, 12.0)


# ---------------------------------------------------------------- 33F：公司
func _office_floor() -> void:
	var y: float = fy(TOP_FLOOR)
	# 地面（绕开楼梯洞口，不然最后一跑被地砖盖住）
	var holes33: Array = [[SX0, SX1, SZ0 + 1.2, SZ0 + 4.8]]
	for h in _shaft_holes():
		holes33.append(h)
	Bld.plate_holes(self, _body, -W * 0.5 + 0.3, W * 0.5 - 0.3, -D * 0.5 + 0.3, D * 0.5 - 0.3,
		holes33, y + 0.06, 0.04, "tile")
	# 顶棚（吊顶）
	Bld.box(self, Vector3(W - 0.6, 0.03, D - 0.6), Vector3(0, y + FH - 0.25, 0), "ceiling")
	# 顶棚灯（三排）
	for lz in [-7.0, -2.0, 5.0]:
		Geo.light_strip(self, Vector3(11.0, 0.06, 0.22), Vector3(-5.0, y + FH - 0.16, lz))
		Geo.omni(self, Vector3(-5.0, y + FH - 0.5, lz), Color(1.0, 0.96, 0.90), 1.9, 13.0)
	# 东半边补灯：会议室、老板办公室、打印区各一片
	for lp in [Vector3(4.0, y + FH - 0.55, -7.0), Vector3(4.0, y + FH - 0.55, 1.0),
			Vector3(9.5, y + FH - 0.55, 7.0), Vector3(-11.0, y + FH - 0.55, 1.0)]:
		Geo.light_strip(self, Vector3(3.0, 0.06, 0.18), Vector3(lp.x, y + FH - 0.16, lp.z))
		Geo.omni(self, lp, Color(1.0, 0.96, 0.90), 2.0, 14.0)
	# 楼层牌
	Bld.box(self, Vector3(1.4, 0.42, 0.06), Vector3(-2.9, y + 2.86, CAB_Z + 0.32), "dark")
	Bld.label(self, "33F", 0.009, Vector3(-2.9, y + 2.86, CAB_Z + 0.36), Vector3(0, 180, 0),
		Color(0.55, 0.86, 0.78))

	# ---- 前台（电梯厅出来正对）
	Bld.solid(self, _body, Vector3(3.8, 1.10, 0.78), Vector3(-4.4, y + 0.55, 6.6), "wood")
	Bld.box(self, Vector3(4.0, 0.10, 0.92), Vector3(-4.4, y + 1.16, 6.6), "white")
	Bld.box(self, Vector3(5.4, 0.62, 0.10), Vector3(-4.4, y + 2.75, 7.6), "sign")
	Bld.label(self, "小 城 科 技", 0.0060, Vector3(-4.4, y + 2.75, 7.52), Vector3(0, 180, 0))
	Bld.label(self, "XIAOCHENG TECH · 33F", 0.0026, Vector3(-4.4, y + 2.39, 7.52), Vector3(0, 180, 0),
		Color(0.65, 0.88, 0.90))
	Bld.plant(self, Vector3(-7.0, y, 6.9), 1.2)
	Bld.plant(self, Vector3(-1.8, y, 6.9), 1.2)

	# ---- 茶水间（西北角）
	var kx0 := -12.6
	var kz0 := 4.4
	Bld.solid(self, _body, Vector3(0.16, FH, D * 0.5 - 4.4), Vector3(kx0 + 3.9, y + FH * 0.5, 7.2), "wall")
	Bld.solid(self, _body, Vector3(3.9, FH, 0.16), Vector3(kx0 + 1.95, y + FH * 0.5, kz0), "wall")
	Bld.solid(self, _body, Vector3(3.2, 0.90, 0.62), Vector3(kx0 + 1.7, y + 0.45, kz0 + 0.55), "white")
	Bld.box(self, Vector3(3.2, 0.06, 0.70), Vector3(kx0 + 1.7, y + 0.93, kz0 + 0.55), "tile_warm")
	Bld.box(self, Vector3(0.42, 0.10, 0.42), Vector3(kx0 + 0.8, y + 0.86, kz0 + 0.55), "steel")   # 水槽
	Bld.box(self, Vector3(0.44, 0.52, 0.42), Vector3(kx0 + 2.2, y + 1.20, kz0 + 0.55), "dark")     # 咖啡机
	Bld.solid(self, _body, Vector3(0.68, 1.80, 0.66), Vector3(kx0 + 3.4, y + 0.90, kz0 + 0.55), "white")
	Bld.label(self, "茶水间", 0.0032, Vector3(kx0 + 1.95, y + 2.30, kz0 + 0.10), Vector3(0, 180, 0),
		Color(0.85, 0.92, 0.95))

	# ---- 开放式工位：3 排 × 4 列，面朝 +z
	for r in 3:
		for c in 4:
			var dx: float = -11.2 + float(c) * 2.55
			var dz: float = -8.2 + float(r) * 3.0
			Bld.desk(self, Vector3(dx, y, dz), Vector3(1.9, 0.74, 0.80), "white")
			Bld.monitor(self, Vector3(dx, y + 0.74, dz - 0.16), 0.54, 0.34, "screen" if (r + c) % 3 else "screen_dim")
			Bld.chair(self, Vector3(dx, y, dz + 1.05), "dark", 180.0)
			pc_points.append(Vector3(dx, y + 0.12, dz + 1.05))
			pc_labels.append("公司 · 开放工位 %s%d" % [["A", "B", "C"][r], c + 1])
			# 隔断
			if c < 3:
				Bld.box(self, Vector3(0.06, 0.52, 1.3), Vector3(dx + 1.28, y + 0.95, dz), "fabric")
	# 工位铭牌
	Bld.label(self, "开放工位 A 区", 0.0030, Vector3(-11.2, y + FH - 0.32, -9.2), Vector3(0, 0, 0),
		Color(0.55, 0.62, 0.68))

	# ---- 会议室（东北角，玻璃隔断）
	var mx0 := 7.6
	var mz0 := 2.6
	Bld.box(self, Vector3(0.06, FH - 0.2, D * 0.5 - mz0), Vector3(mx0, y + (FH - 0.2) * 0.5, (mz0 + D * 0.5) * 0.5), "glass_clear")
	Bld.box(self, Vector3(W * 0.5 - mx0, FH - 0.2, 0.06), Vector3((mx0 + W * 0.5) * 0.5, y + (FH - 0.2) * 0.5, mz0), "glass_clear")
	Bld.desk(self, Vector3(10.0, y, 6.6), Vector3(3.4, 0.74, 1.5), "wood")
	for i in 4:
		Bld.chair(self, Vector3(9.0 + float(i) * 0.9, y, 5.55), "fabric", 180.0)
		Bld.chair(self, Vector3(9.0 + float(i) * 0.9, y, 7.65), "fabric", 0.0)
	Bld.box(self, Vector3(1.2, 0.72, 0.06), Vector3(10.0, y + 1.75, 9.7), "dark")
	Bld.label(self, "会议室 · MEETING", 0.0032, Vector3(10.0, y + 2.55, mz0 + 0.12), Vector3(0, 180, 0),
		Color(0.85, 0.92, 0.96))

	# ---- 老板办公室（东南角，玻璃隔断 + 门洞）
	var bx0 := 7.4
	var bz0 := -1.4
	Bld.box(self, Vector3(0.07, FH - 0.15, -1.4 + D * 0.5), Vector3(bx0, y + (FH - 0.15) * 0.5, (bz0 + D * 0.5) * 0.5 + 0.0), "glass_clear")
	Bld.box(self, Vector3(W * 0.5 - bx0, FH - 0.15, 0.07), Vector3((bx0 + W * 0.5) * 0.5, y + (FH - 0.15) * 0.5, bz0), "glass_clear")
	# 玻璃门框 + 拉手
	Bld.box(self, Vector3(1.30, 2.30, 0.10), Vector3(10.6, y + 1.15, bz0), "glass")
	Bld.box(self, Vector3(0.05, 0.80, 0.05), Vector3(10.0, y + 1.15, bz0 + 0.10), "steel")
	Bld.label(self, "总经理办公室", 0.0034, Vector3(10.4, y + 2.42, bz0 + 0.14), Vector3(0, 180, 0),
		Color(0.9, 0.94, 0.98))
	# 大班台 + 老板椅 + 客椅
	Bld.solid(self, _body, Vector3(3.0, 0.76, 1.40), Vector3(10.4, y + 0.38, -6.4), "wood_dark")
	Bld.box(self, Vector3(3.2, 0.08, 1.55), Vector3(10.4, y + 0.80, -6.4), "wood")
	Bld.chair(self, Vector3(10.4, y, -7.5), "dark", 0.0)
	Bld.chair(self, Vector3(9.2, y, -5.4), "fabric", 0.0)
	Bld.chair(self, Vector3(11.6, y, -5.4), "fabric", 0.0)
	# 桌上：电脑 + 台灯 + 文件 + 笔筒
	Bld.computer(self, Vector3(10.9, y + 0.78, -6.7), 180.0)
	pc_points.append(Vector3(10.9, y + 0.12, -5.35))
	pc_labels.append("公司 · 老板办公室电脑")
	Bld.box(self, Vector3(0.16, 0.36, 0.16), Vector3(9.4, y + 0.98, -6.9), "lamp")
	Bld.box(self, Vector3(0.34, 0.06, 0.46), Vector3(9.9, y + 0.86, -6.2), "white")
	Bld.cyl(self, 0.06, 0.12, Vector3(11.6, y + 0.92, -6.1), "steel", Vector3.ZERO, 10)
	# 书柜（东墙）
	Bld.solid(self, _body, Vector3(0.42, 2.10, 2.40), Vector3(W * 0.5 - 0.5, y + 1.05, -2.6), "wood")
	for i in 4:
		Bld.box(self, Vector3(0.36, 0.03, 2.30), Vector3(W * 0.5 - 0.50, y + 0.45 + float(i) * 0.48, -2.6), "wood_dark")
		for j in 6:
			Bld.box(self, Vector3(0.24, 0.32, 0.16), Vector3(W * 0.5 - 0.50, y + 0.62 + float(i) * 0.48, -3.6 + float(j) * 0.36),
				"fabric" if (i + j) % 3 == 0 else ("white" if (i + j) % 3 == 1 else "accent"))
	# 保险柜
	Bld.solid(self, _body, Vector3(0.72, 0.90, 0.72), Vector3(W * 0.5 - 1.10, y + 0.45, -0.4), "dark")
	Bld.cyl(self, 0.11, 0.06, Vector3(W * 0.5 - 1.10, y + 0.55, 0.02), "steel", Vector3(90, 0, 0), 12)
	# 会客沙发 + 茶几 + 地毯
	Bld.box(self, Vector3(3.4, 0.02, 3.0), Vector3(11.2, y + 0.03, -3.2), "fabric")
	Bld.solid(self, _body, Vector3(2.40, 0.42, 0.90), Vector3(11.6, y + 0.21, -2.0), "fabric_warm")
	Bld.solid(self, _body, Vector3(2.40, 0.80, 0.22), Vector3(11.6, y + 0.58, -1.68), "fabric_warm")
	Bld.solid(self, _body, Vector3(1.20, 0.38, 0.70), Vector3(11.4, y + 0.19, -3.6), "wood_dark")
	Bld.plant(self, Vector3(8.6, y, -9.0), 1.3)
	# 落地窗边小景
	Bld.box(self, Vector3(0.34, 1.10, 0.34), Vector3(8.2, y + 0.55, -8.9), "white")
	Geo.light_strip(self, Vector3(1.6, 0.06, 0.16), Vector3(10.6, y + FH - 0.16, -5.0))
	Geo.omni(self, Vector3(10.4, y + FH - 0.55, -5.4), Color(1.0, 0.93, 0.84), 1.9, 13.0)

	# ---- 打印区 + 绿植
	Bld.solid(self, _body, Vector3(1.20, 1.00, 0.70), Vector3(3.0, y + 0.50, -9.0), "white")
	Bld.box(self, Vector3(1.10, 0.16, 0.60), Vector3(3.0, y + 1.08, -9.0), "dark")
	Bld.plant(self, Vector3(6.4, y, -9.2), 1.25)
	Bld.plant(self, Vector3(-12.2, y, -8.6), 1.25)


# ---------------------------------------------------------------- 屋顶
func _roof() -> void:
	var y: float = fy(FLOORS) + FH + 0.30
	Bld.plate_hole(self, _body, -W * 0.5, W * 0.5, -D * 0.5, D * 0.5, SX0, SX1, SZ0 + 1.2, SZ0 + 3.6, y, 0.30, "conc")
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(W, 1.10, 0.26), Vector3(0, y + 0.55, sgn * D * 0.5), "conc")
		Bld.solid(self, _body, Vector3(0.26, 1.10, D), Vector3(sgn * W * 0.5, y + 0.55, 0), "conc")
	# 屋顶机房 + 电梯机房 + 天线 + 航标灯
	Bld.box(self, Vector3(7.0, 3.0, 5.0), Vector3(-6.0, y + 1.5, 3.0), "wall")
	Bld.box(self, Vector3(7.2, 0.16, 5.2), Vector3(-6.0, y + 3.06, 3.0), "conc_dark")
	Bld.cyl(self, 0.10, 9.0, Vector3(6.0, y + 4.5, -5.0), "steel", Vector3.ZERO, 8)
	Bld.box(self, Vector3(0.34, 0.34, 0.34), Vector3(6.0, y + 9.1, -5.0), "beacon")
