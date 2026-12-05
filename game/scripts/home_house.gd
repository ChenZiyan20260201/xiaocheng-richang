extends Node3D
class_name HomeHouse
## 六层住宅楼（无电梯，双跑楼梯）：1F 门厅 + 2/3/4/6F 一梯两户 + 5F 玩家家（全屋家具 + 一台电脑）。
## 全部在本地坐标建模，root 自身放在楼中心。

const W := 16.0
const D := 13.0
const FH := 3.0
const FLOORS := 6
const Y0 := 0.12
const HOME_FLOOR := 5

## 楼梯核心筒（本地坐标）
const CX0 := -7.9
const CX1 := -4.3
const CZ0 := -6.3
const CZ1 := -0.3
## 楼板区域（楼梯间以东）
const PX0 := -4.3
const PX1 := 8.0
const PZ0 := -6.3
const PZ1 := 6.3

var _body: StaticBody3D
var pc_local := Vector3.ZERO
var spawn_local := Vector3.ZERO


func build() -> void:
	_body = Geo.solid(self, "HomeBody", 1)
	_shell()
	_floors()
	_ground_floor()
	_upper_floor_typical(2)
	_upper_floor_typical(3)
	_upper_floor_typical(4)
	_upper_floor_typical(6)
	_home_floor()
	_roof()


func _y(f: int) -> float:
	return Y0 + float(f - 1) * FH


# ---------------------------------------------------------------- 外壳
func _shell() -> void:
	var h: float = float(FLOORS) * FH
	# 底板（整块，楼梯第一跑直接坐在上面，1F 不留坑）
	Bld.solid(self, _body, Vector3(W, 0.30, D), Vector3(0, Y0 - 0.15, 0), "conc")
	# 外墙：四面逐层做窗带
	for f in range(1, FLOORS + 1):
		var y: float = _y(f)
		# 东立面（临街）——1F 开门，2F 以上开窗
		if f == 1:
			Bld.door_wall(self, _body, Vector3(PX1, 0, PZ0), Vector3(PX1, 0, PZ1), y, FH,
				2.2, 2.5, 0.548, 0.30)
		else:
			Bld.wall_band(self, _body, Vector3(PX1, 0, PZ0), Vector3(PX1, 0, PZ1), y, 0.95, 2.55, FH)
		# 西立面（楼梯间那侧）
		Bld.wall_band(self, _body, Vector3(-W * 0.5, 0, -D * 0.5), Vector3(-W * 0.5, 0, D * 0.5), y, 1.0, 2.5, FH)
		# 南 / 北立面
		Bld.wall_band(self, _body, Vector3(-W * 0.5, 0, -D * 0.5), Vector3(W * 0.5, 0, -D * 0.5), y, 0.95, 2.55, FH)
		Bld.wall_band(self, _body, Vector3(-W * 0.5, 0, D * 0.5), Vector3(W * 0.5, 0, D * 0.5), y, 0.95, 2.55, FH)
		# 窗台线（立面分缝）
		box(Vector3(W + 0.16, 0.10, 0.16), Vector3(0, y + 0.90, D * 0.5), "conc_dark")
		box(Vector3(W + 0.16, 0.10, 0.16), Vector3(0, y + 0.90, -D * 0.5), "conc_dark")
	# 楼梯核心筒外墙（西侧那段墙一直通高）
	Bld.solid(self, _body, Vector3(0.24, h, CZ1 - CZ0 + 0.1), Vector3(CX0 - 0.12, Y0 + h * 0.5, (CZ0 + CZ1) * 0.5), "wall")


