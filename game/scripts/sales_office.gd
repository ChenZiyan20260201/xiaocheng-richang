extends Node3D
class_name SalesOffice
## 小城·云栖里 售楼处：公寓北侧临街的单层玻璃盒子，正对公交站。
## 里面一个沙盘、一张前台、三面户型价目牌、一组洽谈桌椅。

const W := 14.0
const D := 8.0
const H := 3.6
const Y0 := 0.12

var _body: StaticBody3D
var desk_local := Vector3.ZERO


func build() -> void:
	_body = Geo.solid(self, "SalesBody", 1)
	_ground()
	_shell()
	_interior()
	_sign()


func _ground() -> void:
	Bld.solid(self, _body, Vector3(W + 2.0, 0.20, D + 2.0), Vector3(0, Y0 - 0.10, 0), "conc")
	# 门前广场砖 + 台阶
	Bld.solid(self, _body, Vector3(W + 1.0, 0.08, 3.0), Vector3(0, 0.04, D * 0.5 + 2.2), "tile_warm")
	Bld.solid(self, _body, Vector3(6.0, 0.06, 1.0), Vector3(0, 0.03, D * 0.5 + 3.8), "conc")


func _shell() -> void:
	# 地板
	Bld.solid(self, _body, Vector3(W, 0.08, D), Vector3(0, Y0 + 0.04, 0), "tile_warm")
	# 屋顶（整块，带挑檐）
	Bld.solid(self, _body, Vector3(W + 1.4, 0.26, D + 1.4), Vector3(0, Y0 + H + 0.13, 0), "conc_dark")
	# 后墙（z-）与两侧墙
	Bld.solid(self, _body, Vector3(W, H, 0.24), Vector3(0, Y0 + H * 0.5, -D * 0.5), "wall_warm")
	for sx in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(0.24, H, D), Vector3(sx * W * 0.5, Y0 + H * 0.5, 0), "wall_warm")
	# 前脸（z+）：整面玻璃 + 中间大门洞
	Bld.door_wall(self, _body, Vector3(-W * 0.5, 0, D * 0.5), Vector3(W * 0.5, 0, D * 0.5),
		Y0, H, 13.6, 2.72, 0.5)
	for x0 in [[-W * 0.5, -1.7], [1.7, W * 0.5]]:
		for x1 in [x0]:
			var w: float = float(x1[1]) - float(x1[0])
			Bld.box(self, Vector3(w - 0.3, 2.55, 0.05), Vector3((float(x1[0]) + float(x1[1])) * 0.5, Y0 + 1.40, D * 0.5 + 0.06), "glass_clear")
			Bld.box(self, Vector3(w, 0.09, 0.10), Vector3((float(x1[0]) + float(x1[1])) * 0.5, Y0 + 0.16, D * 0.5 + 0.06), "steel")
	# 自动门：中间留 3.4 米开口，两侧门扇贴边收起，门楣加感应器
	for sgn in [-1.0, 1.0]:
		Bld.box(self, Vector3(1.62, 2.62, 0.06), Vector3(sgn * 2.52, Y0 + 1.35, D * 0.5 + 0.10), "glass_clear")
		Bld.box(self, Vector3(0.07, 1.00, 0.08), Vector3(sgn * 1.78, Y0 + 1.30, D * 0.5 + 0.14), "steel")
	Bld.box(self, Vector3(3.4, 0.14, 0.22), Vector3(0, Y0 + 2.72, D * 0.5 + 0.02), "steel")
	Bld.box(self, Vector3(0.5, 0.10, 0.16), Vector3(0, Y0 + 2.60, D * 0.5 + 0.16), "steel")
	# 背面（朝公寓）：也开一扇窗 + 小招牌，从公寓出来就看得见
	Bld.box(self, Vector3(4.4, 2.2, 0.06), Vector3(0, Y0 + 1.35, -D * 0.5 - 0.05), "glass_clear")
	Bld.box(self, Vector3(4.8, 0.09, 0.10), Vector3(0, Y0 + 0.22, -D * 0.5 - 0.10), "steel")
	Bld.box(self, Vector3(6.4, 0.70, 0.16), Vector3(0, Y0 + 3.0, -D * 0.5 - 0.16), "sign")
	Bld.label(self, "云 栖 里 售 楼 处", 0.0044, Vector3(0, Y0 + 3.0, -D * 0.5 - 0.26), Vector3(0, 0, 0))
	# 门头雨棚
	Bld.box(self, Vector3(W + 0.8, 0.16, 2.0), Vector3(0, Y0 + 3.15, D * 0.5 + 0.95), "steel")
	for sx in [-6.0, 6.0]:
		Bld.box(self, Vector3(0.16, 3.1, 0.16), Vector3(sx, Y0 + 1.58, D * 0.5 + 1.75), "steel")