# ---------------------------------------------------------------- 楼梯 + 各层楼板
func _floors() -> void:
	# 5 跑：1F→2F … 5F→6F（6 层楼只需 5 跑）
	Bld.stairs(self, _body, Vector3(CX0, Y0, CZ0), FLOORS - 1, FH, CX1 - CX0, CZ1 - CZ0)
	# 1F 也要能进楼梯间，梯井南侧同样封墙
	Bld.door_wall(self, _body, Vector3(CX1, 0, CZ0), Vector3(CX1, 0, CZ1), Y0, FH, 1.0, 2.1, 0.10)
	Bld.solid(self, _body, Vector3(CX1 - CX0, FH, 0.22),
		Vector3((CX0 + CX1) * 0.5, Y0 + FH * 0.5, CZ1 + 0.11), "wall")
	# 2F~6F 的楼板 / 楼梯门 / 南墙 / 顶棚
	for f in range(2, FLOORS + 1):
		var y: float = _y(f)
		# 楼板铺满核心筒 + 楼板区，只留楼梯洞口（x CX0..CX1 / z CZ0..CZ0+4.8）
		Bld.plate_hole(self, _body, CX0, PX1, PZ0, PZ1, CX0, CX1, CZ0, CZ0 + 4.8, y, 0.22, "conc")
		# 楼梯间吸顶灯（每层一盏，别让梯井里全靠摸）
		Geo.omni(self, Vector3((CX0 + CX1) * 0.5, y + FH - 0.55, CZ0 + 2.4),
			Color(1.0, 0.95, 0.88), 1.7, 10.0)
		# 楼梯间与楼层之间的墙 + 每层的入户门洞（门正对北端到达平台 z≈-5.7）
		Bld.door_wall(self, _body, Vector3(CX1, 0, CZ0), Vector3(CX1, 0, CZ1), y, FH, 1.0, 2.1, 0.10)
		# 楼梯间南墙（z=-0.3 之外是空的，封住免得从梯井往下掉）
		Bld.solid(self, _body, Vector3(CX1 - CX0, FH, 0.22),
			Vector3((CX0 + CX1) * 0.5, y + FH * 0.5, CZ1 + 0.11), "wall")
		# 顶棚（贴楼板下皮，用微自发光吊顶，不然抬头一片黑）
		box(Vector3(PX1 - PX0, 0.03, PZ1 - PZ0), Vector3((PX0 + PX1) * 0.5, y + FH - 0.24, (PZ0 + PZ1) * 0.5), "ceiling")
		Geo.light_strip(self, Vector3(1.9, 0.05, 0.16), Vector3((PX0 + PX1) * 0.5, y + FH - 0.14, 0.0))
		if f in [1, 2, 3]:
			Geo.omni(self, Vector3((PX0 + PX1) * 0.5, y + FH - 0.45, 0.0), Color(1.0, 0.93, 0.82), 1.5, 11.0)


# ---------------------------------------------------------------- 1F 门厅
func _ground_floor() -> void:
	var y: float = _y(1)
	var dz := 0.6
	# 门口平台（顶面与 1F 楼面齐平）+ 一级踏步
	Bld.solid(self, _body, Vector3(2.6, 0.12, 4.4), Vector3(PX1 + 1.3, 0.06, dz), "conc")
	Bld.solid(self, _body, Vector3(0.7, 0.06, 4.4), Vector3(PX1 + 2.9, 0.03, dz), "conc")
	# 雨棚 + 两根钢柱
	Bld.box(self, Vector3(4.8, 0.26, 3.2), Vector3(PX1 + 2.1, y + 2.52, dz), "conc_dark")
	Bld.box(self, Vector3(4.4, 0.05, 2.9), Vector3(PX1 + 2.1, y + 2.34, dz), "lamp")
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(0.22, 2.39, 0.22), Vector3(PX1 + 4.0, y + 1.20, dz + sgn * 1.32), "steel")
	# 1F 临街落地窗（门两侧）
	for sgn in [-1.0, 1.0]:
		Bld.box(self, Vector3(0.08, 1.85, 2.6), Vector3(PX1 + 0.17, y + 1.35, dz + sgn * 3.0), "glass_facade")
		Bld.box(self, Vector3(0.16, 2.10, 0.12), Vector3(PX1 + 0.17, y + 1.35, dz + sgn * 1.72), "steel")
		Bld.box(self, Vector3(0.16, 2.10, 0.12), Vector3(PX1 + 0.17, y + 1.35, dz + sgn * 4.28), "steel")
		Bld.box(self, Vector3(0.16, 0.10, 2.66), Vector3(PX1 + 0.17, y + 2.38, dz + sgn * 3.0), "steel")
	# 门套（正面一圈）
	Bld.box(self, Vector3(0.40, 0.16, 2.76), Vector3(PX1 + 0.17, y + 2.58, dz), "steel")
	for sgn in [-1.0, 1.0]:
		Bld.box(self, Vector3(0.40, 2.50, 0.16), Vector3(PX1 + 0.17, y + 1.25, dz + sgn * 1.18), "steel")
	# 两扇玻璃门，往外开 78°，明显是能进出的开口
	for sgn in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(PX1 + 0.22, y + 1.18, dz + sgn * 1.02)
		piv.rotation.y = deg_to_rad(sgn * 78.0)
		add_child(piv)
		Bld.box(piv, Vector3(0.05, 2.32, 1.04), Vector3(0, 0, -sgn * 0.52), "glass_clear")
		Bld.box(piv, Vector3(0.07, 0.10, 0.60), Vector3(0, 0.10, -sgn * 0.80), "steel")
	# 楼名牌：挂在雨棚前沿，别跟墙面抢位置
	var sign_x: float = PX1 + 4.44
	Bld.box(self, Vector3(0.12, 0.40, 3.0), Vector3(sign_x, y + 2.52, dz), "sign")
	Bld.label(self, "小城公寓 · 3 号楼", 0.0060, Vector3(sign_x + 0.08, y + 2.52, dz), Vector3(0, 90, 0))
	# 门口地垫 + 门厅主灯（原来 1F 只有灯带没灯，进门一片黑）
	Geo.light_strip(self, Vector3(2.2, 0.06, 0.20), Vector3(1.6, y + FH - 0.14, dz))
	Geo.omni(self, Vector3(1.6, y + FH - 0.55, dz), Color(1.0, 0.95, 0.88), 2.2, 14.0)
	Bld.box(self, Vector3(1.3, 0.02, 1.7), Vector3(PX1 - 0.85, y + 0.08, dz), "tile_warm")
	# 门厅吊顶
	box(Vector3(PX1 - PX0, 0.03, PZ1 - PZ0), Vector3((PX0 + PX1) * 0.5, y + FH - 0.24, (PZ0 + PZ1) * 0.5), "ceiling")
	# 门厅地面（水磨石）
	Bld.solid(self, _body, Vector3(PX1 - PX0, 0.06, PZ1 - PZ0), Vector3((PX0 + PX1) * 0.5, y + 0.03, (PZ0 + PZ1) * 0.5), "tile")
	# 信箱（东墙内侧）
	for i in 6:
		var z: float = -2.6 + float(i) * 0.42
		Bld.box(self, Vector3(0.30, 0.34, 0.38), Vector3(PX1 - 0.5, y + 1.35, z), "steel")
		Bld.box(self, Vector3(0.02, 0.06, 0.10), Vector3(PX1 - 0.66, y + 1.30, z), "dark")
	# 公告栏
	Bld.box(self, Vector3(0.06, 1.10, 2.0), Vector3(PX0 + 0.10, y + 1.55, 3.2), "sign")
	Bld.label(self, "公 告 栏", 0.0042, Vector3(PX0 + 0.14, y + 1.95, 3.2), Vector3(0, 90, 0), Color(0.9, 0.95, 1.0))
	# 长椅 + 绿植
	Bld.desk(self, Vector3(PX1 - 3.4, y, 3.6), Vector3(1.8, 0.42, 0.5), "wood")
	Bld.plant(self, Vector3(PX0 + 0.9, y, -4.6), 1.0)
	Bld.plant(self, Vector3(PX1 - 1.0, y, -4.9), 1.1)
	Geo.light_strip(self, Vector3(2.4, 0.06, 0.20), Vector3(-2.0, y + FH - 0.14, -3.0))
	Geo.omni(self, Vector3(-2.0, y + FH - 0.55, -3.0), Color(1.0, 0.95, 0.88), 2.0, 13.0)
	# 楼层指示
	Bld.box(self, Vector3(0.06, 0.9, 0.62), Vector3(CX1 + 0.15, y + 2.0, CZ0 + 0.9), "sign")
	Bld.label(self, "楼梯\n2-6F", 0.0038, Vector3(CX1 + 0.20, y + 2.0, CZ0 + 0.9), Vector3(0, 90, 0),
		Color(0.9, 0.96, 1.0))