func _interior() -> void:
	# 沙盘台（正对大门的玻璃台，楼盘模型摆在上面）
	Bld.solid(self, _body, Vector3(4.6, 0.80, 2.4), Vector3(0, Y0 + 0.40, 0.6), "ceiling")
	Bld.box(self, Vector3(4.7, 0.10, 2.5), Vector3(0, Y0 + 0.86, 0.6), "conc")
	_make_model(Vector3(0, Y0 + 0.91, 0.6))
	# 前台（东侧，对着门）
	Bld.solid(self, _body, Vector3(0.85, 1.10, 3.2), Vector3(W * 0.5 - 0.75, Y0 + 0.55, -1.2), "wood_dark")
	Bld.box(self, Vector3(1.0, 0.10, 3.4), Vector3(W * 0.5 - 0.75, Y0 + 1.15, -1.2), "white")
	Bld.label(self, "销 售 中 心", 0.0030, Vector3(W * 0.5 - 0.82, Y0 + 1.72, -1.2), Vector3(0, -90, 0),
		Color(0.95, 0.92, 0.84))
	# 白色吊顶（不然抬头是一片深灰的屋面板）
	Bld.box(self, Vector3(W - 0.5, 0.04, D - 0.5), Vector3(0, Y0 + H - 0.08, 0), "ceiling")
	# 户型价目牌（后墙三块，白底深字更好读）
	var prices := [
		["133㎡ · 三室两厅", "¥22,434,706"],
		["168,682 元/㎡", "均价"],
		["33F · 两梯两户", "2026 现房"],
	]
	for i in 3:
		var px: float = -4.2 + float(i) * 4.2
		Bld.box(self, Vector3(3.72, 1.47, 0.05), Vector3(px, Y0 + 2.00, -D * 0.5 + 0.15), "steel")
		Bld.box(self, Vector3(3.60, 1.35, 0.05), Vector3(px, Y0 + 2.00, -D * 0.5 + 0.18), "white")
		Bld.label(self, prices[i][0], 0.0056, Vector3(px, Y0 + 2.38, -D * 0.5 + 0.22), Vector3(0, 0, 0),
			Color(0.08, 0.13, 0.20))
		Bld.label(self, prices[i][1], 0.0072, Vector3(px, Y0 + 1.80, -D * 0.5 + 0.22), Vector3(0, 0, 0),
			Color(0.78, 0.26, 0.10))
	# 洽谈桌椅（西侧）
	Bld.desk(self, Vector3(-3.8, Y0, -2.2), Vector3(1.9, 0.74, 1.0), "wood")
	for i in 2:
		Bld.chair(self, Vector3(-4.5 + float(i) * 1.4, Y0, -3.3), "fabric_warm", 0.0)
		Bld.chair(self, Vector3(-4.5 + float(i) * 1.4, Y0, -1.1), "fabric_warm", 180.0)
	Bld.plant(self, Vector3(-W * 0.5 + 0.9, Y0, -D * 0.5 + 0.9), 1.25)
	Bld.plant(self, Vector3(W * 0.5 - 1.4, Y0, D * 0.5 - 1.2), 1.15)
	# 灯
	for lx in [-4.0, 0.0, 4.0]:
		Geo.light_strip(self, Vector3(3.0, 0.05, 0.16), Vector3(lx, Y0 + H - 0.14, 1.8))
		Geo.omni(self, Vector3(lx, Y0 + H - 0.50, 1.6), Color(1.0, 0.92, 0.82), 2.0, 11.0)
	Geo.omni(self, Vector3(0.0, Y0 + 1.60, 0.4), Color(1.0, 0.95, 0.88), 1.2, 4.5)
	# 沙盘旁的站位点
	desk_local = Vector3(0.0, Y0 + 0.06, 2.35)