# ---------------------------------------------------------------- 2/3/4/6F：一梯两户
func _upper_floor_typical(f: int) -> void:
	var y: float = _y(f)
	# 走道地面
	Bld.solid(self, _body, Vector3(PX1 - PX0, 0.04, 2.2), Vector3((PX0 + PX1) * 0.5, y + 0.02, 0.0), "tile")
	# 走道两端墙
	Bld.box(self, Vector3(PX1 - PX0, FH - 0.02, 0.16), Vector3((PX0 + PX1) * 0.5, y + FH * 0.5, -1.2), "wall")
	Bld.box(self, Vector3(PX1 - PX0, FH - 0.02, 0.16), Vector3((PX0 + PX1) * 0.5, y + FH * 0.5, 1.2), "wall")
	# 两户入户门（北户 501/601…、南户 502）
	for sgn in [1.0, -1.0]:
		var z: float = 1.2 if sgn > 0.0 else -1.2
		Bld.box(self, Vector3(0.96, 2.05, 0.10), Vector3(1.9, y + 1.02, z + sgn * 0.06), "wood_dark")
		Bld.box(self, Vector3(0.10, 0.10, 0.04), Vector3(2.30, y + 1.02, z + sgn * 0.13), "steel")
		var num := f * 100 + (1 if sgn > 0.0 else 2)
		Bld.box(self, Vector3(0.30, 0.16, 0.03), Vector3(1.9, y + 2.20, z + sgn * 0.10), "white")
		Bld.label(self, str(num), 0.0035, Vector3(1.9, y + 2.20, z + sgn * 0.13),
			Vector3(0, 0, 0) if sgn > 0.0 else Vector3(0, 180, 0), Color(0.15, 0.18, 0.22))
	# 楼层号
	Bld.label(self, "%dF" % f, 0.010, Vector3(CX1 + 0.30, y + 2.20, -3.4), Vector3(0, 90, 0),
		Color(0.22, 0.28, 0.34))
	# 走道灯
	Geo.light_strip(self, Vector3(1.2, 0.05, 0.14), Vector3(2.2, y + FH - 0.14, 0.0))
	Geo.omni(self, Vector3(2.2, y + FH - 0.55, 0.0), Color(1.0, 0.95, 0.88), 1.8, 12.0)


# ---------------------------------------------------------------- 5F：玩家家
func _home_floor() -> void:
	var y: float = _y(HOME_FLOOR)
	var fy: float = y + 0.02
	# 全屋地面（木地板）
	Bld.solid(self, _body, Vector3(PX1 - PX0, 0.04, PZ1 - PZ0), Vector3((PX0 + PX1) * 0.5, fy, (PZ0 + PZ1) * 0.5), "wood")
	# 入户门（楼梯间那面）
	Bld.box(self, Vector3(0.10, 2.05, 0.96), Vector3(CX1 + 0.05, y + 1.02, -5.6), "wood_dark")
	Bld.label(self, "501", 0.0042, Vector3(CX1 + 0.12, y + 2.24, -5.6), Vector3(0, 90, 0), Color(0.25, 0.22, 0.20))

	# ---- 隔墙：玄关 / 客厅 / 厨房 / 卧室 / 卫生间
	# 玄关与客厅之间（x=-1.6），留 1.1m 门洞
	Bld.door_wall(self, _body, Vector3(-1.6, 0, PZ0), Vector3(-1.6, 0, -3.4), y, FH, 1.1, 2.2, 0.75)
	# 卫生间西墙（x=4.5），门洞朝客厅
	Bld.door_wall(self, _body, Vector3(4.5, 0, PZ0), Vector3(4.5, 0, -2.5), y, FH, 0.9, 2.1, 0.55)
	# 卫生间北墙（z=-2.5）
	Bld.box(self, Vector3(PX1 - 4.5, FH, 0.18), Vector3((4.5 + PX1) * 0.5, y + FH * 0.5, -2.5), "wall")
	# 厨房/卧室与客厅之间（z=0.9）：从 x=-1.6 到 3.2 是开放厨房口，其余是墙
	Bld.box(self, Vector3(3.2 - PX0, FH, 0.18), Vector3((PX0 + 3.2) * 0.5, y + FH * 0.5, 0.9), "wall")
	Bld.door_wall(self, _body, Vector3(3.2, 0, 0.9), Vector3(PX1, 0, 0.9), y, FH, 1.0, 2.2, 0.28)
	# 厨房与卧室之间（x=3.4，z>0.9）
	Bld.box(self, Vector3(0.18, FH, PZ1 - 0.9), Vector3(3.4, y + FH * 0.5, (0.9 + PZ1) * 0.5), "wall")

	# ---- 玄关家具
	Bld.solid(self, _body, Vector3(0.36, 1.10, 1.60), Vector3(CX1 + 0.30, fy + 0.55, -4.4), "wood")
	Bld.label(self, "鞋 柜", 0.0030, Vector3(CX1 + 0.49, fy + 1.15, -4.4), Vector3(0, 90, 0), Color(0.9, 0.9, 0.9))
	Bld.box(self, Vector3(0.04, 0.90, 0.60), Vector3(CX1 + 0.14, fy + 1.55, -4.4), "glass_clear")
	# 挂衣钩
	for i in 3:
		Bld.box(self, Vector3(0.10, 0.06, 0.06), Vector3(CX1 + 0.22, fy + 1.75, -3.9 + float(i) * 0.4), "steel")

	# ---- 客厅：沙发 + 茶几 + 地毯 + 电视柜 + 书架
	var rz := -3.0
	Bld.box(self, Vector3(4.6, 0.02, 5.4), Vector3(1.2, fy + 0.02, rz), "fabric")           # 地毯
	# 沙发（靠 x=-1.3 一侧，面朝 +x）
	Bld.solid(self, _body, Vector3(0.95, 0.42, 2.60), Vector3(-0.80, fy + 0.21, rz), "fabric_warm")
	Bld.solid(self, _body, Vector3(0.26, 0.95, 2.60), Vector3(-1.16, fy + 0.48, rz), "fabric_warm")
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(0.95, 0.30, 0.26), Vector3(-0.80, fy + 0.57, rz + sgn * 1.17), "fabric_warm")
	for i in 3:
		Bld.box(self, Vector3(0.16, 0.30, 0.44), Vector3(-1.00, fy + 0.60, rz - 0.8 + float(i) * 0.8), "white")
	# 茶几
	Bld.solid(self, _body, Vector3(1.10, 0.40, 1.70), Vector3(1.10, fy + 0.20, rz), "wood_dark")
	Bld.box(self, Vector3(0.26, 0.06, 0.26), Vector3(1.10, fy + 0.42, rz - 0.4), "white")
	Bld.box(self, Vector3(0.42, 0.05, 0.30), Vector3(1.10, fy + 0.43, rz + 0.35), "dark")
	# 电视柜 + 电视（靠 x=4.4 的墙，面朝 -x）
	Bld.solid(self, _body, Vector3(0.42, 0.52, 2.30), Vector3(4.18, fy + 0.26, rz), "wood_dark")
	Bld.box(self, Vector3(0.08, 0.86, 1.52), Vector3(4.02, fy + 1.32, rz), "dark")
	Bld.box(self, Vector3(0.03, 0.76, 1.42), Vector3(3.97, fy + 1.32, rz), "screen")
	# 书架（靠南墙 z=-6.0，面朝 +z）
	Bld.solid(self, _body, Vector3(1.70, 2.05, 0.36), Vector3(2.60, fy + 1.02, PZ0 + 0.30), "wood")
	for i in 4:
		Bld.box(self, Vector3(1.60, 0.04, 0.34), Vector3(2.60, fy + 0.42 + float(i) * 0.42, PZ0 + 0.30), "wood_dark")
		for j in 5:
			var bw := 0.22
			Bld.box(self, Vector3(bw, 0.30, 0.26),
				Vector3(1.95 + float(j) * 0.30, fy + 0.60 + float(i) * 0.42, PZ0 + 0.30),
				"fabric" if (i + j) % 3 == 0 else ("white" if (i + j) % 3 == 1 else "wood_dark"))
	# 落地灯 + 绿植
	Bld.box(self, Vector3(0.06, 1.55, 0.06), Vector3(-1.5, fy + 0.78, -5.9), "steel")
	Bld.cyl(self, 0.20, 0.26, Vector3(-1.5, fy + 1.62, -5.9), "lamp", Vector3.ZERO, 12)
	Geo.omni(self, Vector3(-1.5, fy + 1.55, -5.9), Color(1.0, 0.90, 0.74), 2.0, 9.0)
	Bld.plant(self, Vector3(3.9, fy, -5.7), 1.15)

	# ---- 厨房：L 型橱柜 + 灶 + 水槽 + 冰箱 + 吊柜 + 餐桌
	var kx := -4.0
	Bld.solid(self, _body, Vector3(0.62, 0.86, 5.0), Vector3(kx, fy + 0.43, 3.8), "white")
	Bld.box(self, Vector3(0.72, 0.06, 5.1), Vector3(kx, fy + 0.89, 3.8), "tile_warm")
	Bld.solid(self, _body, Vector3(3.4, 0.86, 0.62), Vector3(-2.3, fy + 0.43, 5.95), "white")
	Bld.box(self, Vector3(3.5, 0.06, 0.72), Vector3(-2.3, fy + 0.89, 5.95), "tile_warm")
	# 水槽
	Bld.box(self, Vector3(0.44, 0.10, 0.60), Vector3(kx, fy + 0.86, 2.4), "steel")
	Bld.cyl(self, 0.03, 0.30, Vector3(kx + 0.16, fy + 1.02, 2.4), "steel", Vector3.ZERO, 8)
	# 灶台 4 个灶眼
	Bld.box(self, Vector3(0.50, 0.03, 0.56), Vector3(kx, fy + 0.92, 4.6), "dark")
	for i in 2:
		for j in 2:
			Bld.cyl(self, 0.09, 0.02, Vector3(kx - 0.12 + float(i) * 0.24, fy + 0.95, 4.44 + float(j) * 0.32), "steel", Vector3.ZERO, 10)
	# 吊柜
	Bld.box(self, Vector3(0.40, 0.72, 4.6), Vector3(kx - 0.10, fy + 1.95, 3.8), "white")
	# 油烟机
	Bld.box(self, Vector3(0.52, 0.22, 0.62), Vector3(kx, fy + 1.72, 4.6), "steel")
	# 冰箱（厨房北墙角）
	Bld.solid(self, _body, Vector3(0.72, 1.86, 0.70), Vector3(2.70, fy + 0.93, 5.80), "white")
	Bld.box(self, Vector3(0.02, 1.78, 0.02), Vector3(2.35, fy + 0.93, 5.80), "steel")
	# 餐桌 + 两把椅子
	Bld.solid(self, _body, Vector3(1.30, 0.74, 1.30), Vector3(-1.60, fy + 0.37, 3.10), "wood")
	Bld.chair(self, Vector3(-1.60, fy, 2.10), "wood_dark", 0.0)
	Bld.chair(self, Vector3(-1.60, fy, 4.10), "wood_dark", 180.0)
	Bld.box(self, Vector3(0.10, 0.18, 0.10), Vector3(-1.60, fy + 0.83, 3.10), "lamp")
	# 厨房灯
	Geo.light_strip(self, Vector3(1.8, 0.05, 0.16), Vector3(-2.0, y + FH - 0.14, 3.4))
	Geo.omni(self, Vector3(-2.0, y + FH - 0.5, 3.4), Color(1.0, 0.95, 0.88), 2.6, 15.0)

	# ---- 卧室：双人床 + 床头柜 + 衣柜 + 书桌 + 电脑
	var bx := 5.9
	Bld.solid(self, _body, Vector3(1.90, 0.44, 2.20), Vector3(bx, fy + 0.22, 4.60), "white")
	Bld.box(self, Vector3(1.94, 0.18, 2.24), Vector3(bx, fy + 0.52, 4.60), "fabric_warm")
	Bld.box(self, Vector3(1.60, 0.12, 0.60), Vector3(bx, fy + 0.60, 5.35), "white")
	Bld.box(self, Vector3(1.94, 0.90, 0.12), Vector3(bx, fy + 0.75, 5.72), "wood_dark")
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(0.46, 0.52, 0.44), Vector3(bx + sgn * 1.18, fy + 0.26, 5.45), "wood")
		Bld.cyl(self, 0.10, 0.20, Vector3(bx + sgn * 1.18, fy + 0.62, 5.45), "lamp", Vector3.ZERO, 10)
	# 衣柜（东墙）
	Bld.solid(self, _body, Vector3(0.62, 2.30, 2.10), Vector3(PX1 - 0.36, fy + 1.15, 2.45), "wood")
	for i in 2:
		Bld.box(self, Vector3(0.03, 2.10, 0.02), Vector3(PX1 - 0.68, fy + 1.15, 2.45 - 0.5 + float(i) * 1.0), "steel")
	# 书桌（靠北墙，面朝 +z 墙；电脑摆在桌上）
	Bld.solid(self, _body, Vector3(1.60, 0.75, 0.62), Vector3(4.10, fy + 0.375, PZ1 - 0.55), "wood")
	Bld.chair(self, Vector3(4.10, fy, PZ1 - 1.35), "dark", 0.0)
	Bld.computer(self, Vector3(4.10, fy + 0.75, PZ1 - 0.62), 180.0)
	pc_local = Vector3(4.10, fy + 0.40, PZ1 - 1.55)
	# 书架 / 台灯 / 绿植
	Bld.box(self, Vector3(0.12, 0.34, 0.12), Vector3(3.45, fy + 0.92, PZ1 - 0.60), "lamp")
	Geo.omni(self, Vector3(4.10, fy + 1.60, PZ1 - 0.90), Color(1.0, 0.92, 0.80), 2.4, 13.0)
	Geo.light_strip(self, Vector3(1.6, 0.05, 0.16), Vector3(5.0, y + FH - 0.14, 3.6))
	# 卧室窗帘
	Bld.box(self, Vector3(2.2, 1.5, 0.05), Vector3(bx, fy + 1.7, PZ1 - 0.16), "fabric_warm")

	# ---- 卫生间：马桶 + 洗手台 + 淋浴 + 洗衣机
	var wx0 := 4.5
	# 卫生间地砖要压在家里的木地板之上：抬高 1.4 cm，避免与木地板同面共面闪面
	Bld.solid(self, _body, Vector3(PX1 - wx0, 0.04, -2.5 - PZ0),
		Vector3((wx0 + PX1) * 0.5, fy + 0.014, (PZ0 - 2.5) * 0.5), "tile")
	# 马桶
	Bld.solid(self, _body, Vector3(0.40, 0.42, 0.60), Vector3(5.10, fy + 0.21, -5.70), "white")
	Bld.solid(self, _body, Vector3(0.42, 0.72, 0.22), Vector3(5.10, fy + 0.36, -6.05), "white")
	# 洗手台 + 镜子
	Bld.solid(self, _body, Vector3(0.90, 0.16, 0.52), Vector3(6.90, fy + 0.82, -5.40), "white")
	Bld.box(self, Vector3(0.90, 0.70, 0.05), Vector3(6.90, fy + 1.85, -6.16), "glass_clear")
	Bld.cyl(self, 0.03, 0.22, Vector3(6.90, fy + 0.98, -5.62), "steel", Vector3.ZERO, 8)
	# 淋浴间（玻璃隔断）
	Bld.box(self, Vector3(1.20, 2.00, 0.05), Vector3(5.30, fy + 1.00, -3.30), "glass_clear")
	Bld.box(self, Vector3(0.05, 2.00, 1.10), Vector3(4.72, fy + 1.00, -3.85), "glass_clear")
	Bld.cyl(self, 0.10, 0.05, Vector3(5.90, fy + 2.10, -3.90), "steel", Vector3.ZERO, 10)
	# 洗衣机
	Bld.solid(self, _body, Vector3(0.62, 0.86, 0.62), Vector3(7.60, fy + 0.43, -3.20), "white")
	Bld.cyl(self, 0.19, 0.04, Vector3(7.60, fy + 0.55, -2.88), "dark", Vector3(90, 0, 0), 12)
	Geo.light_strip(self, Vector3(0.9, 0.05, 0.12), Vector3(6.2, y + FH - 0.14, -4.4))
	Geo.omni(self, Vector3(6.2, y + FH - 0.55, -4.4), Color(0.98, 0.98, 1.0), 2.2, 9.0)

	# ---- 客厅灯
	Geo.light_strip(self, Vector3(2.0, 0.06, 0.20), Vector3(1.2, y + FH - 0.14, rz))
	Geo.omni(self, Vector3(1.2, y + FH - 0.5, rz), Color(1.0, 0.94, 0.86), 2.4, 16.0)
	# 玄关灯
	Geo.light_strip(self, Vector3(0.9, 0.05, 0.14), Vector3(-3.0, y + FH - 0.14, -4.6))
	Geo.omni(self, Vector3(-3.0, y + FH - 0.55, -4.6), Color(1.0, 0.94, 0.86), 1.8, 10.0)
	# 客厅第二盏（挑高处那半边原来偏暗）
	Geo.omni(self, Vector3(-1.0, y + FH - 0.55, -0.6), Color(1.0, 0.94, 0.86), 1.5, 11.0)

	# 出生点（客厅中央，面朝电视墙）
	spawn_local = Vector3(1.60, fy + 0.10, -2.60)