## 沙盘里的迷你楼盘：一栋塔楼 + 两栋多层 + 树 + 路
func _make_model(base: Vector3) -> void:
	# 底盘与草地
	Bld.box(self, Vector3(4.2, 0.03, 2.1), base + Vector3(0, 0.02, 0), "grass")
	for sz in [-1.0, 1.0]:
		Bld.box(self, Vector3(4.26, 0.045, 0.05), base + Vector3(0, 0.022, sz * 1.06), "white")
	for sx in [-1.0, 1.0]:
		Bld.box(self, Vector3(0.05, 0.045, 2.12), base + Vector3(sx * 2.11, 0.022, 0), "white")
	# 沙盘里的路：一条南北向 + 一条东西向
	Bld.box(self, Vector3(0.34, 0.035, 2.1), base + Vector3(-0.02, 0.025, 0), "conc")
	Bld.box(self, Vector3(4.2, 0.035, 0.26), base + Vector3(0, 0.025, 0.86), "conc")
	# 人行道打点
	for i in 6:
		Bld.box(self, Vector3(0.30, 0.01, 0.03), base + Vector3(-0.02, 0.045, -0.95 + float(i) * 0.36), "white")
	# 迷你塔楼（33F 缩成 0.86 米高）：白墙 + 每 3 层一道深色层线 + 底层门厅
	Bld.box(self, Vector3(0.40, 0.86, 0.32), base + Vector3(-0.55, 0.47, 0.0), "white")
	Bld.box(self, Vector3(0.402, 0.055, 0.322), base + Vector3(-0.55, 0.075, 0.0), "glass_clear")
	for i in 10:
		Bld.box(self, Vector3(0.404, 0.006, 0.324), base + Vector3(-0.55, 0.13 + float(i) * 0.076, 0.0), "steel")
	Bld.box(self, Vector3(0.44, 0.024, 0.36), base + Vector3(-0.55, 0.905, 0.0), "conc_dark")
	Bld.box(self, Vector3(0.30, 0.030, 0.24), base + Vector3(-0.55, 0.925, 0.0), "conc")
	# 旁边的公寓（矮三层）
	Bld.box(self, Vector3(0.36, 0.24, 0.30), base + Vector3(0.45, 0.12, 0.30), "wall_warm")
	Bld.box(self, Vector3(0.24, 0.16, 0.22), base + Vector3(0.95, 0.08, -0.45), "wall_warm")
	# 售楼处自己
	Bld.box(self, Vector3(0.30, 0.10, 0.18), base + Vector3(-0.55, 0.05, 0.62), "glass_clear")
	# 公交站台 + 站牌（沙盘上也标出来）
	Bld.box(self, Vector3(0.60, 0.02, 0.08), base + Vector3(0.0, 0.02, 0.86), "conc")
	Bld.cyl(self, 0.012, 0.14, base + Vector3(-0.18, 0.07, 0.86), "sign", Vector3.ZERO, 8)
	# 树
	for p in [Vector3(-1.55, 0, -0.6), Vector3(-1.35, 0, 0.55), Vector3(1.55, 0, 0.55), Vector3(1.60, 0, -0.55)]:
		Geo.sphere(self, 0.08, base + p + Vector3(0, 0.12, 0), Bld.m("leaf"), Vector3(1, 0.9, 1))
		Bld.cyl(self, 0.012, 0.10, base + p + Vector3(0, 0.05, 0), "wood_dark", Vector3.ZERO, 6)


func _sign() -> void:
	Bld.box(self, Vector3(W + 0.6, 1.05, 0.22), Vector3(0, Y0 + H + 0.72, D * 0.5 + 0.30), "sign")
	Bld.label(self, "小 城 · 云 栖 里   售 楼 处", 0.0060, Vector3(0, Y0 + H + 0.86, D * 0.5 + 0.44), Vector3.ZERO)
	Bld.label(self, "33F  ·  168,682 元/㎡  ·  现房发售", 0.0034, Vector3(0, Y0 + H + 0.52, D * 0.5 + 0.44),
		Vector3.ZERO, Color(1.0, 0.88, 0.60))