# ---------------------------------------------------------------- 屋顶
func _roof() -> void:
	# 屋面放在 6F 头顶（原来贴在 6F 楼面高度，板底伸到 5F 天花板下面，把 5F 吊顶全挡住了）
	var y: float = _y(FLOORS) + FH + 0.28
	Bld.plate_hole(self, _body, -W * 0.5, W * 0.5, -D * 0.5, D * 0.5, CX0, CX1, CZ0 + 1.2, CZ0 + 3.6, y, 0.28, "conc")
	# 女儿墙
	for sgn in [-1.0, 1.0]:
		Bld.solid(self, _body, Vector3(W, 0.95, 0.22), Vector3(0, y + 0.48, sgn * D * 0.5), "conc")
		Bld.solid(self, _body, Vector3(0.22, 0.95, D), Vector3(sgn * W * 0.5, y + 0.48, 0), "conc")
	# 楼梯出屋面小房
	Bld.box(self, Vector3(CX1 - CX0 + 0.4, 2.4, 2.6), Vector3((CX0 + CX1) * 0.5, y + 1.2, CZ0 + 1.6), "wall")
	Bld.box(self, Vector3(CX1 - CX0 + 0.6, 0.14, 2.8), Vector3((CX0 + CX1) * 0.5, y + 2.44, CZ0 + 1.6), "conc_dark")
	# 水箱 + 太阳能板 + 排气管
	Bld.cyl(self, 0.65, 1.10, Vector3(4.6, y + 0.55, 3.6), "steel", Vector3.ZERO, 14)
	for i in 3:
		Bld.box(self, Vector3(1.5, 0.06, 0.9), Vector3(1.4 + float(i) * 1.7, y + 0.30, -3.2), "dark")
		Bld.box(self, Vector3(1.5, 0.06, 0.9), Vector3(1.4 + float(i) * 1.7, y + 0.30, -3.2), "screen_dim")


# ---------------------------------------------------------------- 小工具
func box(size: Vector3, pos: Vector3, key: String) -> MeshInstance3D:
	return Bld.box(self, size, pos, key)
