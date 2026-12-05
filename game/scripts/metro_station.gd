extends Node3D
class_name MetroStation
## 地铁车站：街面出入口 → 站厅（闸机 / 售票机 / 导向）→ 楼梯 + 双扶梯 → 岛式站台（屏蔽门）。
## 站体沿 x 轴布置，站台中心在本地原点。

const PLATFORM_Y := -9.6
const CONCOURSE_Y := -4.2
const TRACK_Y := -10.75
const TRACK_Z := 7.7
const HALF_Z := 6.0            # 站台半宽
const BOX_HALF_X := 32.0
const BOX_HALF_Z := 11.4       # 站体半宽（含两侧隧道）
const CEIL_Y := -5.85
const CONC_HALF_X := 12.0
const CONC_Z0 := -6.0
const CONC_Z1 := 10.4
const CONC_CEIL := -1.05
const ENTRY_TOP_Z := 22.0
const SHAFT_HALF := 4.4

# 核心筒（楼梯 + 双扶梯）范围
const CORE_X0 := -10.4
const CORE_X1 := 2.4
const STAIR_Z0 := -4.5
const STAIR_Z1 := -0.5
const ESC_UP_Z0 := -0.1
const ESC_UP_Z1 := 1.3
const ESC_DN_Z0 := 1.5
const ESC_DN_Z1 := 2.9

# 与列车对应的屏蔽门位置
const SCREEN_DOOR_X := [-25.2, -19.3, -13.4, -5.9, 0.0, 5.9, 13.4, 19.3, 25.2]

var station_name := ""
var station_index := 0
var _header_signs := {}
var _face_dir := {}
var line_label := "1 号线"
var all_names: Array = []

var _screen_panels: Array = []
var _screen_blockers: Array = []
var _screen_blocker_sides: Array = []
var _screen_open_sides: Dictionary = {}
var _screen_open := false
var _gate_flaps: Array = []
var _gate_blockers: Array = []
var _gate_open := false
var _clock_labels: Array = []
var _pids_labels: Dictionary = {}
var _cpids: Array = []
var _time := 0.0
var _prop_body: StaticBody3D

var _m_tile: Material
var _m_tile_dark: Material
var _m_floor: Material
var _m_wall: Material
var _m_conc: Material
var _m_steel: Material
var _m_dark: Material
var _m_line: Material
var _m_sign: Material
var _m_tactile: Material
var _m_glass: Material
var _m_glass_clear: Material
var _m_step: Material
var _m_ceil: Material
var _m_pave: Material
var _m_pave_edge: Material
var _m_planter: Material
var _m_soil: Material
var _m_bark: Material
var _m_leaf: Material
var _m_leaf2: Material
var _m_wood: Material
var _m_m_sign: Material
var _m_nosing: Material
var _m_step_tactile: Material
var _m_wall_skirt: Material
var _m_strip: Material
var _m_riser: Material
var _m_esc_truss: Material
var _m_esc_panel: Material
var _m_esc_glass: Material
var _m_comb: Material
var _m_safety: Material
var _m_esc_riser: Material
var _m_ad: Material
var _m_ad2: Material
var _m_esc_step: Material


func setup(index: int, sx: float, line_z: float, name_text: String, names: Array) -> void:
	station_index = index
	station_name = name_text
	all_names = names
	position = Vector3(sx, 0.0, line_z)
	_make_materials()
	_prop_body = Geo.solid(self, "StationProps", 1)
	_build_shell()
	_build_tracks()
	_build_platform()
	_build_screen_doors()
	_build_core()
	_build_concourse()
	_build_entrance()
	_build_plaza()


func _make_materials() -> void:
	_m_tile = Geo.shader_mat("st_tile_floor", "res://shaders/tile_floor.gdshader", {
		"base_color": Color(0.74, 0.725, 0.695),
		"joint_color": Color(0.52, 0.515, 0.50),
		"tile_size": Vector2(1.2, 1.2),
		"emit_color": Color(0.90, 0.83, 0.72),
		"emit_strength": 0.62,
	})
	_m_tile_dark = Geo.mat("st_tile_dark", Color(0.48, 0.50, 0.52), 0.5)
	_m_floor = Geo.shader_mat("st_floor_granite", "res://shaders/tile_floor.gdshader", {
		"base_color": Color(0.50, 0.495, 0.475),
		"joint_color": Color(0.30, 0.295, 0.285),
		"tile_size": Vector2(1.6, 1.6),
		"variation": 0.08,
		"emit_color": Color(0.88, 0.82, 0.73),
		"emit_strength": 0.42,
	})
	_m_wall = Geo.shader_mat("st_wall_panel", "res://shaders/wall_panel.gdshader", {
		"base_color": Color(0.90, 0.89, 0.865),
		"joint_color": Color(0.58, 0.57, 0.55),
		"emit_color": Color(0.94, 0.89, 0.81),
		"emit_strength": 0.52,
	})
	_m_conc = Geo.mat("st_conc", Color(0.40, 0.41, 0.42), 0.92, 0.0, Color(0.24, 0.25, 0.26), 0.42)
	_m_steel = Geo.mat("st_steel", Color(0.66, 0.68, 0.71), 0.38, 0.25)
	_m_dark = Geo.mat("st_dark", Color(0.11, 0.12, 0.14), 0.6, 0.2)
	_m_line = Geo.mat("st_line", Color(0.05, 0.42, 0.56), 0.5, 0.1, Color(0.05, 0.28, 0.38), 0.3)
	_m_sign = Geo.mat("st_sign", Color(0.07, 0.15, 0.30), 0.5)
	_m_step = Geo.shader_mat("st_step_floor", "res://shaders/tile_floor.gdshader", {
		"base_color": Color(0.80, 0.78, 0.74),
		"joint_color": Color(0.58, 0.57, 0.55),
		"tile_size": Vector2(0.9, 0.9),
		"emit_color": Color(0.90, 0.87, 0.82),
		"emit_strength": 0.30,
	})
	_m_tactile = Geo.mat("st_tactile", Color(0.88, 0.72, 0.18), 0.72, 0.0, Color(0.62, 0.46, 0.08), 0.28)
	_m_glass = Geo.glass(Color(0.62, 0.78, 0.84), 0.13)
	_m_glass_clear = Geo.glass(Color(0.82, 0.90, 0.94), 0.14)
	_m_ceil = Geo.mat("st_ceil", Color(0.86, 0.85, 0.83), 0.8, 0.0, Color(0.90, 0.85, 0.77), 0.60)
	_m_pave = Geo.shader_mat("st_pave", "res://shaders/tile_floor.gdshader", {
		"base_color": Color(0.70, 0.685, 0.655),
		"joint_color": Color(0.50, 0.495, 0.48),
		"tile_size": Vector2(1.1, 1.1),
		"emit_color": Color(0.72, 0.70, 0.66),
		"emit_strength": 0.10,
	})
	_m_pave_edge = Geo.mat("st_pave_edge", Color(0.34, 0.345, 0.35), 0.8)
	_m_planter = Geo.mat("st_planter", Color(0.52, 0.50, 0.47), 0.85)
	_m_soil = Geo.mat("st_soil", Color(0.15, 0.13, 0.10), 0.96)
	_m_bark = Geo.mat("st_bark", Color(0.22, 0.17, 0.13), 0.9)
	_m_leaf = Geo.mat("st_leaf", Color(0.16, 0.34, 0.18), 0.9)
	_m_leaf2 = Geo.mat("st_leaf2", Color(0.21, 0.42, 0.20), 0.9)
	_m_wood = Geo.mat("st_wood", Color(0.36, 0.24, 0.14), 0.55)
	_m_m_sign = Geo.mat("st_m_sign", Color(0.80, 0.12, 0.10), 0.45, 0.05, Color(0.62, 0.06, 0.05), 0.55)
	_m_nosing = Geo.mat("st_nosing", Color(0.72, 0.73, 0.75), 0.32, 0.55)
	_m_step_tactile = Geo.mat("st_step_tac", Color(0.86, 0.68, 0.10), 0.75, 0.0, Color(0.50, 0.37, 0.04), 0.18)
	_m_wall_skirt = Geo.mat("st_skirt", Color(0.30, 0.32, 0.34), 0.6)
	_m_esc_truss = Geo.mat("st_esc_truss", Color(0.40, 0.42, 0.45), 0.45, 0.35, Color(0.16, 0.17, 0.19), 0.08)
	_m_esc_panel = Geo.mat("st_esc_panel", Color(0.72, 0.74, 0.77), 0.30, 0.45, Color(0.22, 0.23, 0.24), 0.06)
	# 扶梯栏板：半透蓝白 + 轻微自发光。单纯 alpha 玻璃在暗背景/背面会读成整块黑蓝板
	_m_esc_glass = Geo.mat("st_esc_glass", Color(0.80, 0.90, 0.96), 0.10, 0.0, Color(0.42, 0.56, 0.64), 0.12, 0.30)
	_m_esc_riser = Geo.mat("st_esc_riser", Color(0.30, 0.31, 0.33), 0.55, 0.15, Color(0.12, 0.12, 0.13), 0.05)
	_m_safety = Geo.mat("st_safety", Color(0.95, 0.78, 0.12), 0.60, 0.0, Color(0.72, 0.55, 0.06), 0.45)
	_m_comb = Geo.mat("st_comb", Color(0.88, 0.72, 0.16), 0.35, 0.15, Color(0.55, 0.42, 0.06), 0.15)
	_m_riser = Geo.mat("st_riser", Color(0.42, 0.43, 0.45), 0.55, 0.0, Color(0.18, 0.18, 0.19), 0.10)
	_m_ad = Geo.mat("st_ad_board", Color(0.82, 0.84, 0.86), 0.40, 0.0, Color(0.92, 0.93, 0.95), 0.85)
	_m_ad2 = Geo.mat("st_ad_board2", Color(0.90, 0.86, 0.78), 0.40, 0.0, Color(0.96, 0.90, 0.78), 0.80)
	_m_esc_step = Geo.mat("st_esc_step", Color(0.70, 0.71, 0.73), 0.42, 0.10, Color(0.26, 0.26, 0.27), 0.18)
	_m_strip = Geo.mat("st_strip", Color(1.0, 0.97, 0.90), 0.4, 0.0, Color(1.0, 0.96, 0.88), 1.4)


# ---------------------------------------------------------------- 主体结构

func _chunk(parent: Node3D, body: Node3D, size: Vector3, pos: Vector3, mat: Material,
		solid := true, chunk := 6.0, axis := "x") -> void:
	## 把长条构件切成小块：GL Compatibility 下每个网格只能吃到附近有限盏灯，
	## 过长的整块网格会出现「中间亮、两端全黑」的情况。
	var span: float = size.x if axis == "x" else size.z
	var n: int = maxi(1, int(ceil(span / chunk)))
	var w: float = span / float(n)
	for i in n:
		var off: float = -span * 0.5 + w * (float(i) + 0.5)
		var s2 := Vector3(w, size.y, size.z) if axis == "x" else Vector3(size.x, size.y, w)
		var p2 := Vector3(pos.x + off, pos.y, pos.z) if axis == "x" else Vector3(pos.x, pos.y, pos.z + off)
		if solid:
			Geo.slab(parent, body, s2, p2, mat)
		else:
			Geo.box(parent, s2, p2, mat)

func _prop_box(size: Vector3, pos: Vector3, rot_z := 0.0) -> CollisionShape3D:
	## 道具碰撞：统一挂在 _prop_body 上（把 CollisionShape 直接加到 Node3D 上是没有物理效果的）
	var cs := Geo.collide(_prop_body, size, pos)
	cs.rotation.z = rot_z
	return cs


func _build_shell() -> void:
	var body := Geo.solid(self, "StationBody", 1)
	var len_x := BOX_HALF_X * 2.0
	var width_z := BOX_HALF_Z * 2.0

	# 底板 + 站台填高体
	_chunk(self, body, Vector3(len_x, 0.5, width_z), Vector3(0.0, TRACK_Y - 0.25, 0.0), _m_conc)
	_chunk(self, body, Vector3(len_x, PLATFORM_Y - TRACK_Y, HALF_Z * 2.0),
		Vector3(0.0, (PLATFORM_Y + TRACK_Y) * 0.5, 0.0), _m_conc)
	# 轨旁疏散平台
	for side in [-1.0, 1.0]:
		_chunk(self, body, Vector3(len_x, PLATFORM_Y - TRACK_Y, 1.5),
			Vector3(0.0, (PLATFORM_Y + TRACK_Y) * 0.5, side * (TRACK_Z + 1.55)), _m_conc)
	_chunk(self, self, Vector3(len_x - 0.4, 0.06, HALF_Z * 2.0), Vector3(0.0, PLATFORM_Y + 0.01, 0.0), _m_tile, false, 6.0)

	# 侧墙 / 顶板
	# 侧墙顶必须插进顶板里：原来墙顶停在 CEIL_Y-0.2、顶板底在 CEIL_Y+0.0，
	# 中间留了 0.2 m 的通长缝，站在站台上能顺着这条缝看出去，整条城市天际线都露出来。
	for side in [-1.0, 1.0]:
		_chunk(self, body, Vector3(len_x, (CEIL_Y + 0.6) - TRACK_Y, 0.4),
			Vector3(0.0, ((CEIL_Y + 0.6) + TRACK_Y) * 0.5, side * BOX_HALF_Z), _m_wall)
	# 顶板：在核心筒（楼梯/扶梯）上方开洞，否则人从站厅下不去站台
	var hx0 := CORE_X0 - 0.5
	var hx1 := CORE_X1 + 0.5
	var hz0 := STAIR_Z0 - 0.5
	var hz1 := ESC_DN_Z1 + 0.4
	var ceil_y := CEIL_Y + 0.2
	_chunk(self, body, Vector3(hx0 + BOX_HALF_X, 0.4, width_z),
		Vector3((-BOX_HALF_X + hx0) * 0.5, ceil_y, 0.0), _m_ceil)
	_chunk(self, body, Vector3(BOX_HALF_X - hx1, 0.4, width_z),
		Vector3((hx1 + BOX_HALF_X) * 0.5, ceil_y, 0.0), _m_ceil)
	Geo.slab(self, body, Vector3(hx1 - hx0, 0.4, hz0 + BOX_HALF_Z),
		Vector3((hx0 + hx1) * 0.5, ceil_y, (-BOX_HALF_Z + hz0) * 0.5), _m_ceil)
	Geo.slab(self, body, Vector3(hx1 - hx0, 0.4, BOX_HALF_Z - hz1),
		Vector3((hx0 + hx1) * 0.5, ceil_y, (hz1 + BOX_HALF_Z) * 0.5), _m_ceil)
	# 竖井井壁：站台顶板洞口和站厅楼板洞口之间还有 1.1 m 高的空腔，
	# 侧边原来是敞开的——从站台抬头顺着楼梯井能一直看到城里的楼。
	# 用一圈井壁把这段空腔封起来（顶面压在楼板下方，不影响楼梯口走人）。
	var shaft_top: float = CONCOURSE_Y - 0.02
	var shaft_bot: float = CEIL_Y - 0.25
	var shaft_h: float = shaft_top - shaft_bot
	var shaft_cy: float = (shaft_top + shaft_bot) * 0.5
	Geo.slab(self, body, Vector3(0.28, shaft_h, hz1 - hz0),
		Vector3(hx0 + 0.14, shaft_cy, (hz0 + hz1) * 0.5), _m_wall)
	Geo.slab(self, body, Vector3(0.28, shaft_h, hz1 - hz0),
		Vector3(hx1 - 0.14, shaft_cy, (hz0 + hz1) * 0.5), _m_wall)
	Geo.slab(self, body, Vector3(hx1 - hx0, shaft_h, 0.28),
		Vector3((hx0 + hx1) * 0.5, shaft_cy, hz0 + 0.14), _m_wall)
	Geo.slab(self, body, Vector3(hx1 - hx0, shaft_h, 0.28),
		Vector3((hx0 + hx1) * 0.5, shaft_cy, hz1 - 0.14), _m_wall)

	# 洞口四周结构边框
	for pair in [[Vector3(hx1 - hx0 + 0.5, 0.55, 0.30), Vector3((hx0 + hx1) * 0.5, CEIL_Y - 0.20, hz0)],
			[Vector3(hx1 - hx0 + 0.5, 0.55, 0.30), Vector3((hx0 + hx1) * 0.5, CEIL_Y - 0.20, hz1)],
			[Vector3(0.30, 0.55, hz1 - hz0), Vector3(hx0, CEIL_Y - 0.20, (hz0 + hz1) * 0.5)],
			[Vector3(0.30, 0.55, hz1 - hz0), Vector3(hx1, CEIL_Y - 0.20, (hz0 + hz1) * 0.5)]]:
		Geo.box(self, pair[0], pair[1], _m_steel)

	# 两端封头墙（给两条轨道留出隧道口）
	for end in [-1.0, 1.0]:
		var ex: float = end * (BOX_HALF_X - 0.25)
		for side in [-1.0, 1.0]:
			Geo.slab(self, body, Vector3(0.5, (CEIL_Y + 0.6) - TRACK_Y, BOX_HALF_Z - TRACK_Z - 1.8),
				Vector3(ex, ((CEIL_Y + 0.6) + TRACK_Y) * 0.5, side * (TRACK_Z + 1.8 + (BOX_HALF_Z - TRACK_Z - 1.8) * 0.5)), _m_conc)
		Geo.slab(self, body, Vector3(0.5, (CEIL_Y + 0.6) - PLATFORM_Y, TRACK_Z * 2.0 - 3.6),
			Vector3(ex, ((CEIL_Y + 0.6) + PLATFORM_Y) * 0.5, 0.0), _m_conc)
		Geo.slab(self, body, Vector3(0.5, 1.2, TRACK_Z * 2.0), Vector3(ex, CEIL_Y - 0.75, 0.0), _m_conc)

	# 墙面瓷砖 + 色带
	for side in [-1.0, 1.0]:
		_chunk(self, self, Vector3(len_x - 1.2, 1.5, 0.05), Vector3(0.0, PLATFORM_Y + 0.85, side * (BOX_HALF_Z - 0.22)), _m_tile, false, 6.0)
		_chunk(self, self, Vector3(len_x - 1.2, 0.12, 0.06), Vector3(0.0, PLATFORM_Y + 1.62, side * (BOX_HALF_Z - 0.21)), _m_line, false, 6.0)

	# 顶部灯带与照明
	var rib_mat2 := Geo.mat("st_rib", Color(0.88, 0.875, 0.865), 0.62, 0.0, Color(0.55, 0.54, 0.52), 0.25)
	var slot_mat2 := Geo.mat("st_slot", Color(0.10, 0.11, 0.12), 0.5)
	var glow_mat2 := Geo.mat("st_glow", Color(1.0, 0.985, 0.95), 0.35, 0.0, Color(1.0, 0.97, 0.90), 1.15)
	for i in 10:
		var rz2: float = -10.4 + float(i) * 2.2
		Geo.box(self, Vector3(len_x - 0.6, 0.10, 0.10), Vector3(0.0, CEIL_Y - 0.05, rz2), rib_mat2)
	for lz3 in [-4.6, 4.6]:
		Geo.box(self, Vector3(len_x - 2.0, 0.16, 0.90), Vector3(0.0, CEIL_Y - 0.08, lz3), slot_mat2)
		Geo.box(self, Vector3(len_x - 2.4, 0.04, 0.64), Vector3(0.0, CEIL_Y - 0.17, lz3), glow_mat2)
	for i in 11:
		var lx2: float = -29.0 + float(i) * 5.8
		Geo.omni(self, Vector3(lx2, CEIL_Y - 1.25, 0.0), Color(1.0, 0.95, 0.86), 3.6, 20.0)
	for side in [-1.0, 1.0]:
		for i in 5:
			Geo.omni(self, Vector3(-24.0 + float(i) * 12.0, CEIL_Y - 1.3, side * 4.6), Color(1.0, 0.96, 0.90), 1.8, 12.0)


func _build_tracks() -> void:
	for side in [-1.0, 1.0]:
		var tz: float = side * TRACK_Z
		Geo.box(self, Vector3(BOX_HALF_X * 2.0 - 0.8, 0.12, 3.4), Vector3(0.0, TRACK_Y + 0.06, tz), _m_conc)
		for i in 20:
			var sx: float = -28.0 + float(i) * 3.0
			Geo.box(self, Vector3(0.28, 0.10, 2.7), Vector3(sx, TRACK_Y + 0.13, tz),
				Geo.mat("st_sleeper", Color(0.28, 0.27, 0.25), 0.95))
		# 第三轨 + 电缆槽
		Geo.box(self, Vector3(BOX_HALF_X * 2.0 - 0.8, 0.14, 0.16),
			Vector3(0.0, TRACK_Y + 0.34, tz + side * 1.5), Geo.mat("st_third", Color(0.52, 0.40, 0.16), 0.4, 0.6))
		Geo.box(self, Vector3(BOX_HALF_X * 2.0 - 0.8, 0.2, 0.3),
			Vector3(0.0, TRACK_Y + 0.6, tz + side * 1.95), _m_dark)
		# 隧道侧壁照明灯（每 6m 一盏）
		for i in 9:
			var tx2: float = -28.0 + float(i) * 7.0
			for sgn in [-1.0, 1.0]:
				Geo.box(self, Vector3(0.9, 0.10, 0.10),
					Vector3(tx2, PLATFORM_Y + 1.1, tz + sgn * 2.2), _m_strip)
			Geo.omni(self, Vector3(tx2, PLATFORM_Y + 1.0, tz + side * 2.4), Color(1.0, 0.94, 0.84), 1.6, 9.0)
		# 轨道墙广告灯箱
		for i in 5:
			var ax: float = -24.0 + float(i) * 12.0
			Geo.box(self, Vector3(5.0, 2.0, 0.12), Vector3(ax, PLATFORM_Y + 2.6, side * (BOX_HALF_Z - 0.28)), _m_dark)
			Geo.box(self, Vector3(4.6, 1.66, 0.05), Vector3(ax, PLATFORM_Y + 2.6, side * (BOX_HALF_Z - 0.22)),
				_m_ad)
	# 站台下沿挡板
	for side in [-1.0, 1.0]:
		Geo.box(self, Vector3(BOX_HALF_X * 2.0, PLATFORM_Y - TRACK_Y + 0.4, 0.14),
			Vector3(0.0, (PLATFORM_Y + TRACK_Y) * 0.5, side * (HALF_Z + 0.05)), _m_tile_dark)


func _build_platform() -> void:
	var body := Geo.solid(self, "PlatformBody", 1)
	for side in [-1.0, 1.0]:
		Geo.box(self, Vector3(BOX_HALF_X * 2.0 - 1.0, 0.05, 0.42),
			Vector3(0.0, PLATFORM_Y + 0.055, side * (HALF_Z - 0.32)), _m_safety)
		Geo.box(self, Vector3(BOX_HALF_X * 2.0 - 1.0, 0.04, 0.10),
			Vector3(0.0, PLATFORM_Y + 0.05, side * (HALF_Z - 0.72)), _m_tactile)

	# 柱列（避开核心筒）
	for cx in [-28.0, -22.0, -16.0, 6.0, 12.0, 18.0, 24.0, 29.0]:
		var ch: float = CEIL_Y - PLATFORM_Y
		Geo.slab(self, body, Vector3(0.62, ch, 0.62),
			Vector3(cx, (CEIL_Y + PLATFORM_Y) * 0.5, 0.0), _m_wall)
		Geo.slab(self, body, Vector3(0.74, 0.55, 0.74), Vector3(cx, PLATFORM_Y + 0.28, 0.0), _m_tile_dark)
		Geo.box(self, Vector3(0.78, 0.06, 0.78), Vector3(cx, PLATFORM_Y + 0.58, 0.0), _m_steel)
		Geo.box(self, Vector3(0.70, 0.10, 0.70), Vector3(cx, CEIL_Y - 0.42, 0.0), _m_steel)
		# 四面线路色标
		for sz in [-1.0, 1.0]:
			Geo.box(self, Vector3(0.66, 0.16, 0.03), Vector3(cx, PLATFORM_Y + 2.05, sz * 0.32), _m_line)
			Geo.box(self, Vector3(0.03, 0.16, 0.66), Vector3(cx + sz * 0.32, PLATFORM_Y + 2.05, 0.0), _m_line)

	# 站名牌（两面可读）
	for lx in [-25.0, 25.0]:
		# 吊挂站名牌：挪到 z=±3.2，避开 z=0 的柱列（原来柱身正好穿板，挡住半个站名）
		var bz3: float = -3.2 if lx < 0.0 else 3.2
		Geo.box(self, Vector3(4.60, 0.94, 0.14), Vector3(lx, CEIL_Y - 1.22, bz3), _m_sign)
		Geo.box(self, Vector3(4.60, 0.07, 0.15), Vector3(lx, CEIL_Y - 1.72, bz3), _m_line)
		Geo.box(self, Vector3(4.66, 0.05, 0.16), Vector3(lx, CEIL_Y - 0.74, bz3), _m_steel)
		for hx in [-1.7, 1.7]:
			Geo.cylinder(self, 0.032, 0.62, Vector3(lx + hx, CEIL_Y - 0.42, bz3), _m_steel, Vector3.ZERO, 6)
		for sgn in [1.0, -1.0]:
			Geo.label(self, station_name, 0.0066, Color(1, 1, 1),
				Vector3(lx, CEIL_Y - 1.14, bz3 + sgn * 0.09), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0), 3)
			Geo.label(self, "METRO  ·  %s" % line_label, 0.0025, Color(0.70, 0.86, 0.94),
				Vector3(lx, CEIL_Y - 1.50, bz3 + sgn * 0.09), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))

	# 线路图
	_build_line_map(Vector3(-20.0, PLATFORM_Y + 2.05, -BOX_HALF_Z + 0.32), 0.0)
	_build_line_map(Vector3(-20.0, PLATFORM_Y + 2.05, BOX_HALF_Z - 0.32), 180.0)

	# 长椅 / 垃圾桶
	for bx in [-26.0, 20.0, 27.0]:
		for side in [-1.0, 1.0]:
			Geo.box(self, Vector3(3.4, 0.10, 0.54), Vector3(bx, PLATFORM_Y + 0.45, side * 3.55),
				Geo.mat("st_bench", Color(0.34, 0.31, 0.28), 0.82))
			Geo.box(self, Vector3(3.4, 0.06, 0.09), Vector3(bx, PLATFORM_Y + 0.82, side * 3.79), _m_steel)
			for lx in [-1.4, 1.4]:
				Geo.cylinder(self, 0.05, 0.45, Vector3(bx + lx, PLATFORM_Y + 0.22, side * 3.55), _m_steel, Vector3.ZERO, 8)
			# 座椅两端扶手
			Geo.box(self, Vector3(0.06, 0.22, 0.52), Vector3(bx - 1.68, PLATFORM_Y + 0.56, side * 3.55), _m_steel)
			Geo.box(self, Vector3(0.06, 0.22, 0.52), Vector3(bx + 1.68, PLATFORM_Y + 0.56, side * 3.55), _m_steel)
			_prop_box(Vector3(3.46, 0.92, 0.60), Vector3(bx, PLATFORM_Y + 0.46, side * 3.55))
	for bx in [-13.0, 13.0]:
		Geo.cylinder(self, 0.26, 0.88, Vector3(bx, PLATFORM_Y + 0.44, -3.4),
			Geo.mat("st_bin", Color(0.22, 0.24, 0.26), 0.7), Vector3.ZERO, 10)
		Geo.cylinder(self, 0.27, 0.06, Vector3(bx, PLATFORM_Y + 0.90, -3.4), _m_steel, Vector3.ZERO, 10)
		_prop_box(Vector3(0.56, 0.94, 0.56), Vector3(bx, PLATFORM_Y + 0.47, -3.4))

	# 站台家具：求助柱 / 灭火器箱 / 信息屏 / 广告灯箱
	for pp in [Vector3(16.0, PLATFORM_Y, -2.9), Vector3(-20.0, PLATFORM_Y, 2.9)]:
		Geo.cylinder(self, 0.13, 2.05, pp + Vector3(0.0, 1.03, 0.0), _m_steel, Vector3.ZERO, 12)
		Geo.box(self, Vector3(0.34, 0.30, 0.30), pp + Vector3(0.0, 1.86, 0.0), _m_line)
		for sgn in [1.0, -1.0]:
			Geo.label(self, "求助", 0.0020, Color(1, 1, 1), pp + Vector3(0.0, 1.86, sgn * 0.16),
				Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))
		Geo.box(self, Vector3(0.20, 0.26, 0.08), pp + Vector3(0.0, 1.20, 0.14), _m_dark)
		Geo.box(self, Vector3(0.26, 0.06, 0.26), pp + Vector3(0.0, 0.03, 0.0), _m_dark)
		_prop_box(Vector3(0.52, 2.20, 0.52), pp + Vector3(0.0, 1.10, 0.0))
	# 消防器材箱贴核心筒北墙内表面壁挂（原来放在 (-9,-3.2) 正好插进楼梯踏面里）
	var cab_wall_z: float = (ESC_DN_Z1 + 0.24) + 0.12 + 0.12 + 0.17
	for cx3 in [-9.0, -1.5]:
		var cp := Vector3(cx3, PLATFORM_Y, cab_wall_z)
		Geo.box(self, Vector3(0.60, 1.05, 0.34), cp + Vector3(0.0, 0.55, 0.0), _m_sign)
		Geo.box(self, Vector3(0.52, 0.05, 0.30), cp + Vector3(0.0, 0.62, -0.02), _m_line)
		Geo.label(self, "消防器材", 0.0018, Color(1, 1, 1), cp + Vector3(0.0, 0.78, 0.18))
		_prop_box(Vector3(0.62, 1.10, 0.38), cp + Vector3(0.0, 0.55, 0.0))
	# 柱面信息屏
	for cx2 in [-16.0, 12.0]:
		Geo.box(self, Vector3(0.06, 0.86, 1.20), Vector3(cx2 + 0.36, PLATFORM_Y + 1.85, 0.0), _m_dark)
		for sgn in [1.0, -1.0]:
			Geo.label(self, "下一班  2'", 0.0020, Color(0.95, 0.85, 0.55),
				Vector3(cx2 + 0.40, PLATFORM_Y + 1.98, sgn * 0.0), Vector3(0.0, 90.0, 0.0))
	# 吊挂时钟
	for lx in [-16.0, 14.0]:
		Geo.box(self, Vector3(0.06, 0.7, 0.06), Vector3(lx, CEIL_Y - 0.35, 0.0), _m_steel)
		Geo.box(self, Vector3(0.10, 0.10, 0.10), Vector3(lx, CEIL_Y - 0.72, 0.0), _m_steel)
		for sgn in [1.0, -1.0]:
			var face := Geo.cylinder(self, 0.28, 0.06, Vector3(lx, CEIL_Y - 1.0, sgn * 0.05),
				Geo.mat("st_clock", Color(0.93, 0.93, 0.92), 0.4), Vector3(90, 0, 0), 18)
			face.name = "Clock"
			_clock_labels.append(Geo.label(self, "06:30", 0.0019, Color(0.10, 0.10, 0.12),
				Vector3(lx, CEIL_Y - 1.0, sgn * 0.09), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0)))

	# 出口指示（带吊杆）
	for lx in [-16.0, 12.0]:
		Geo.box(self, Vector3(2.70, 0.62, 0.10), Vector3(lx, CEIL_Y - 1.30, -1.0),
			Geo.mat("st_exit_sign", Color(0.09, 0.42, 0.23), 0.5, 0.0, Color(0.09, 0.50, 0.25), 0.85))
		Geo.box(self, Vector3(2.74, 0.05, 0.12), Vector3(lx, CEIL_Y - 1.62, -1.0), _m_steel)
		for hx in [-0.9, 0.9]:
			Geo.cylinder(self, 0.03, 1.0, Vector3(lx + hx, CEIL_Y - 0.55, -1.0), _m_steel, Vector3.ZERO, 6)
		for sgn in [1.0, -1.0]:
			Geo.label(self, "出口 EXIT  →", 0.0042, Color(1, 1, 1),
				Vector3(lx, CEIL_Y - 1.30, -1.0 + sgn * 0.06), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0), 3)

	# 站台中部吊挂导向（1 号线 + 邻站方向）
	for ix in [-8.0, 9.5]:
		var sy: float = CEIL_Y - 0.95
		Geo.box(self, Vector3(3.6, 0.78, 0.12), Vector3(ix, sy, 0.0), _m_sign)
		Geo.box(self, Vector3(3.6, 0.07, 0.13), Vector3(ix, sy - 0.36, 0.0), _m_line)
		for hx in [-1.5, 1.5]:
			Geo.cylinder(self, 0.035, 0.62, Vector3(ix + hx, sy + 0.70, 0.0), _m_steel, Vector3.ZERO, 6)
		for sgn in [1.0, -1.0]:
			Geo.label(self, "%s  %s" % [line_label, next_station_name()], 0.0026, Color(1, 1, 1),
				Vector3(ix, sy + 0.14, sgn * 0.08), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))
			Geo.label(self, "开往  %s" % line_terminus(), 0.0019, Color(0.72, 0.88, 0.95),
				Vector3(ix, sy - 0.14, sgn * 0.08), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))

	# 站台端头站名墙（左右各一块灯箱，躲开 z=0 的柱列，避免站名被柱子挡掉一半）
	for ex in [-BOX_HALF_X + 0.62, BOX_HALF_X - 0.62]:
		var yaw2: float = 90.0 if ex < 0.0 else -90.0
		var sgnx: float = -1.0 if ex < 0.0 else 1.0
		for zc in [-2.90, 2.90]:
			Geo.box(self, Vector3(0.10, 1.42, 5.00), Vector3(ex, PLATFORM_Y + 2.62, zc),
				Geo.mat("st_endwall", Color(0.09, 0.24, 0.36), 0.55, 0.0, Color(0.10, 0.28, 0.42), 0.30))
			Geo.box(self, Vector3(0.05, 0.09, 5.00), Vector3(ex - sgnx * 0.06, PLATFORM_Y + 1.95, zc), _m_line)
			Geo.box(self, Vector3(0.05, 0.06, 5.04), Vector3(ex - sgnx * 0.06, PLATFORM_Y + 3.31, zc), _m_steel)
			Geo.label(self, station_name, 0.0106, Color(1, 1, 1),
				Vector3(ex - sgnx * 0.07, PLATFORM_Y + 2.86, zc), Vector3(0.0, yaw2, 0.0), 4)
			Geo.label(self, "METRO  ·  %s" % line_label, 0.0029, Color(0.62, 0.86, 0.96),
				Vector3(ex - sgnx * 0.07, PLATFORM_Y + 2.19, zc), Vector3(0.0, yaw2, 0.0))
			Geo.omni(self, Vector3(ex - sgnx * 0.9, PLATFORM_Y + 3.1, zc), Color(1.0, 0.97, 0.90), 1.6, 7.0)


func next_station_name() -> String:
	var i: int = clampi(station_index + 1, 0, all_names.size() - 1)
	return str(all_names[i])


func line_terminus() -> String:
	return str(all_names[all_names.size() - 1])


func _build_line_map(pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw
	add_child(holder)
	Geo.box(holder, Vector3(17.0, 1.7, 0.07), Vector3.ZERO, Geo.mat("st_map", Color(0.96, 0.97, 0.97), 0.6))
	Geo.box(holder, Vector3(16.6, 0.07, 0.09), Vector3(0.0, -0.52, 0.04), _m_line)
	var n: int = all_names.size()
	var span := 13.6
	var step := span / float(maxi(n - 1, 1))
	for i in n:
		var x: float = -span * 0.5 + float(i) * step
		var here: bool = i == station_index
		Geo.cylinder(holder, 0.14 if here else 0.09, 0.07,
			Vector3(x, -0.52, 0.08), _m_line if not here else Geo.mat("st_dot", Color(0.88, 0.28, 0.12), 0.5),
			Vector3(90, 0, 0), 14)
		Geo.label(holder, all_names[i], 0.0019, Color(0.10, 0.13, 0.18),
			Vector3(x, 0.12, 0.08), Vector3.ZERO)


# ---------------------------------------------------------------- 屏蔽门
func _build_screen_doors() -> void:
	for side in [-1.0, 1.0]:
		var z: float = side * (HALF_Z - 0.02)
		var bounds: Array = [-BOX_HALF_X + 0.4]
		for dx in SCREEN_DOOR_X:
			bounds.append(dx - MetroTrain.DOOR_W * 0.5)
			bounds.append(dx + MetroTrain.DOOR_W * 0.5)
		bounds.append(BOX_HALF_X - 0.4)
		for i in range(0, bounds.size(), 2):
			var a: float = bounds[i]
			var b: float = bounds[i + 1]
			var w: float = b - a
			if w <= 0.05:
				continue
			var cx: float = (a + b) * 0.5
			# 踢脚 + 玻璃 + 中间横档 + 门楣箱体
			Geo.box(self, Vector3(w, 0.12, 0.14), Vector3(cx, PLATFORM_Y + 0.06, z), _m_steel)
			Geo.box(self, Vector3(w, 0.50, 0.11), Vector3(cx, PLATFORM_Y + 0.37, z), _m_steel)
			Geo.box(self, Vector3(w, 1.90, 0.04), Vector3(cx, PLATFORM_Y + 1.57, z), _m_glass_clear)
			Geo.box(self, Vector3(w, 0.07, 0.06), Vector3(cx, PLATFORM_Y + 1.52, z), _m_steel)
			Geo.box(self, Vector3(w, 0.07, 0.06), Vector3(cx, PLATFORM_Y + 2.38, z), _m_steel)
			Geo.box(self, Vector3(w, 0.36, 0.34), Vector3(cx, PLATFORM_Y + 2.72, z - side * 0.10), _m_wall)
			Geo.box(self, Vector3(w, 0.10, 0.36), Vector3(cx, PLATFORM_Y + 2.50, z - side * 0.10), _m_line)
			Geo.box(self, Vector3(w, 0.04, 0.38), Vector3(cx, PLATFORM_Y + 2.90, z - side * 0.10), _m_steel)
			# 两端立柱
			for ex in [a, b]:
				Geo.box(self, Vector3(0.10, 2.66, 0.20), Vector3(ex, PLATFORM_Y + 1.53, z), _m_steel)
			# 固定段碰撞（门洞以外整段挡死）
			_prop_box(Vector3(w, 2.66, 0.24), Vector3(cx, PLATFORM_Y + 1.33, z))
			# 固定段上的线路图导向牌（三站 + 站名）
			if w >= 3.60:
				_build_screen_sign(cx, z, side)

		for dx in SCREEN_DOOR_X:
			var pivot := Node3D.new()
			pivot.position = Vector3(dx, 0.0, z)
			add_child(pivot)
			var panels: Array = []
			for p in [[-MetroTrain.DOOR_W * 0.25, -1.0], [MetroTrain.DOOR_W * 0.25, 1.0]]:
				var node := Node3D.new()
				node.position.x = float(p[0])
				pivot.add_child(node)
				var pw: float = MetroTrain.DOOR_W * 0.5 - 0.02
				Geo.box(node, Vector3(pw, 1.90, 0.04), Vector3(0.0, PLATFORM_Y + 1.57, 0.0), _m_glass_clear)
				Geo.box(node, Vector3(pw, 0.50, 0.11), Vector3(0.0, PLATFORM_Y + 0.37, 0.0), _m_steel)
				Geo.box(node, Vector3(0.06, 1.92, 0.08), Vector3(float(p[1]) * pw * 0.5, PLATFORM_Y + 1.57, 0.0), _m_steel)
				Geo.box(node, Vector3(0.05, 2.42, 0.06), Vector3(-float(p[1]) * (pw * 0.5 - 0.03), PLATFORM_Y + 1.57, 0.0), _m_dark)
				Geo.box(node, Vector3(pw, 0.05, 0.05), Vector3(0.0, PLATFORM_Y + 1.52, 0.0), _m_steel)
				panels.append(node)
			_screen_panels.append({"left": panels[0], "right": panels[1], "side": side})
			_screen_blockers.append(_prop_box(Vector3(MetroTrain.DOOR_W - 0.02, 2.8, 0.16),
				Vector3(dx, PLATFORM_Y + 1.4, z)))
			_screen_blocker_sides.append(side)
			# 门楣过梁 + 门上方导向牌「往 XXX ① →」（港铁那样贴在门顶上）
			var lintel_w: float = MetroTrain.DOOR_W + 0.10
			Geo.box(self, Vector3(lintel_w, 0.52, 0.34),
				Vector3(dx, PLATFORM_Y + 2.66, z - side * 0.10), _m_wall)
			Geo.box(self, Vector3(lintel_w, 0.08, 0.356),
				Vector3(dx, PLATFORM_Y + 2.45, z - side * 0.10), _m_line)
			Geo.box(self, Vector3(lintel_w, 0.04, 0.38),
				Vector3(dx, PLATFORM_Y + 2.90, z - side * 0.10), _m_steel)
			_build_door_header_sign(dx, z, side)

		# 站台 PIDS（门楣上的乘客信息屏：线路徽标 + 终点站 + 实时到站 + 时钟）
		_build_pids(side, z)


func _build_screen_sign(cx: float, z: float, side: float) -> void:
	## 固定段上的线路图：三站一线，每站下面都写站名，本站高亮
	var face: float = -side
	var zz: float = z + face * 0.06
	var yaw: float = 0.0 if face > 0.0 else 180.0
	var plate_mat := Geo.mat("st_sign_plate", Color(0.99, 0.99, 0.985), 0.5, 0.0, Color(1.0, 1.0, 0.99), 0.55)
	var ink := Color(0.07, 0.12, 0.19)
	var line_col := Color(0.05, 0.42, 0.56)

	var mir: float = 1.0 if face > 0.0 else -1.0
	var plate_y: float = PLATFORM_Y + 1.92
	Geo.box(self, Vector3(3.40, 0.58, 0.03), Vector3(cx, plate_y, zz), plate_mat)
	Geo.box(self, Vector3(3.40, 0.05, 0.034), Vector3(cx, plate_y + 0.265, zz), _m_line)

	var map_y: float = plate_y + 0.045
	Geo.box(self, Vector3(2.55, 0.032, 0.02), Vector3(cx + 0.30 * mir, map_y, zz + face * 0.018), _m_line)
	for i in all_names.size():
		var mx: float = cx + (0.30 + (float(i) - float(all_names.size() - 1) * 0.5) * 0.98) * mir
		var here: bool = i == station_index
		Geo.cylinder(self, 0.058 if here else 0.038, 0.02,
			Vector3(mx, map_y, zz + face * 0.026),
			_m_line if here else Geo.mat("st_map_dot", Color(0.97, 0.97, 0.96), 0.4),
			Vector3(90.0, 0.0, 0.0), 14)
		Geo.label(self, String(all_names[i]), 0.0021 if here else 0.0019,
			line_col if here else ink,
			Vector3(mx, map_y - 0.145, zz + face * 0.024), Vector3(0.0, yaw, 0.0))

	# 线路号：竖排在牌子左端，避开三站站名
	Geo.label(self, "1", 0.0042, Color(1.0, 1.0, 1.0),
		Vector3(cx - 1.53 * mir, plate_y + 0.055, zz + face * 0.042), Vector3(0.0, yaw, 0.0))
	Geo.cylinder(self, 0.118, 0.018, Vector3(cx - 1.53 * mir, plate_y + 0.055, zz + face * 0.020),
		_m_line, Vector3(90.0, 0.0, 0.0), 18)
	Geo.label(self, "号线", 0.0016, ink,
		Vector3(cx - 1.53 * mir, plate_y - 0.135, zz + face * 0.024), Vector3(0.0, yaw, 0.0))


func _build_door_header_sign(dx: float, z: float, side: float) -> void:
	## 门楣上的导向牌：往 <终点站> + 站台号徽标 + 开行方向箭头
	## 布局分两种：往右开是「往 XXX ① →」，往左开是「← ① 往 XXX」（箭头永远压在行进那一侧）
	var plat: int = 1 if side < 0.0 else 2
	var dest: String = String(all_names[all_names.size() - 1]) if side > 0.0 else String(all_names[0])
	var face: float = -side
	var zz: float = z + face * 0.28
	var yaw: float = 0.0 if face > 0.0 else 180.0
	var line_col := Color(0.05, 0.42, 0.56)
	var ink := Color(0.06, 0.11, 0.18)
	var mir: float = 1.0 if face > 0.0 else -1.0

	Geo.box(self, Vector3(1.42, 0.40, 0.02), Vector3(dx, PLATFORM_Y + 2.71, zz), _m_sign_plate())
	var dest_lb := Geo.label(self, "往 %s" % dest, 0.0024, ink,
		Vector3(dx, PLATFORM_Y + 2.71, zz + face * 0.018), Vector3(0.0, yaw, 0.0))
	var badge_cyl := Geo.cylinder(self, 0.098, 0.02, Vector3(dx, PLATFORM_Y + 2.71, zz + face * 0.014),
		_m_line, Vector3(90.0, 0.0, 0.0), 18)
	var badge_lb := Geo.label(self, str(plat), 0.0022, Color(1.0, 1.0, 1.0),
		Vector3(dx, PLATFORM_Y + 2.71, zz + face * 0.030), Vector3(0.0, yaw, 0.0))
	var arrow_lb := Geo.label(self, "←", 0.0032, line_col,
		Vector3(dx, PLATFORM_Y + 2.70, zz + face * 0.018), Vector3(0.0, yaw, 0.0))
	var key: float = signf(side)
	if not _header_signs.has(key):
		_header_signs[key] = []
	(_header_signs[key] as Array).append({
		"dx": dx, "mir": mir, "dest": dest_lb, "cyl": badge_cyl, "badge": badge_lb, "arrow": arrow_lb,
	})
	_layout_header(_header_signs[key][(_header_signs[key] as Array).size() - 1])


func _layout_header(h: Dictionary) -> void:
	## 按箭头朝向摆位置：视觉右箭头 → 箭头在右端；左箭头 → 箭头在左端
	var mir: float = float(h["mir"])
	var dx: float = float(h["dx"])
	var left: bool = String((h["arrow"] as Label3D).text) == "←"
	var vt: float = 0.24 if left else -0.24
	var vb: float = -0.44 if left else 0.44
	var va: float = -0.63 if left else 0.63
	(h["dest"] as Node3D).position.x = dx + mir * vt
	(h["cyl"] as Node3D).position.x = dx + mir * vb
	(h["badge"] as Node3D).position.x = dx + mir * vb
	(h["arrow"] as Node3D).position.x = dx + mir * va


func set_face_direction(side: float, dir: int) -> void:
	## 门楣牌跟着这一侧轨道上那列车的真实开行方向走。
	## 屏幕坐标里世界 +x 落在哪边是定死的（side>0 的牌从站台看 +x 在左，side<0 在右），
	## 据此换算出箭头该指左还是指右，终点站也跟着换成那一头的终点。
	var key: float = signf(side)
	if int(_face_dir.get(key, 0)) == dir:
		return
	_face_dir[key] = dir
	var dest: String = String(all_names[all_names.size() - 1]) if dir > 0 else String(all_names[0])
	var arrow: String = ("←" if dir > 0 else "→") if key > 0.0 else ("→" if dir > 0 else "←")
	for h in (_header_signs.get(key, []) as Array):
		var d: Dictionary = h
		(d["dest"] as Label3D).text = "往 %s" % dest
		(d["arrow"] as Label3D).text = arrow
		_layout_header(d)


func _m_sign_plate() -> StandardMaterial3D:
	return Geo.mat("st_sign_plate_m", Color(0.99, 0.99, 0.985), 0.5, 0.0, Color(1.0, 1.0, 0.99), 0.55)


func set_screen_doors(open: bool, side: float = 0.0) -> void:
	## side = 0 表示两侧一起（测试用）；否则只开列车的停靠侧，另一侧必须保持关闭
	## 注意：开某一侧时要顺手把另一侧关回去，否则换边停靠会残留上一侧的开启状态
	var sign_side: float = signf(side)
	var want := {}
	if is_zero_approx(side):
		want[-1.0] = open
		want[1.0] = open
	else:
		want[sign_side] = open
		want[-sign_side] = false
	var todo: Array = []
	for sd in want.keys():
		if bool(_screen_open_sides.get(sd, false)) != bool(want[sd]):
			_screen_open_sides[sd] = bool(want[sd])
			todo.append(sd)
	if todo.is_empty():
		return
	for sd in todo:
		var now_open: bool = bool(_screen_open_sides.get(sd, false))
		for pair in _screen_panels:
			if not is_equal_approx(float(pair.get("side", 1.0)), float(sd)):
				continue
			var left: Node3D = pair["left"]
			var right: Node3D = pair["right"]
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(left, "position:x", -MetroTrain.DOOR_W * 0.25 - (0.62 if now_open else 0.0), 0.45)
			tween.tween_property(right, "position:x", MetroTrain.DOOR_W * 0.25 + (0.62 if now_open else 0.0), 0.45)
		for i in _screen_blockers.size():
			var blocker: Variant = _screen_blockers[i]
			if not (blocker is CollisionShape3D):
				continue
			var sd3: float = float(_screen_blocker_sides[i]) if i < _screen_blocker_sides.size() else 1.0
			if not is_equal_approx(sd3, float(sd)):
				continue
			blocker.disabled = now_open
	_screen_open = bool(_screen_open_sides.get(-1.0, false)) or bool(_screen_open_sides.get(1.0, false))


func screen_doors_open() -> bool:
	return _screen_open


func _pids_mats() -> Array:
	var bg := Geo.mat("st_pids_bg", Color(0.09, 0.13, 0.26), 0.80, 0.0, Color(0.05, 0.08, 0.17), 0.30)
	var r1 := Geo.mat("st_pids_row1", Color(0.42, 0.70, 0.84), 0.88, 0.0, Color(0.22, 0.46, 0.58), 0.16)
	var r2 := Geo.mat("st_pids_row2", Color(0.90, 0.94, 0.96), 0.88, 0.0, Color(0.74, 0.80, 0.84), 0.20)
	var bd := Geo.mat("st_pids_badge", Color(0.56, 0.10, 0.14), 0.60, 0.0, Color(0.40, 0.06, 0.10), 0.30)
	return [bg, r1, r2, bd]


func _pids_build_panel(holder: Node3D, w: float, h: float, row_n: int) -> Array:
	## 港铁式 PIDS：深蓝顶栏（天气 + 时钟）+ 三行天蓝/白交替的「终点 · 线路 · 分钟」
	var mats := _pids_mats()
	var bg: Material = mats[0]
	var r1: Material = mats[1]
	var r2: Material = mats[2]
	var badge: Material = mats[3]
	Geo.box(holder, Vector3(w + 0.14, h + 0.14, 0.10), Vector3.ZERO, _m_dark)
	Geo.box(holder, Vector3(w + 0.20, 0.05, 0.12), Vector3(0.0, h * 0.5 + 0.09, 0.0), _m_line)
	Geo.box(holder, Vector3(w + 0.20, 0.04, 0.12), Vector3(0.0, -h * 0.5 - 0.09, 0.0), _m_steel)
	for hx in [-w * 0.34, w * 0.34]:
		Geo.cylinder(holder, 0.028, 0.46, Vector3(hx, h * 0.5 + 0.32, 0.0), _m_steel, Vector3.ZERO, 6)
	var header_h: float = 0.17
	var rows_h: float = h - header_h - 0.04
	var row_h: float = (rows_h - float(row_n - 1) * 0.02) / float(row_n)
	var faces: Array = []
	for sgn in [1.0, -1.0]:
		var f := Node3D.new()
		f.position = Vector3(0.0, 0.0, sgn * 0.058)
		f.rotation_degrees.y = 0.0 if sgn > 0.0 else 180.0
		holder.add_child(f)
		Geo.box(f, Vector3(w, h, 0.02), Vector3.ZERO, bg)
		# 顶栏
		Geo.box(f, Vector3(w, header_h, 0.024), Vector3(0.0, h * 0.5 - header_h * 0.5, 0.006), bg)
		Geo.box(f, Vector3(w, 0.012, 0.028), Vector3(0.0, h * 0.5 - header_h, 0.008), _m_line)
		Geo.label(f, "☀ 26°C  68%", 0.0016, Color(0.84, 0.91, 1.0),
			Vector3(-w * 0.5 + 0.36, h * 0.5 - header_h * 0.5, 0.030))
		var clk := Geo.label(f, "10:53", 0.0022, Color(1, 1, 1),
			Vector3(w * 0.5 - 0.30, h * 0.5 - header_h * 0.5, 0.030))
		# 行
		var rows: Array = []
		for i in row_n:
			var cy: float = h * 0.5 - header_h - 0.02 - row_h * 0.5 - float(i) * (row_h + 0.02)
			Geo.box(f, Vector3(w - 0.02, row_h, 0.026), Vector3(0.0, cy, 0.008),
				r1 if i % 2 == 0 else r2)
			var dest := Geo.label(f, "", 0.0026, Color(0.08, 0.18, 0.36),
				Vector3(-w * 0.5 + 0.30, cy, 0.032))
			# 线路徽标（圆形）
			Geo.cylinder(f, 0.074, 0.012, Vector3(w * 0.5 - 0.92, cy, 0.026), badge,
				Vector3(90.0, 0.0, 0.0), 20)
			var plate_num := Geo.label(f, "1", 0.0018, Color(1, 1, 1), Vector3(w * 0.5 - 0.92, cy, 0.040))
			# 到站文本右移会被屏边切掉（"进站中"三字最宽），往内收并略缩一号
			var mins := Geo.label(f, "", 0.0026, Color(0.06, 0.16, 0.36),
				Vector3(w * 0.5 - 0.46, cy, 0.032))
			rows.append({"dest": dest, "min": mins, "plat": plate_num})
		faces.append({"rows": rows, "clock": clk})
	return faces


func _build_pids(side: float, _z: float) -> void:
	## 站台吊挂式 PIDS：三块双面屏，位于门楣上方、避开屏蔽门与柱列
	var si: int = int(side)
	var pz: float = side * 4.55
	var py: float = CEIL_Y - 1.34
	var arr: Array = []
	for dx in [-12.0, 0.0, 12.0]:
		var holder := Node3D.new()
		holder.position = Vector3(dx, py, pz)
		add_child(holder)
		var faces := _pids_build_panel(holder, 3.10, 1.06, 3)
		for fc in faces:
			_clock_labels.append(fc["clock"])
			arr.append(fc)
	_pids_labels[si] = arr


func set_pids(side: int, rows: Array, clock: String) -> void:
	## 刷新某一侧站台的 PIDS：rows 最多 3 行，每行 {dest, min, color}
	for panel in _pids_labels.get(side, []):
		var slots: Array = panel["rows"]
		for i in slots.size():
			var item: Dictionary = slots[i]
			var d: Label3D = item["dest"]
			var m: Label3D = item["min"]
			if i < rows.size():
				var info: Dictionary = rows[i]
				var dt: String = str(info.get("dest", ""))
				var mt: String = str(info.get("min", ""))
				if d.text != dt:
					d.text = dt
				if m.text != mt:
					m.text = mt
				var c: Color = info.get("tint", Color(0.06, 0.16, 0.36))
				if m.modulate != c:
					m.modulate = c
				var pn: Label3D = item.get("plat")
				if pn != null:
					var pt: String = str(info.get("plat", 1))
					if pn.text != pt:
						pn.text = pt
			else:
				if d.text != "":
					d.text = ""
				if m.text != "":
					m.text = ""
		var clk: Label3D = panel["clock"]
		if clk.text != clock:
			clk.text = clock

func door_world_positions() -> Array:
	var out := []
	for side in [-1.0, 1.0]:
		for dx in SCREEN_DOOR_X:
			out.append(global_transform * Vector3(dx, PLATFORM_Y + 0.9, side * HALF_Z))
	return out


func platform_center() -> Vector3:
	return global_transform * Vector3(0.0, PLATFORM_Y, 0.0)


func _build_core() -> void:
	var body := Geo.solid(self, "CoreBody", 1)
	var drop: float = CONCOURSE_Y - PLATFORM_Y
	var run: float = CORE_X1 - CORE_X0
	var x_top := CORE_X1
	var x_bot := CORE_X0

	var steps := 30
	var rise: float = drop / float(steps)
	var tread: float = run / float(steps)
	for i in steps:
		var sx: float = x_top - (float(i) + 0.5) * tread
		var top: float = CONCOURSE_Y - float(i + 1) * rise
		Geo.slab(self, body, Vector3(tread + 0.03, 0.46, STAIR_Z1 - STAIR_Z0),
			Vector3(sx, top - 0.23, (STAIR_Z0 + STAIR_Z1) * 0.5), _m_step)
		Geo.box(self, Vector3(0.07, 0.016, STAIR_Z1 - STAIR_Z0 - 0.10),
			Vector3(sx - tread * 0.5 + 0.035, top + 0.008, (STAIR_Z0 + STAIR_Z1) * 0.5), _m_nosing)
		# 踢面（深色），让台阶在掠射视角下仍有清晰的梯级
		Geo.box(self, Vector3(0.035, rise + 0.02, STAIR_Z1 - STAIR_Z0 - 0.02),
			Vector3(sx - tread * 0.5 + 0.018, top - rise * 0.5, (STAIR_Z0 + STAIR_Z1) * 0.5), _m_riser)
	# 梯段斜梁（侧板）与底板，避免台阶悬空
	var slope_len: float = sqrt(run * run + drop * drop)
	# 侧板与底板必须整体沉到踏步底面以下：贴着踏面放会把 30 级台阶糊成一块斜坡
	var mid_y: float = (CONCOURSE_Y + PLATFORM_Y) * 0.5
	for zz2 in [STAIR_Z0 + 0.02, STAIR_Z1 - 0.02]:
		var stringer := Geo.box(self, Vector3(slope_len, 0.26, 0.10),
			Vector3((x_top + x_bot) * 0.5, mid_y - 0.72, zz2), _m_tile_dark)
		stringer.rotation.z = atan2(drop, run)
	var soffit := Geo.box(self, Vector3(slope_len, 0.52, STAIR_Z1 - STAIR_Z0),
		Vector3((x_top + x_bot) * 0.5, mid_y - 0.80, (STAIR_Z0 + STAIR_Z1) * 0.5), _m_ceil)
	soffit.rotation.z = atan2(drop, run)

	# 梯段中间扶手
	var mid_z: float = (STAIR_Z0 + STAIR_Z1) * 0.5
	var slope_ang: float = atan2(drop, run)
	# 中间扶手两端各缩进 0.75m，端头改用竖直立杆收口：
	# 否则斜放的碰撞体会在梯口探出地面 0.4m，走楼梯会被撞停、还能踩上去
	var rail_len: float = sqrt(run * run + drop * drop) - 1.5
	var rail_c := Vector3((x_top + x_bot) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5, mid_z)
	var mid_rail := Geo.box(self, Vector3(rail_len, 0.07, 0.10),
		rail_c + Vector3(0.0, 0.95, 0.0), _m_steel)
	mid_rail.rotation.z = slope_ang
	_prop_box(Vector3(rail_len, 1.02, 0.16), rail_c + Vector3(0.0, 0.50, 0.0), slope_ang)
	# 两端立杆 + 端头弯头
	for tt in [0.045, 0.955]:
		var ex2: float = x_top + (x_bot - x_top) * tt
		var ey2: float = CONCOURSE_Y + (PLATFORM_Y - CONCOURSE_Y) * tt
		Geo.box(self, Vector3(0.09, 1.00, 0.09), Vector3(ex2, ey2 + 0.50, mid_z), _m_steel)
		_prop_box(Vector3(0.13, 1.02, 0.15), Vector3(ex2, ey2 + 0.50, mid_z), 0.0)
	for i in 5:
		var tt: float = (float(i) + 0.5) / 5.0
		var px2: float = x_top + (x_bot - x_top) * tt
		var py2: float = CONCOURSE_Y + (PLATFORM_Y - CONCOURSE_Y) * tt
		Geo.box(self, Vector3(0.06, 0.94, 0.06), Vector3(px2, py2 + 0.47, mid_z), _m_steel)
	# 楼梯上方不再挂横向灯带（会插进上段踏步、下端悬空），改用核心筒筒灯
	Geo.omni(self, Vector3((CORE_X0 + CORE_X1) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5 + 2.15,
		(STAIR_Z0 + STAIR_Z1) * 0.5), Color(1.0, 0.96, 0.90), 2.1, 9.0)
	Geo.omni(self, Vector3(CORE_X0 + 3.2, PLATFORM_Y + 2.6, (STAIR_Z0 + STAIR_Z1) * 0.5), Color(1.0, 0.95, 0.87), 2.6, 10.0)
	Geo.omni(self, Vector3(CORE_X0 + 1.0, PLATFORM_Y + 1.4, (STAIR_Z0 + STAIR_Z1) * 0.5), Color(1.0, 0.94, 0.86), 1.8, 7.0)
	Geo.omni(self, Vector3(CORE_X0 + 1.6, PLATFORM_Y + 2.3, (ESC_UP_Z0 + ESC_DN_Z1) * 0.5), Color(1.0, 0.95, 0.87), 2.2, 9.0)
	# 扶梯井中段补一盏，梯级和栏板在深处不至于全黑
	Geo.omni(self, Vector3((CORE_X0 + CORE_X1) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5 + 1.4, 1.4), Color(1.0, 0.96, 0.90), 1.7, 8.0)
	# 核心筒外皮：把楼梯/扶梯包成一个体块，站台侧下方留出入口
	var cz0: float = STAIR_Z0 - 0.24
	var cz1: float = ESC_DN_Z1 + 0.24
	var open_h := 2.45
	var wall_bottom: float = PLATFORM_Y + open_h
	var wall_top: float = CEIL_Y
	var wall_h: float = wall_top - wall_bottom
	# 站台侧长墙（西侧）
	Geo.slab(self, body, Vector3(0.24, wall_h, cz1 - cz0),
		Vector3(CORE_X0 - 0.12, (wall_bottom + wall_top) * 0.5, (cz0 + cz1) * 0.5), _m_wall)
	# 核心筒东端封墙：东侧原来整面敞着，站在东段站台能顺着楼梯旁边的缝看进筒内空洞
	Geo.slab(self, body, Vector3(0.24, wall_top - PLATFORM_Y, cz1 - cz0),
		Vector3(CORE_X1 + 0.12, (PLATFORM_Y + wall_top) * 0.5, (cz0 + cz1) * 0.5), _m_wall)
	# 两端封墙
	for zz in [cz0 - 0.12, cz1 + 0.12]:
		Geo.slab(self, body, Vector3(CORE_X1 - CORE_X0 + 0.7, wall_top - PLATFORM_Y, 0.24),
			Vector3((CORE_X0 + CORE_X1) * 0.5, (PLATFORM_Y + wall_top) * 0.5, zz), _m_wall)
	# 洞口过梁 + 立柱
	Geo.box(self, Vector3(0.34, 0.30, cz1 - cz0), Vector3(CORE_X0 - 0.12, wall_bottom - 0.15, (cz0 + cz1) * 0.5), _m_steel)
	for zz in [cz0 + 0.20, cz1 - 0.20]:
		Geo.slab(self, body, Vector3(0.30, open_h, 0.30), Vector3(CORE_X0 - 0.12, PLATFORM_Y + open_h * 0.5, zz), _m_steel)
	# 墙面装饰：线路色带 + 站台名 + 广告灯箱
	Geo.box(self, Vector3(0.05, 0.14, cz1 - cz0 - 0.6), Vector3(CORE_X0 - 0.26, wall_bottom + 0.42, (cz0 + cz1) * 0.5), _m_line)
	Geo.label(self, "1 号线  站台", 0.0040, Color(0.10, 0.18, 0.26), Vector3(CORE_X0 - 0.26, wall_bottom + 0.95, (cz0 + cz1) * 0.5 - 2.2),
		Vector3(0.0, -90.0, 0.0))
	for i in 2:
		var az: float = 1.4 + float(i) * 2.4
		Geo.box(self, Vector3(0.06, 1.10, 1.70), Vector3(CORE_X0 - 0.26, wall_bottom + 0.90, az), _m_dark)
		Geo.box(self, Vector3(0.03, 0.92, 1.52), Vector3(CORE_X0 - 0.30, wall_bottom + 0.90, az), _m_ad)

	# 栏板 + 扶手
	for zz in [STAIR_Z0 - 0.08, STAIR_Z1 + 0.08]:
		var plate := Geo.box(self, Vector3(run + 0.3, 1.02, 0.12),
			Vector3((x_top + x_bot) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5 + 0.55, zz), _m_glass)
		plate.rotation.z = atan2(drop, run)
		var rail := Geo.box(self, Vector3(run + 0.3, 0.08, 0.14),
			Vector3((x_top + x_bot) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5 + 1.10, zz), _m_steel)
		rail.rotation.z = atan2(drop, run)
		_prop_box(Vector3(run + 0.3, 1.22, 0.16),
			Vector3((x_top + x_bot) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5 + 0.62, zz), atan2(drop, run))

	_build_escalator(Vector3(x_top, CONCOURSE_Y, (ESC_UP_Z0 + ESC_UP_Z1) * 0.5),
		Vector3(x_bot, PLATFORM_Y, (ESC_UP_Z0 + ESC_UP_Z1) * 0.5), ESC_UP_Z1 - ESC_UP_Z0)
	# 下行扶梯：几何必须和上行一致（上端在上、下端在下），否则桁架/栏板会翻到空中交叉
	_build_escalator(Vector3(x_top, CONCOURSE_Y, (ESC_DN_Z0 + ESC_DN_Z1) * 0.5),
		Vector3(x_bot, PLATFORM_Y, (ESC_DN_Z0 + ESC_DN_Z1) * 0.5), ESC_DN_Z1 - ESC_DN_Z0)

	# 两台扶梯之间的共用分隔体（避免两片栏板并排成「柱子」）
	var sep_drop: float = CONCOURSE_Y - PLATFORM_Y
	var sep_run: float = CORE_X1 - CORE_X0
	var sep_len: float = sqrt(sep_run * sep_run + sep_drop * sep_drop)
	var sep_ang: float = atan2(sep_drop, sep_run)
	var sep_dir: float = 1.0 if x_top > x_bot else -1.0
	var sep_c := Vector3((x_top + x_bot) * 0.5, (CONCOURSE_Y + PLATFORM_Y) * 0.5, 1.4)
	for part in [[0.66, 0.30, _m_esc_panel], [0.38, 0.82, _m_esc_glass]]:
		var bx2: MeshInstance3D = Geo.box(self, Vector3(sep_len, part[0], 0.44),
			sep_c + Vector3(0.0, part[1], 0.0), part[2])
		bx2.rotation.z = sep_ang * sep_dir
	Geo.box(self, Vector3(sep_len, 0.05, 0.03), sep_c + Vector3(0.0, 0.62, 0.0), _m_line)
	# 核心筒内填墙：楼梯与扶梯之间、以及两端和筒壁之间原本是竖向通缝，
	# 从站台往洞里看能直接透到楼体外（看着像地图外的空洞），这里全部用实墙堵死
	var infill_x0: float = CORE_X0 - 0.24
	var infill_w: float = x_top - infill_x0
	var infill_h: float = CEIL_Y - PLATFORM_Y
	for seg in [[STAIR_Z0 - 0.06, 0.12], [STAIR_Z1 + 0.20, 0.40], [ESC_DN_Z1 + 0.12, 0.24]]:
		Geo.slab(self, body, Vector3(infill_w, infill_h, float(seg[1])),
			Vector3((infill_x0 + x_top) * 0.5, PLATFORM_Y + infill_h * 0.5, float(seg[0])), _m_wall)
	for sep_x in [x_top + sep_dir * 0.17, x_bot - sep_dir * 0.17]:
		var sep_y: float = CONCOURSE_Y if sep_x > 0.0 else PLATFORM_Y
		Geo.box(self, Vector3(0.30, 0.98, 0.42), Vector3(sep_x, sep_y + 0.50, 1.4), _m_esc_glass)
		Geo.box(self, Vector3(0.30, 0.30, 0.44), Vector3(sep_x, sep_y + 0.16, 1.4), _m_esc_panel)
		Geo.box(self, Vector3(0.06, 1.00, 0.46), Vector3(sep_x, sep_y + 0.50, 1.4), _m_steel)
	Geo.box(self, Vector3(0.16, 0.10, 0.16), Vector3(x_top + sep_dir * 0.17, CONCOURSE_Y + 1.06, 1.4), _m_dark)


func _build_escalator(top: Vector3, bottom: Vector3, width: float) -> void:
	## 扶梯：桁架侧板 + 踏板带 + 围裙板 + 玻璃栏板 + 扶手带 + 端部回转 + 出入口盖板
	var drop: float = top.y - bottom.y
	var run: float = absf(top.x - bottom.x)
	var length: float = sqrt(run * run + drop * drop)
	var angle: float = atan2(drop, run)
	# dir = 从 top 端朝外指的 x 方向（上端在上、下端在下，桁架/栏板才不会翻到空中交叉）
	var dir: float = 1.0 if top.x > bottom.x else -1.0
	var rot_z: float = angle * dir
	var center := (top + bottom) * 0.5
	var half: float = width * 0.5

	# 桁架侧板（实心，避免从侧面看穿）
	for sgn in [-1.0, 1.0]:
		var truss := Geo.box(self, Vector3(length, 0.56, 0.09),
			Vector3(center.x, center.y - 0.36, center.z + sgn * (half - 0.05)), _m_esc_truss)
		truss.rotation.z = rot_z
	# 底板
	var plate := Geo.box(self, Vector3(length, 0.06, width - 0.16),
		Vector3(center.x, center.y - 0.64, center.z), _m_esc_truss)
	plate.rotation.z = rot_z
	# 梯级：真实 3D 台阶（踏板 + 踢面 + 黄色边缘条）
	var n_steps := 24
	var step_run: float = run / float(n_steps)
	var step_rise: float = drop / float(n_steps)
	var dofr: float = 1.0 if bottom.x > top.x else -1.0
	for i in n_steps:
		var cx: float = top.x + (bottom.x - top.x) * (float(i) + 0.5) / float(n_steps)
		var cy: float = top.y + (bottom.y - top.y) * (float(i) + 0.5) / float(n_steps)
		Geo.box(self, Vector3(step_run + 0.01, 0.05, width - 0.28), Vector3(cx, cy, center.z), _m_esc_step)
		Geo.box(self, Vector3(0.04, step_rise + 0.01, width - 0.28),
			Vector3(cx + dofr * step_run * 0.5, cy + step_rise * 0.5, center.z), _m_esc_riser)
		Geo.box(self, Vector3(0.06, 0.012, width - 0.31),
			Vector3(cx + dofr * (step_run * 0.5 - 0.03), cy + 0.031, center.z), _m_comb)
	# 踏板带整体底板（防止从梯级缝隙看穿）
	var band := Geo.box(self, Vector3(length, 0.10, width - 0.26),
		Vector3(center.x, center.y - 0.16, center.z), _m_esc_truss)
	band.rotation.z = rot_z
	# 两侧：围裙板 + 玻璃栏板 + 扶手带 + 端部回转
	for sgn in [-1.0, 1.0]:
		var zz: float = center.z + sgn * (half - 0.06)
		var skirt := Geo.box(self, Vector3(length, 0.66, 0.12),
			Vector3(center.x, center.y + 0.30, zz), _m_esc_panel)
		skirt.rotation.z = rot_z
		var sline := Geo.box(self, Vector3(length - 0.30, 0.05, 0.03),
			Vector3(center.x, center.y + 0.30, zz - sgn * 0.075), _m_line)
		sline.rotation.z = rot_z
		var glass := Geo.box(self, Vector3(length, 0.38, 0.05),
			Vector3(center.x, center.y + 0.82, zz), _m_esc_glass)
		glass.rotation.z = rot_z
		var belt := Geo.box(self, Vector3(length + 0.06, 0.10, 0.15),
			Vector3(center.x, center.y + 1.06, zz), _m_dark)
		belt.rotation.z = rot_z
		var cap := Geo.box(self, Vector3(length + 0.06, 0.03, 0.17),
			Vector3(center.x, center.y + 1.12, zz), _m_steel)
		cap.rotation.z = rot_z
		# 端部：扶手水平回转段 + 立板 + 端头球
		for pair in [[top, 1.0], [bottom, -1.0]]:
			var e: Vector3 = pair[0]
			var sg: float = pair[1]
			var ex: float = e.x + sg * dir * 0.17
			Geo.box(self, Vector3(0.36, 0.10, 0.15), Vector3(ex, e.y + 1.06, zz), _m_dark)
			Geo.box(self, Vector3(0.36, 0.03, 0.17), Vector3(ex, e.y + 1.12, zz), _m_steel)
			Geo.box(self, Vector3(0.30, 0.98, 0.10), Vector3(ex, e.y + 0.50, zz), _m_esc_glass)
			Geo.box(self, Vector3(0.05, 1.00, 0.13), Vector3(ex - 0.14, e.y + 0.50, zz), _m_steel)
			Geo.box(self, Vector3(0.05, 1.00, 0.13), Vector3(ex + 0.14, e.y + 0.50, zz), _m_steel)
			Geo.box(self, Vector3(0.30, 0.30, 0.11), Vector3(ex, e.y + 0.16, zz), _m_esc_panel)
			Geo.sphere(self, 0.072, Vector3(ex + sg * dir * 0.16, e.y + 1.05, zz), _m_dark)
	# 出入口盖板（与地面同色，不抢视觉）+ 梳齿板
	Geo.box(self, Vector3(1.30, 0.07, width), Vector3(top.x + 0.65 * dir, top.y - 0.035, center.z), _m_step)
	Geo.box(self, Vector3(1.30, 0.07, width), Vector3(bottom.x - 0.65 * dir, bottom.y - 0.035, center.z), _m_step)
	Geo.box(self, Vector3(0.24, 0.045, width - 0.28), Vector3(top.x + 0.12 * dir, top.y + 0.012, center.z), _m_comb)
	Geo.box(self, Vector3(0.24, 0.045, width - 0.28), Vector3(bottom.x - 0.12 * dir, bottom.y + 0.012, center.z), _m_comb)
	# 梯级照明
	for i in 4:
		var t2: float = (float(i) + 0.5) / 4.0
		var lx3: float = top.x + (bottom.x - top.x) * t2
		var ly3: float = top.y + (bottom.y - top.y) * t2
		Geo.omni(self, Vector3(lx3, ly3 + 1.8, center.z), Color(1.0, 0.95, 0.87), 1.4, 7.0)
	# 碰撞：斜面走道 + 两侧栏板（原来挂在 Node3D 上，等于没有碰撞）
	_prop_box(Vector3(length, 0.34, width - 0.20), Vector3(center.x, center.y - 0.10, center.z), rot_z)
	for sgn2 in [-1.0, 1.0]:
		_prop_box(Vector3(length, 1.34, 0.20),
			Vector3(center.x, center.y + 0.67, center.z + sgn2 * (half - 0.06)), rot_z)
	# 上下端出入口盖板碰撞（与站厅/站台地面齐平，避免踩空或卡住）
	_prop_box(Vector3(1.34, 0.24, width), Vector3(top.x + 0.66 * dir, top.y - 0.14, center.z))
	_prop_box(Vector3(1.34, 0.24, width), Vector3(bottom.x - 0.66 * dir, bottom.y - 0.14, center.z))


# ---------------------------------------------------------------- 站厅
func _build_concourse() -> void:
	var body := Geo.solid(self, "ConcourseBody", 1)
	var z_len: float = CONC_Z1 - CONC_Z0
	var x_len: float = CONC_HALF_X * 2.0
	var floor_y: float = CONCOURSE_Y
	var hole_x0 := CORE_X0 - 0.06
	var hole_x1 := CORE_X1 + 0.06
	var hole_z0 := STAIR_Z0 - 0.06
	var hole_z1 := ESC_DN_Z1 + 0.06

	Geo.slab(self, body, Vector3(hole_x0 + CONC_HALF_X, 0.30, z_len),
		Vector3((-CONC_HALF_X + hole_x0) * 0.5, floor_y - 0.15, (CONC_Z0 + CONC_Z1) * 0.5), _m_floor)
	Geo.slab(self, body, Vector3(CONC_HALF_X - hole_x1, 0.30, z_len),
		Vector3((hole_x1 + CONC_HALF_X) * 0.5, floor_y - 0.15, (CONC_Z0 + CONC_Z1) * 0.5), _m_floor)
	Geo.slab(self, body, Vector3(hole_x1 - hole_x0, 0.30, hole_z0 - CONC_Z0),
		Vector3((hole_x0 + hole_x1) * 0.5, floor_y - 0.15, (CONC_Z0 + hole_z0) * 0.5), _m_floor)
	Geo.slab(self, body, Vector3(hole_x1 - hole_x0, 0.30, CONC_Z1 - hole_z1),
		Vector3((hole_x0 + hole_x1) * 0.5, floor_y - 0.15, (hole_z1 + CONC_Z1) * 0.5), _m_floor)
	# 洞边护栏（站厅一侧）
	Geo.box(self, Vector3(hole_x1 - hole_x0, 1.05, 0.10),
		Vector3((hole_x0 + hole_x1) * 0.5, floor_y + 0.52, hole_z0), _m_glass)
	Geo.box(self, Vector3(0.10, 1.05, hole_z1 - hole_z0), Vector3(hole_x0, floor_y + 0.52, (hole_z0 + hole_z1) * 0.5), _m_glass)

	for zz in [CONC_Z0 + 1.6, CONC_Z1 - 1.4]:
		Geo.box(self, Vector3(x_len - 1.0, 0.04, 0.5), Vector3(0.0, floor_y + 0.02, zz), _m_tile_dark)

	# 墙体
	var wall_h: float = CONC_CEIL - floor_y
	for side in [-1.0, 1.0]:
		Geo.slab(self, body, Vector3(0.35, wall_h, z_len),
			Vector3(side * CONC_HALF_X, (floor_y + CONC_CEIL) * 0.5, (CONC_Z0 + CONC_Z1) * 0.5), _m_wall)
	Geo.slab(self, body, Vector3(x_len, wall_h, 0.35), Vector3(0.0, (floor_y + CONC_CEIL) * 0.5, CONC_Z0), _m_wall)
	Geo.slab(self, body, Vector3(CONC_HALF_X - SHAFT_HALF, wall_h, 0.35),
		Vector3(-(SHAFT_HALF + CONC_HALF_X) * 0.5, (floor_y + CONC_CEIL) * 0.5, CONC_Z1), _m_wall)
	Geo.slab(self, body, Vector3(CONC_HALF_X - SHAFT_HALF, wall_h, 0.35),
		Vector3((SHAFT_HALF + CONC_HALF_X) * 0.5, (floor_y + CONC_CEIL) * 0.5, CONC_Z1), _m_wall)
	for side in [-1.0, 1.0]:
		var wz: float = (CONC_Z0 + CONC_Z1) * 0.5
		Geo.box(self, Vector3(0.06, 0.90, z_len - 0.8), Vector3(side * (CONC_HALF_X - 0.19), floor_y + 0.45, wz), _m_tile_dark)
		Geo.box(self, Vector3(0.07, 0.12, z_len - 0.8), Vector3(side * (CONC_HALF_X - 0.18), floor_y + 0.96, wz), _m_line)
		Geo.box(self, Vector3(0.07, 0.05, z_len - 0.8), Vector3(side * (CONC_HALF_X - 0.18), floor_y + 0.30, wz), _m_steel)
	# 地面靠墙的深色石材收边
	Geo.box(self, Vector3(x_len - 1.2, 0.02, 1.0), Vector3(0.0, floor_y + 0.01, CONC_Z0 + 0.5), _m_tile_dark)
	Geo.box(self, Vector3(x_len - 1.2, 0.02, 0.9), Vector3(0.0, floor_y + 0.01, CONC_Z1 - 0.45), _m_tile_dark)

	# 天花板 + 格栅 + 连续灯带
	Geo.slab(self, body, Vector3(x_len, 0.30, z_len), Vector3(0.0, CONC_CEIL + 0.15, (CONC_Z0 + CONC_Z1) * 0.5), _m_ceil)
	var rib_mat := Geo.mat("st_rib", Color(0.88, 0.875, 0.865), 0.62, 0.0, Color(0.55, 0.54, 0.52), 0.25)
	var slot_mat := Geo.mat("st_slot", Color(0.10, 0.11, 0.12), 0.5)
	var glow_mat := Geo.mat("st_glow", Color(1.0, 0.985, 0.95), 0.35, 0.0, Color(1.0, 0.97, 0.90), 1.15)
	for i in 15:
		var rz: float = CONC_Z0 + 0.6 + float(i) * 1.06
		Geo.box(self, Vector3(x_len - 0.4, 0.06, 0.07), Vector3(0.0, CONC_CEIL - 0.03, rz), rib_mat)
	for lz in [-3.6, 2.4, 8.2]:
		# 灯带不得跨过核心筒洞口（否则从扶梯抬头会看到「二楼灯条飘在扶梯上」）
		var spans: Array = []
		if lz + 0.50 > hole_z0 and lz - 0.50 < hole_z1:
			spans = [[-11.2, hole_x0 - 0.12], [hole_x1 + 0.12, 11.2]]
		else:
			spans = [[-11.2, 11.2]]
		for sp in spans:
			var sw: float = float(sp[1]) - float(sp[0])
			var scx: float = (float(sp[0]) + float(sp[1])) * 0.5
			Geo.box(self, Vector3(sw, 0.16, 0.86), Vector3(scx, CONC_CEIL - 0.08, lz), slot_mat)
			Geo.box(self, Vector3(sw - 0.40, 0.04, 0.62), Vector3(scx, CONC_CEIL - 0.17, lz), glow_mat)
			# 收头（灯带端头封板，避免切口裸露）
			for ex2 in [float(sp[0]) + 0.10, float(sp[1]) - 0.10]:
				Geo.box(self, Vector3(0.20, 0.20, 0.90), Vector3(ex2, CONC_CEIL - 0.09, lz), rib_mat)
	for i in 4:
		Geo.omni(self, Vector3(-8.0 + float(i) * 5.4, CONC_CEIL - 0.7, 3.6), Color(1.0, 0.98, 0.93), 2.6, 15.0)
	Geo.omni(self, Vector3(0.0, CONC_CEIL - 0.7, 8.6), Color(1.0, 0.98, 0.93), 2.2, 13.0)

	# 站名墙（独立安装的站名板，两侧墙各一块，位置避开广告灯箱）
	for side in [-1.0, 1.0]:
		var px3: float = side * (CONC_HALF_X - 0.22)
		var yaw3: float = -90.0 * side
		Geo.box(self, Vector3(0.10, 1.32, 3.80), Vector3(px3, floor_y + 2.28, -1.30), _m_sign)
		Geo.box(self, Vector3(0.04, 0.08, 3.80), Vector3(px3 - side * 0.06, floor_y + 1.64, -1.30), _m_line)
		Geo.box(self, Vector3(0.04, 0.06, 3.84), Vector3(px3 - side * 0.06, floor_y + 2.96, -1.30), _m_steel)
		Geo.label(self, station_name, 0.0110, Color(0.06, 0.26, 0.40),
			Vector3(px3 - side * 0.07, floor_y + 2.44, -1.30), Vector3(0.0, yaw3, 0.0))
		Geo.label(self, "METRO  ·  %s" % line_label, 0.0032, Color(0.16, 0.32, 0.44),
			Vector3(px3 - side * 0.07, floor_y + 1.93, -1.30), Vector3(0.0, yaw3, 0.0))
		# 板下洗墙灯
		Geo.box(self, Vector3(0.06, 0.05, 3.20), Vector3(px3 - side * 0.16, floor_y + 1.60, -1.30), _m_strip)

	# 柱子
	for cx in [-8.6, 6.6]:
		for cz in [-3.4, 8.4]:
			Geo.slab(self, body, Vector3(0.62, wall_h, 0.62), Vector3(cx, (floor_y + CONC_CEIL) * 0.5, cz), _m_wall)
			Geo.box(self, Vector3(0.72, 0.12, 0.72), Vector3(cx, floor_y + 0.06, cz), _m_steel)

	_build_concourse_extras(body, floor_y)
	_build_gates(Vector3(0.0, floor_y, 7.4))
	_build_ticket_machines(Vector3(-10.6, floor_y, 5.6))
	_build_signs()
	_build_route_board(Vector3(10.60, floor_y, 4.60), -90.0)


func _build_concourse_extras(body: StaticBody3D, floor_y: float) -> void:
	## 客服中心 / 广告灯箱 / 长椅 / 垃圾桶 / 盲道 / 导向
	# 客服中心（半开放柜台）
	var bx: float = -7.6
	var bz: float = 3.9
	Geo.slab(self, body, Vector3(3.0, 2.30, 2.20), Vector3(bx, floor_y + 1.15, bz), _m_wall)
	Geo.box(self, Vector3(3.2, 0.16, 2.4), Vector3(bx, floor_y + 2.38, bz), _m_steel)
	Geo.box(self, Vector3(2.6, 1.05, 0.10), Vector3(bx, floor_y + 1.55, bz + 1.12), _m_glass_clear)
	Geo.box(self, Vector3(2.8, 0.10, 0.30), Vector3(bx, floor_y + 1.06, bz + 1.16), _m_steel)
	Geo.box(self, Vector3(3.0, 0.50, 2.2), Vector3(bx, floor_y + 0.25, bz), _m_tile_dark)
	Geo.box(self, Vector3(2.2, 0.34, 0.06), Vector3(bx, floor_y + 2.10, bz + 1.14), _m_line)
	Geo.label(self, "客服中心", 0.0030, Color(1, 1, 1), Vector3(bx, floor_y + 2.10, bz + 1.19))
	Geo.label(self, "Customer Service", 0.0016, Color(0.80, 0.92, 0.97), Vector3(bx, floor_y + 1.90, bz + 1.19))
	# 侧墙广告灯箱（避开站名板 z∈[-3.2,0.6]）
	for side in [-1.0, 1.0]:
		for az in [-4.80, 2.50, 6.20]:
			Geo.box(self, Vector3(0.10, 1.70, 2.30), Vector3(side * (CONC_HALF_X - 0.30), floor_y + 1.85, az), _m_dark)
			Geo.box(self, Vector3(0.04, 1.50, 2.10), Vector3(side * (CONC_HALF_X - 0.36), floor_y + 1.85, az),
				_m_ad if int(az * 10.0) % 2 == 0 else _m_ad2)
			for yy in [-0.42, 0.0, 0.42]:
				Geo.box(self, Vector3(0.02, 0.10, 1.70), Vector3(side * (CONC_HALF_X - 0.39), floor_y + 1.85 + yy, az), _m_dark)
	# 长椅（非付费区）
	for side in [-1.0, 1.0]:
		Geo.box(self, Vector3(2.8, 0.10, 0.50), Vector3(side * 6.2, floor_y + 0.44, 9.4), _m_wood)
		Geo.box(self, Vector3(2.8, 0.48, 0.07), Vector3(side * 6.2, floor_y + 0.70, 9.62), _m_wood)
		for lx in [-1.1, 1.1]:
			Geo.box(self, Vector3(0.08, 0.44, 0.46), Vector3(side * 6.2 + lx, floor_y + 0.22, 9.4), _m_steel)
		_prop_box(Vector3(2.86, 0.96, 0.58), Vector3(side * 6.2, floor_y + 0.48, 9.44))
	# 垃圾桶
	for side in [-1.0, 1.0]:
		Geo.cylinder(self, 0.26, 0.86, Vector3(side * 4.2, floor_y + 0.43, 9.6), _m_steel, Vector3.ZERO, 12)
		Geo.cylinder(self, 0.28, 0.07, Vector3(side * 4.2, floor_y + 0.89, 9.6), _m_dark, Vector3.ZERO, 12)
		_prop_box(Vector3(0.58, 0.94, 0.58), Vector3(side * 4.2, floor_y + 0.47, 9.6))
	# 盲道：出入口 → 闸机 → 站台
	Geo.box(self, Vector3(0.34, 0.014, 2.60), Vector3(0.0, floor_y + 0.008, 9.10), _m_tactile)
	Geo.box(self, Vector3(4.80, 0.014, 0.34), Vector3(0.0, floor_y + 0.008, 8.55), _m_tactile)
	Geo.box(self, Vector3(0.34, 0.014, 3.40), Vector3(0.0, floor_y + 0.008, 5.20), _m_tactile)
	Geo.box(self, Vector3(3.40, 0.014, 0.34), Vector3(-1.80, floor_y + 0.008, 3.55), _m_tactile)
	# 首末班车 / 票价表（侧墙）
	for side in [-1.0, 1.0]:
		var bz2: float = 9.15
		Geo.box(self, Vector3(0.08, 1.90, 2.20), Vector3(side * (CONC_HALF_X - 0.30), floor_y + 1.55, bz2),
			Geo.mat("st_board2", Color(0.08, 0.16, 0.24), 0.55, 0.0, Color(0.10, 0.20, 0.30), 0.45))
		Geo.label(self, "首末班车\nFirst / Last", 0.0024, Color(0.98, 0.99, 1.0),
			Vector3(side * (CONC_HALF_X - 0.35), floor_y + 2.12, bz2), Vector3(0.0, -90.0 * side, 0.0))
		Geo.label(self, "06:10  ·  23:20", 0.0021, Color(0.86, 0.95, 1.0),
			Vector3(side * (CONC_HALF_X - 0.35), floor_y + 1.62, bz2), Vector3(0.0, -90.0 * side, 0.0))
		Geo.omni(self, Vector3(side * (CONC_HALF_X - 0.95), floor_y + 2.30, bz2), Color(1.0, 0.97, 0.90), 1.2, 5.0)


func _build_gates(origin: Vector3) -> void:
	for i in 5:
		var gx: float = -5.2 + float(i) * 2.6
		var base := Geo.solid(self, "Gate%d" % i, 1)
		base.position = origin + Vector3(gx, 0.0, 0.0)
		for side in [-1.0, 1.0]:
			var px: float = side * 0.56
			# 柜体：深色基座 + 主柜 + 内收上柜 + 玻璃顶盖
			Geo.box(base, Vector3(0.34, 0.10, 1.36), Vector3(px, 0.05, 0.0), _m_dark)
			Geo.box(base, Vector3(0.30, 0.92, 1.30), Vector3(px, 0.56, 0.0), _m_steel)
			Geo.box(base, Vector3(0.24, 0.18, 1.24), Vector3(px, 1.11, 0.0), _m_steel)
			Geo.box(base, Vector3(0.26, 0.05, 1.26), Vector3(px, 1.165, 0.0), _m_dark)
			Geo.box(base, Vector3(0.015, 0.62, 0.78), Vector3(px + (0.152 if side > 0 else -0.152), 0.58, 0.0),
				Geo.mat("st_gate_panel", Color(0.30, 0.33, 0.36), 0.35, 0.30))
			Geo.box(base, Vector3(0.02, 0.05, 0.78), Vector3(px + (0.155 if side > 0 else -0.155), 0.94, 0.0), _m_line)
			Geo.box(base, Vector3(0.10, 0.012, 1.10), Vector3(px, 1.03, 0.0), _m_line)
			Geo.box(base, Vector3(0.22, 0.02, 0.26), Vector3(px, 1.205, -0.40),
				Geo.mat("st_gate_glass", Color(0.10, 0.13, 0.16), 0.12, 0.1, Color(0.10, 0.45, 0.30), 0.35))
			for lz in [-0.50, 0.50]:
				Geo.box(base, Vector3(0.31, 0.04, 0.05), Vector3(px, 1.14, lz),
					Geo.mat("st_gate_led", Color(0.2, 0.9, 0.4), 0.4, 0.0, Color(0.2, 1.0, 0.45), 2.0))
			Geo.collide(base, Vector3(0.30, 1.10, 1.30), Vector3(px, 0.60, 0.0))
			Geo.label(base, "刷卡区", 0.0011, Color(0.80, 0.88, 0.95), Vector3(px, 1.215, 0.16), Vector3(-90, 0, 0))
		var flap := Node3D.new()
		flap.position = Vector3(0.0, 0.64, 0.0)
		base.add_child(flap)
		for side in [-1.0, 1.0]:
			Geo.box(flap, Vector3(0.42, 0.74, 0.06), Vector3(side * 0.21, 0.0, 0.0), _m_glass)
		_gate_flaps.append(flap)
		_gate_blockers.append(Geo.collide(base, Vector3(1.10, 1.32, 0.10), Vector3(0.0, 0.66, 0.0)))
		# 地面排队黄线 + 箭头
		for side2 in [-1.0, 1.0]:
			Geo.box(base, Vector3(0.06, 0.012, 1.30), Vector3(side2 * 0.92, 0.008, 0.0), _m_tactile)
		Geo.box(base, Vector3(0.16, 0.012, 0.50), Vector3(0.0, 0.008, 1.55), _m_tactile)
		Geo.box(base, Vector3(0.44, 0.012, 0.14), Vector3(0.0, 0.008, 1.34), _m_tactile)


func _build_ticket_machines(origin: Vector3) -> void:
	for i in 2:
		var mv: Vector3 = origin + Vector3(0.0, 0.0, float(i) * 1.6)
		Geo.box(self, Vector3(0.78, 1.9, 0.6), mv + Vector3(0.0, 0.95, 0.0),
			Geo.mat("st_tvm", Color(0.28, 0.34, 0.40), 0.45, 0.3))
		Geo.box(self, Vector3(0.56, 0.44, 0.06), mv + Vector3(0.0, 1.45, 0.31),
			Geo.mat("st_tvm_screen", Color(0.10, 0.30, 0.42), 0.3, 0.0, Color(0.15, 0.45, 0.58), 1.2))
		Geo.box(self, Vector3(0.32, 0.10, 0.10), mv + Vector3(0.0, 1.05, 0.31), _m_dark)
		Geo.label(self, "自动售票", 0.0017, Color(0.94, 0.96, 1.0), mv + Vector3(0.0, 1.78, 0.31), Vector3.ZERO)
		var tb := Geo.solid(self, "TvmBody%d" % i, 1)
		Geo.collide(tb, Vector3(0.78, 1.9, 0.6), mv + Vector3(0.0, 0.95, 0.0))


func _build_signs() -> void:
	for lx in [-9.4, 2.4]:
		Geo.box(self, Vector3(3.0, 0.66, 0.10), Vector3(lx, CONC_CEIL - 0.6, 2.4), _m_sign)
		for sgn in [1.0, -1.0]:
			Geo.label(self, "1 号线  乘车", 0.0026, Color(1, 1, 1),
				Vector3(lx, CONC_CEIL - 0.55, 2.4 + sgn * 0.07), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))
			Geo.label(self, "Line 1   To Trains", 0.0015, Color(0.76, 0.88, 0.95),
				Vector3(lx, CONC_CEIL - 0.76, 2.4 + sgn * 0.07), Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))
	Geo.box(self, Vector3(2.6, 0.6, 0.10), Vector3(0.0, CONC_CEIL - 0.6, 9.4),
		Geo.mat("st_exit", Color(0.10, 0.42, 0.24), 0.5, 0.0, Color(0.1, 0.5, 0.25), 0.6))
	for sgn in [1.0, -1.0]:
		Geo.label(self, "出口 EXIT  A", 0.0025, Color(1, 1, 1), Vector3(0.0, CONC_CEIL - 0.60, 9.4 + sgn * 0.07),
			Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))


func _build_concourse_pids() -> void:
	## 站厅闸机上方吊挂双面大屏：两个方向各一行实时到站 + 一行提示
	var holder := Node3D.new()
	holder.position = Vector3(0.0, CONC_CEIL - 0.86, 6.35)
	add_child(holder)
	var faces := _pids_build_panel(holder, 4.62, 1.24, 3)
	_cpids = faces


func set_concourse_pids(rows: Array, clock: String) -> void:
	for f in _cpids:
		var slots: Array = f["rows"]
		for i in slots.size():
			var item: Dictionary = slots[i]
			var d: Label3D = item["dest"]
			var m: Label3D = item["min"]
			if i < rows.size():
				var info: Dictionary = rows[i]
				var dt: String = str(info.get("dest", ""))
				var mt: String = str(info.get("min", ""))
				if d.text != dt:
					d.text = dt
				if m.text != mt:
					m.text = mt
				var c: Color = info.get("tint", Color(0.06, 0.16, 0.36))
				if m.modulate != c:
					m.modulate = c
			else:
				if d.text != "":
					d.text = ""
				if m.text != "":
					m.text = ""
		var clk: Label3D = f["clock"]
		if clk.text != clock:
			clk.text = clock

func _build_route_board(pos: Vector3, yaw: float) -> void:
	## 落地式线路图灯箱（自带底座与边框，站内任何角度都能读）
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw
	add_child(holder)
	var bw := 4.40
	var bh := 1.95
	var by := 1.62
	# 底座 + 立柱
	Geo.box(holder, Vector3(bw + 0.30, 0.10, 0.56), Vector3(0.0, 0.05, 0.0), _m_steel)
	Geo.box(holder, Vector3(bw + 0.16, 0.06, 0.42), Vector3(0.0, 0.12, 0.0), _m_dark)
	for lx in [-1.62, 1.62]:
		Geo.box(holder, Vector3(0.14, 0.72, 0.14), Vector3(lx, 0.46, 0.0), _m_steel)
		Geo.box(holder, Vector3(0.30, 0.04, 0.30), Vector3(lx, 0.15, 0.0), _m_dark)
	# 灯箱外框 + 面板
	Geo.box(holder, Vector3(bw + 0.24, bh + 0.24, 0.16), Vector3(0.0, by, 0.0), _m_dark)
	Geo.box(holder, Vector3(bw, bh, 0.19), Vector3(0.0, by, 0.0), Geo.mat("st_board", Color(0.97, 0.98, 0.99), 0.5, 0.0, Color(0.90, 0.94, 0.98), 0.95))
	Geo.box(holder, Vector3(bw + 0.26, 0.05, 0.18), Vector3(0.0, by + bh * 0.5 + 0.10, 0.02), _m_line)
	Geo.box(holder, Vector3(bw + 0.26, 0.03, 0.18), Vector3(0.0, by - bh * 0.5 - 0.10, 0.02), _m_steel)
	# 标题
	Geo.label(holder, "1 号线  线路图", 0.0042, Color(0.08, 0.14, 0.22), Vector3(-0.34, by + 0.735, 0.11))
	Geo.box(holder, Vector3(0.44, 0.44, 0.03), Vector3(1.72, by + 0.74, 0.11), _m_line)
	Geo.label(holder, "1", 0.0060, Color(1, 1, 1), Vector3(1.72, by + 0.74, 0.13))
	Geo.label(holder, "LINE 1  ROUTE MAP", 0.0013, Color(0.40, 0.48, 0.58), Vector3(-1.02, by + 0.575, 0.11))
	# 线路：站点间距收在板内（原来 ±4.8 超出板宽 ±3.3）
	var n: int = all_names.size()
	var step: float = 1.62
	var ly: float = by + 0.10
	var x0: float = -step * float(n - 1) * 0.5
	Geo.box(holder, Vector3(step * float(n - 1) + 0.9, 0.09, 0.03),
		Vector3(0.0, ly, 0.105), _m_line)
	for i in n:
		var x: float = x0 + float(i) * step
		var here: bool = i == station_index
		Geo.cylinder(holder, 0.155 if here else 0.095, 0.07, Vector3(x, ly, 0.115),
			Geo.mat("st_dot_here", Color(0.90, 0.30, 0.10), 0.5) if here else _m_line, Vector3(90, 0, 0), 16)
		Geo.cylinder(holder, 0.055, 0.08, Vector3(x, ly, 0.125), Geo.mat("st_dot_core", Color(0.99, 0.99, 0.99), 0.6),
			Vector3(90, 0, 0), 12)
		Geo.label(holder, all_names[i], 0.00330, Color(0.07, 0.11, 0.17) if not here else Color(0.66, 0.16, 0.03),
			Vector3(x, ly - 0.285, 0.105))
		if here:
			Geo.label(holder, "▲ 当前站", 0.00135, Color(0.78, 0.22, 0.04), Vector3(x, ly + 0.315, 0.105))
	# 两端终点箭头 + 方向
	for sgn in [-1.0, 1.0]:
		var ax: float = sgn * (step * float(n - 1) * 0.5 + 0.52)
		var tri := Geo.cone(holder, 0.0, 0.085, 0.16, Vector3(ax, ly, 0.105), _m_line, 3)
		tri.rotation_degrees = Vector3(0, 0, -90.0 if sgn > 0 else 90.0)
	# 底部信息行
	Geo.label(holder, "首班 06:10    末班 23:20    全程约 12 分钟", 0.00160, Color(0.26, 0.32, 0.40),
		Vector3(0.0, by - 0.70, 0.11))
	Geo.box(holder, Vector3(bw - 0.30, 0.02, 0.02), Vector3(0.0, by - 0.56, 0.11), _m_steel)
	Geo.omni(holder, Vector3(0.0, by + 0.10, 0.9), Color(1.0, 0.97, 0.92), 1.6, 6.0)
	# 碰撞（yaw 为 ±90 时把箱体的 x/z 互换）
	var swap_xz: bool = absf(fmod(yaw, 180.0)) > 45.0
	var csize: Vector3 = Vector3(0.64, 2.60, bw + 0.30) if swap_xz else Vector3(bw + 0.30, 2.60, 0.64)
	_prop_box(csize, pos + Vector3(0.0, 1.30, 0.0))


# ---------------------------------------------------------------- 出入口 / 街面广场
const FLIGHT_RUN := 4.94
const ST_TREAD := FLIGHT_RUN / 14.0
const ST_RISE := 0.15
const LANDING_Y := -2.1
const LANDING_Z0 := 15.34
const LANDING_Z1 := 17.06
const PLAZA_X := 13.5
const PLAZA_Z1 := 35.0


func _build_plaza() -> void:
	## 站前广场：整块街区铺装成站前广场（出入口在正中，四周离马路各留 20m）+ 绿岛 + 座椅 + 隔离柱 + 标识
	var z0: float = CONC_Z1
	# ---- 站前广场基底：整块 40×40 街区（挖掉出入口洞口）
	var sq_x: float = 19.6
	var sq_z0: float = -3.2
	var sq_z1: float = 36.2
	var hole_z0: float = CONC_Z1
	var hole_z1: float = ENTRY_TOP_Z + 0.8
	Geo.box(self, Vector3(sq_x * 2.0, 0.10, hole_z0 - sq_z0),
		Vector3(0.0, 0.012, (sq_z0 + hole_z0) * 0.5), _m_pave)
	Geo.box(self, Vector3(sq_x * 2.0, 0.10, sq_z1 - hole_z1),
		Vector3(0.0, 0.012, (hole_z1 + sq_z1) * 0.5), _m_pave)
	for sd in [-1.0, 1.0]:
		Geo.box(self, Vector3(sq_x - SHAFT_HALF - 0.02, 0.10, hole_z1 - hole_z0),
			Vector3(sd * (sq_x + SHAFT_HALF + 0.02) * 0.5, 0.012, (hole_z0 + hole_z1) * 0.5), _m_pave)
	# 广场外缘花岗岩压边（把站前广场和车行道分开）
	Geo.box(self, Vector3(sq_x * 2.0 + 0.6, 0.16, 0.5), Vector3(0.0, 0.014, sq_z0 - 0.25), _m_pave_edge)
	Geo.box(self, Vector3(sq_x * 2.0 + 0.6, 0.16, 0.5), Vector3(0.0, 0.014, sq_z1 + 0.25), _m_pave_edge)
	for sd in [-1.0, 1.0]:
		Geo.box(self, Vector3(0.5, 0.16, sq_z1 - sq_z0 + 1.0),
			Vector3(sd * (sq_x + 0.25), 0.014, (sq_z0 + sq_z1) * 0.5), _m_pave_edge)
	# 四角行道树 + 沿街隔离柱
	for sd in [-1.0, 1.0]:
		for corner in [Vector3(sd * 16.2, 0.0, sq_z0 + 4.2), Vector3(sd * 16.2, 0.0, sq_z1 - 3.4)]:
			Geo.box(self, Vector3(3.0, 0.46, 3.0), corner + Vector3(0.0, 0.18, 0.0), _m_planter)
			Geo.box(self, Vector3(3.14, 0.08, 3.14), corner + Vector3(0.0, 0.42, 0.0), _m_pave_edge)
			Geo.box(self, Vector3(2.72, 0.06, 2.72), corner + Vector3(0.0, 0.40, 0.0), _m_soil)
			Geo.cylinder(self, 0.15, 2.8, corner + Vector3(0.0, 1.86, 0.0), _m_bark, Vector3.ZERO, 8)
			Geo.sphere(self, 1.25, corner + Vector3(0.0, 3.55, 0.0), _m_leaf, Vector3(1.0, 0.80, 1.0))
			Geo.sphere(self, 0.95, corner + Vector3(0.62, 4.10, 0.36), _m_leaf2, Vector3(1.0, 0.85, 1.0))
			Geo.sphere(self, 0.78, corner + Vector3(-0.58, 4.16, -0.40), _m_leaf2, Vector3(1.0, 0.9, 1.0))
			# 树池挡脚 + 树干碰撞（以前整棵树是纯贴图，能直接穿过去）
			_prop_box(Vector3(2.72, 0.56, 2.72), corner + Vector3(0.0, 0.26, 0.0))
			_prop_box(Vector3(0.36, 2.60, 0.36), corner + Vector3(0.0, 1.70, 0.0))
	for i in 9:
		var bx: float = -16.0 + float(i) * 4.0
		Geo.cylinder(self, 0.075, 0.92, Vector3(bx, 0.46, sq_z0 + 0.9), _m_steel, Vector3.ZERO, 10)
		Geo.cylinder(self, 0.10, 0.06, Vector3(bx, 0.93, sq_z0 + 0.9), _m_line, Vector3.ZERO, 10)
	# 铺装（避开洞口：左右两条 + 北侧整条）
	Geo.box(self, Vector3(PLAZA_X - SHAFT_HALF - 0.1, 0.14,
		PLAZA_Z1 - z0), Vector3(-(PLAZA_X + SHAFT_HALF + 0.1) * 0.5, 0.02,
		(z0 + PLAZA_Z1) * 0.5), _m_pave)
	Geo.box(self, Vector3(PLAZA_X - SHAFT_HALF - 0.1, 0.14,
		PLAZA_Z1 - z0), Vector3((PLAZA_X + SHAFT_HALF + 0.1) * 0.5, 0.02,
		(z0 + PLAZA_Z1) * 0.5), _m_pave)
	Geo.box(self, Vector3(PLAZA_X * 2.0, 0.14, PLAZA_Z1 - ENTRY_TOP_Z),
		Vector3(0.0, 0.02, (ENTRY_TOP_Z + PLAZA_Z1) * 0.5), _m_pave)
	# 广场收边石
	for sx in [-1.0, 1.0]:
		Geo.box(self, Vector3(0.5, 0.16, PLAZA_Z1 - z0),
			Vector3(sx * (PLAZA_X + 0.25), 0.02, (z0 + PLAZA_Z1) * 0.5), _m_pave_edge)
	Geo.box(self, Vector3(PLAZA_X * 2.0 + 1.0, 0.16, 0.5),
		Vector3(0.0, 0.02, PLAZA_Z1 + 0.25), _m_pave_edge)
	# 洞口四周包边（石材压顶）
	for sx in [-1.0, 1.0]:
		Geo.box(self, Vector3(0.55, 0.20, ENTRY_TOP_Z - z0 + 0.4),
			Vector3(sx * (SHAFT_HALF + 0.50), 0.03, (z0 + ENTRY_TOP_Z) * 0.5), _m_pave_edge)
	Geo.box(self, Vector3(SHAFT_HALF * 2.0 + 1.6, 0.20, 0.55),
		Vector3(0.0, 0.03, ENTRY_TOP_Z + 0.35), _m_pave_edge)

	# 绿岛 + 行道树
	var planter_pts := [
		Vector3(-10.2, 0.0, 12.6), Vector3(10.2, 0.0, 12.6),
		Vector3(-11.4, 0.0, 25.4), Vector3(11.4, 0.0, 25.4),
		Vector3(-11.4, 0.0, 32.0), Vector3(11.4, 0.0, 32.0),
	]
	for pp in planter_pts:
		Geo.box(self, Vector3(2.6, 0.52, 2.6), pp + Vector3(0.0, 0.20, 0.0), _m_planter)
		Geo.box(self, Vector3(2.74, 0.10, 2.74), pp + Vector3(0.0, 0.48, 0.0), _m_pave_edge)
		Geo.box(self, Vector3(2.30, 0.06, 2.30), pp + Vector3(0.0, 0.46, 0.0), _m_soil)
		Geo.cylinder(self, 0.13, 2.4, pp + Vector3(0.0, 1.65, 0.0), _m_bark, Vector3.ZERO, 8)
		Geo.sphere(self, 1.05, pp + Vector3(0.0, 3.05, 0.0), _m_leaf, Vector3(1.0, 0.82, 1.0))
		Geo.sphere(self, 0.82, pp + Vector3(0.55, 3.55, 0.30), _m_leaf2, Vector3(1.0, 0.85, 1.0))
		Geo.sphere(self, 0.66, pp + Vector3(-0.50, 3.62, -0.34), _m_leaf2, Vector3(1.0, 0.9, 1.0))
		_prop_box(Vector3(2.40, 0.56, 2.40), pp + Vector3(0.0, 0.26, 0.0))
		_prop_box(Vector3(0.32, 2.30, 0.32), pp + Vector3(0.0, 1.60, 0.0))

	# 座椅（两侧各两张）
	for sx in [-1.0, 1.0]:
		for bz in [18.4, 29.0]:
			_plaza_bench(Vector3(sx * 8.6, 0.0, bz), -sx)

	# 隔离柱
	for i in 7:
		var bz2: float = 23.4 + float(i) * 1.85
		for sx in [-1.0, 1.0]:
			Geo.cylinder(self, 0.075, 0.92, Vector3(sx * 6.35, 0.46, bz2), _m_steel, Vector3.ZERO, 10)
			Geo.cylinder(self, 0.10, 0.06, Vector3(sx * 6.35, 0.93, bz2), _m_line, Vector3.ZERO, 10)

	# 垃圾桶
	for pp in [Vector3(-6.0, 0.0, 29.6), Vector3(6.0, 0.0, 29.6)]:
		Geo.cylinder(self, 0.30, 0.86, pp + Vector3(0.0, 0.43, 0.0), _m_steel, Vector3.ZERO, 12)
		Geo.cylinder(self, 0.32, 0.08, pp + Vector3(0.0, 0.90, 0.0), _m_dark, Vector3.ZERO, 12)

	# 站后广场外缘：v2.1.2 那圈围栏撤掉（用户要的是楼梯口/出入口旁边，不是广场外缘）

	# 站外导向牌
	_totem(Vector3(-7.0, 0.0, 31.2))
	# 地铁 M 标识柱
	_pylon(Vector3(7.0, 0.0, 31.2))


func _slope_band(x: float, ya: float, za: float, yb: float, zb: float,
		h: float, thickness: float, y_off: float, material: Material) -> void:
	## 沿梯段坡度方向的墙面饰带（踢脚 / 色带）
	var dz: float = zb - za
	var dy: float = yb - ya
	var ln: float = sqrt(dz * dz + dy * dy)
	var band := Geo.box(self, Vector3(thickness, h, ln),
		Vector3(x, (ya + yb) * 0.5 + y_off, (za + zb) * 0.5), material)
	band.rotation.x = -atan2(dy, dz)


func _steel_rail(a: Vector3, b: Vector3, h := 1.02) -> void:
	## 沿 x 或 z 方向的一段钢管护栏（双横杆 + 立柱 + 碰撞），a/b 取地面位置
	var d: Vector3 = b - a
	var ln: float = d.length()
	if ln < 0.30:
		return
	var along_x: bool = absf(d.x) > absf(d.z)
	var mid: Vector3 = (a + b) * 0.5
	var bar: Vector3 = Vector3(ln, 0.055, 0.055) if along_x else Vector3(0.055, 0.055, ln)
	var post: Vector3 = Vector3(0.075, h, 0.075)
	for y in [h - 0.06, 0.52]:
		Geo.box(self, bar, Vector3(mid.x, y, mid.z), _m_steel)
	var n: int = maxi(1, int(round(ln / 1.05)))
	for i in n + 1:
		var p: Vector3 = a + d * (float(i) / float(n))
		Geo.box(self, post, Vector3(p.x, h * 0.5, p.z), _m_steel)
		Geo.box(self, Vector3(0.13, 0.04, 0.13), Vector3(p.x, 0.02, p.z), _m_pave_edge)
	# 碰撞：整段一封，别从栏杆缝里挤过去
	var size: Vector3 = Vector3(ln, h + 0.06, 0.16) if along_x else Vector3(0.16, h + 0.06, ln)
	_prop_box(size, Vector3(mid.x, (h + 0.06) * 0.5, mid.z))


func _plaza_railing(x0: float, x1: float, z: float) -> void:
	## 沿 x 方向的一段人行护栏：立柱 + 双横杆 + 碰撞（留缺口由调用方决定）
	var ln: float = x1 - x0
	if ln < 0.4:
		return
	var cx: float = (x0 + x1) * 0.5
	var h := 1.02
	for y in [h - 0.06, 0.52]:
		Geo.box(self, Vector3(ln, 0.055, 0.055), Vector3(cx, y, z), _m_steel)
	var n: int = maxi(1, int(round(ln / 1.85)))
	for i in n + 1:
		var px: float = x0 + ln * float(i) / float(n)
		Geo.box(self, Vector3(0.075, h, 0.075), Vector3(px, h * 0.5, z), _m_steel)
		Geo.box(self, Vector3(0.14, 0.04, 0.14), Vector3(px, 0.02, z), _m_pave_edge)
	_prop_box(Vector3(ln, 1.06, 0.16), Vector3(cx, 0.53, z))


func _plaza_railing_side(x: float, z0: float, z1: float) -> void:
	## 沿 z 方向的一段（广场两侧临街）
	var ln: float = z1 - z0
	if ln < 0.4:
		return
	var cz: float = (z0 + z1) * 0.5
	var h := 1.02
	for y in [h - 0.06, 0.52]:
		Geo.box(self, Vector3(0.055, 0.055, ln), Vector3(x, y, cz), _m_steel)
	var n: int = maxi(1, int(round(ln / 1.85)))
	for i in n + 1:
		var pz: float = z0 + ln * float(i) / float(n)
		Geo.box(self, Vector3(0.075, h, 0.075), Vector3(x, h * 0.5, pz), _m_steel)
		Geo.box(self, Vector3(0.14, 0.04, 0.14), Vector3(x, 0.02, pz), _m_pave_edge)
	_prop_box(Vector3(0.16, 1.06, ln), Vector3(x, 0.53, cz))


func _plaza_bench(base: Vector3, face: float) -> void:
	## face=+1 朝 +x，face=-1 朝 -x
	var holder := Node3D.new()
	holder.position = base
	holder.rotation_degrees.y = 0.0 if face > 0.0 else 180.0
	add_child(holder)
	Geo.box(holder, Vector3(1.90, 0.09, 0.46), Vector3(0.0, 0.46, 0.0), _m_wood)
	for sx in [-0.72, 0.72]:
		Geo.box(holder, Vector3(0.09, 0.42, 0.42), Vector3(sx, 0.21, 0.0), _m_steel)
	Geo.box(holder, Vector3(1.90, 0.10, 0.10), Vector3(0.0, 0.62, -0.20), _m_wood)
	Geo.box(holder, Vector3(1.90, 0.42, 0.07), Vector3(0.0, 0.80, -0.22), _m_wood)
	for sx in [-0.72, 0.72]:
		Geo.box(holder, Vector3(0.07, 0.46, 0.07), Vector3(sx, 0.68, -0.21), _m_steel)
	# 坐板 + 靠背碰撞（holder 可能转了 180°，靠背偏移跟着 face 翻）
	_prop_box(Vector3(1.94, 0.52, 0.52), base + Vector3(0.0, 0.26, 0.0))
	_prop_box(Vector3(1.94, 0.92, 0.12), base + Vector3(0.0, 0.46, -0.22 * face))


func _totem(base: Vector3) -> void:
	## 站外导向牌：立柱 + 双面牌面（站名 / 线路 / 首末班 / 下一班）
	Geo.box(self, Vector3(0.26, 3.30, 0.26), base + Vector3(0.0, 1.65, 0.0), _m_dark)
	Geo.box(self, Vector3(0.90, 0.16, 0.90), base + Vector3(0.0, 0.08, 0.0), _m_pave_edge)
	var panel_y: float = 2.35
	for sgn in [1.0, -1.0]:
		Geo.box(self, Vector3(1.40, 2.10, 0.06), base + Vector3(0.0, panel_y, sgn * 0.17), _m_sign)
		Geo.box(self, Vector3(1.44, 0.13, 0.08), base + Vector3(0.0, panel_y + 1.06, sgn * 0.17), _m_line)
		var yz: float = base.z + sgn * 0.21
		var yaw: float = 0.0 if sgn > 0.0 else 180.0
		Geo.label(self, "METRO  地铁", 0.0042, Color(1, 1, 1), Vector3(base.x, panel_y + 0.78, yz), Vector3(0.0, yaw, 0.0))
		Geo.label(self, station_name + "站", 0.0072, Color(1, 1, 1), Vector3(base.x, panel_y + 0.34, yz), Vector3(0.0, yaw, 0.0))
		Geo.label(self, "1 号线  Line 1", 0.0036, Color(0.62, 0.90, 0.96), Vector3(base.x, panel_y - 0.06, yz), Vector3(0.0, yaw, 0.0))
		Geo.label(self, "首班 06:10   末班 23:20", 0.0026, Color(0.86, 0.90, 0.94), Vector3(base.x, panel_y - 0.42, yz), Vector3(0.0, yaw, 0.0))
		Geo.label(self, "↓ 站厅 / 站台", 0.0032, Color(1, 1, 1), Vector3(base.x, panel_y - 0.80, yz), Vector3(0.0, yaw, 0.0))


func _pylon(base: Vector3) -> void:
	## 地铁 M 灯箱柱
	Geo.box(self, Vector3(0.36, 4.30, 0.36), base + Vector3(0.0, 2.15, 0.0), _m_dark)
	Geo.box(self, Vector3(0.64, 0.14, 0.64), base + Vector3(0.0, 0.07, 0.0), _m_steel)
	Geo.box(self, Vector3(1.16, 1.16, 0.36), base + Vector3(0.0, 3.62, 0.0), _m_m_sign)
	Geo.box(self, Vector3(1.22, 0.06, 0.40), base + Vector3(0.0, 4.22, 0.0), _m_steel)
	for sgn in [1.0, -1.0]:
		Geo.label(self, "M", 0.026, Color(1, 1, 1), base + Vector3(0.0, 3.60, sgn * 0.20),
			Vector3(0.0, 0.0 if sgn > 0.0 else 180.0, 0.0))
	Geo.box(self, Vector3(0.66, 1.62, 0.26), base + Vector3(0.0, 2.15, 0.0), _m_sign)
	for sgn in [1.0, -1.0]:
		var yaw: float = 0.0 if sgn > 0.0 else 180.0
		Geo.label(self, "地铁\n" + station_name, 0.0040, Color(1, 1, 1),
			base + Vector3(0.0, 2.22, sgn * 0.15), Vector3(0.0, yaw, 0.0))
		Geo.label(self, "Metro", 0.0028, Color(0.70, 0.88, 0.94),
			base + Vector3(0.0, 1.72, sgn * 0.15), Vector3(0.0, yaw, 0.0))


func _build_entrance() -> void:
	var body := Geo.solid(self, "EntranceBody", 1)
	var W: float = SHAFT_HALF * 2.0 - 0.30
	# ---- 梯段：14 级 → 休息平台 → 14 级
	var step_h := 0.62
	for i in 14:
		var top: float = -float(i + 1) * ST_RISE
		var cz: float = ENTRY_TOP_Z - (float(i) + 0.5) * ST_TREAD
		Geo.slab(self, body, Vector3(W, step_h, ST_TREAD + 0.04), Vector3(0.0, top - step_h * 0.5, cz), _m_step)
		# 踢面：一级一道暗缝，否则浅色踏步连成一片，整段楼梯看起来像斜坡
		Geo.box(self, Vector3(W - 0.02, ST_RISE + 0.012, 0.028),
			Vector3(0.0, top + ST_RISE * 0.5, cz + ST_TREAD * 0.5 - 0.014), _m_riser)
		Geo.box(self, Vector3(W, 0.016, 0.07), Vector3(0.0, top + 0.008, cz - ST_TREAD * 0.5 + 0.035), _m_nosing)
	for i in 14:
		var top: float = LANDING_Y - float(i + 1) * ST_RISE
		var cz: float = LANDING_Z0 - (float(i) + 0.5) * ST_TREAD
		Geo.slab(self, body, Vector3(W, step_h, ST_TREAD + 0.04), Vector3(0.0, top - step_h * 0.5, cz), _m_step)
		Geo.box(self, Vector3(W - 0.02, ST_RISE + 0.012, 0.028),
			Vector3(0.0, top + ST_RISE * 0.5, cz + ST_TREAD * 0.5 - 0.014), _m_riser)
		Geo.box(self, Vector3(W, 0.016, 0.07), Vector3(0.0, top + 0.008, cz - ST_TREAD * 0.5 + 0.035), _m_nosing)
	# 休息平台
	Geo.slab(self, body, Vector3(W, step_h, LANDING_Z1 - LANDING_Z0),
		Vector3(0.0, LANDING_Y - step_h * 0.5, (LANDING_Z0 + LANDING_Z1) * 0.5), _m_step)
	Geo.box(self, Vector3(W - 0.16, 0.012, 0.30),
		Vector3(0.0, LANDING_Y + 0.01, LANDING_Z0 + 0.60), _m_step_tactile)
	# 顶/平台/底 提示砖（间距 0.30）
	for tz in [ENTRY_TOP_Z - 0.22, LANDING_Z1 - 0.22]:
		Geo.box(self, Vector3(W - 0.20, 0.014, 0.30), Vector3(0.0, 0.009, tz), _m_tactile)
	Geo.box(self, Vector3(W - 0.20, 0.014, 0.30), Vector3(0.0, LANDING_Y + 0.011, LANDING_Z0 + 0.32), _m_tactile)
	Geo.box(self, Vector3(W - 0.20, 0.014, 0.30), Vector3(0.0, CONCOURSE_Y + 0.011, CONC_Z1 - 0.34), _m_tactile)

	# ---- 两侧墙面（洞口内壁）+ 墙裙 + 灯槽
	for side in [-1.0, 1.0]:
		var wx: float = side * (SHAFT_HALF - 0.02)
		# 墙厚 0.16，与踏步边缘齐平；带碰撞，防止从侧面缝隙掉出地图
		Geo.slab(self, body, Vector3(0.16, -CONCOURSE_Y, ENTRY_TOP_Z - CONC_Z1),
			Vector3(wx, CONCOURSE_Y * 0.5, (ENTRY_TOP_Z + CONC_Z1) * 0.5), _m_wall)
		_slope_band(wx - side * 0.055, 0.0, ENTRY_TOP_Z, LANDING_Y, ENTRY_TOP_Z - FLIGHT_RUN, 0.26, 0.05, 0.14, _m_wall_skirt)
		_slope_band(wx - side * 0.055, LANDING_Y, LANDING_Z0, CONCOURSE_Y, CONC_Z1, 0.26, 0.05, 0.14, _m_wall_skirt)
		# 竖向线路色块 + 站名墙字
		Geo.box(self, Vector3(0.045, 2.10, 0.62), Vector3(wx - side * 0.05, -1.55, ENTRY_TOP_Z - 1.10), _m_line)
		Geo.label(self, "1", 0.010, Color(1, 1, 1), Vector3(wx - side * 0.075, -1.35, ENTRY_TOP_Z - 1.10),
			Vector3(0.0, 90.0 * -side, 0.0), 1)
		Geo.label(self, station_name, 0.0075, Color(0.10, 0.16, 0.22), Vector3(wx - side * 0.045, -2.55, ENTRY_TOP_Z - 3.4),
			Vector3(0.0, 90.0 * -side, 0.0))
		Geo.label(self, "Metro Line 1", 0.0030, Color(0.28, 0.36, 0.44), Vector3(wx - side * 0.045, -2.95, ENTRY_TOP_Z - 3.4),
			Vector3(0.0, 90.0 * -side, 0.0))
		# 侧墙扶手（沿坡度）
		for f in 2:
			var y0: float = 0.0 if f == 0 else LANDING_Y
			var za: float = ENTRY_TOP_Z if f == 0 else LANDING_Z0
			var zb: float = ENTRY_TOP_Z - FLIGHT_RUN if f == 0 else CONC_Z1
			var mid_z: float = (za + zb) * 0.5
			var mid_y: float = (y0 + y0 - 2.1) * 0.5 + 0.92
			var ln: float = sqrt(FLIGHT_RUN * FLIGHT_RUN + 2.1 * 2.1)
			var rail := Geo.box(self, Vector3(0.055, 0.055, ln),
				Vector3(wx - side * 0.14, mid_y, mid_z), _m_wood)
			rail.rotation.x = -atan2(2.1, FLIGHT_RUN)
			Geo.box(self, Vector3(0.05, 0.05, 0.05), Vector3(wx - side * 0.14, mid_y + 0.30, mid_z), _m_steel)
		# 墙面竖向灯槽
		for i in 3:
			var lz2: float = ENTRY_TOP_Z - 2.4 - float(i) * 3.4
			Geo.box(self, Vector3(0.04, 2.4, 0.10), Vector3(wx - side * 0.05, -0.6, lz2), _m_strip)
			Geo.omni(self, Vector3(wx - side * 0.45, -0.4, lz2), Color(1.0, 0.94, 0.84), 2.4, 9.0)

	# ---- 街面套环：把地面洞口（±5.0 / z 10.4~22.8）与梯井（±4.4 / z 22.0）之间的空隙补实
	#      之前这里是「悬空带」，走出去就会掉到地图外
	var ring_out: float = 5.00
	var ring_in: float = SHAFT_HALF - 0.02 + 0.08
	var ring_z0: float = CONC_Z1
	var ring_z1: float = 22.80
	var ring_top: float = 0.02
	var ring_h: float = 0.86
	for side in [-1.0, 1.0]:
		var bw: float = ring_out - ring_in
		Geo.slab(self, body, Vector3(bw, ring_h, ring_z1 - ring_z0),
			Vector3(side * (ring_in + bw * 0.5), ring_top - ring_h * 0.5, (ring_z0 + ring_z1) * 0.5), _m_pave)
		# 顶面收边（石材压条，读起来像人行道边缘）
		Geo.box(self, Vector3(bw + 0.04, 0.03, ring_z1 - ring_z0),
			Vector3(side * (ring_in + bw * 0.5), ring_top + 0.005, (ring_z0 + ring_z1) * 0.5), _m_pave_edge)
	# 北端（街面一侧）同样补一块，形成完整的站前平台边沿
	Geo.slab(self, body, Vector3(ring_out * 2.0, ring_h, ring_z1 - ENTRY_TOP_Z),
		Vector3(0.0, ring_top - ring_h * 0.5, (ENTRY_TOP_Z + ring_z1) * 0.5), _m_pave)
	Geo.box(self, Vector3(ring_out * 2.0 + 0.04, 0.03, ring_z1 - ENTRY_TOP_Z),
		Vector3(0.0, ring_top + 0.005, (ENTRY_TOP_Z + ring_z1) * 0.5), _m_pave_edge)
	# 北端踏步前沿（第一级踏步前的踏面，避免 17cm 台阶边缘看起来是黑缝）
	Geo.box(self, Vector3(W, 0.04, 0.22), Vector3(0.0, -0.13, ENTRY_TOP_Z + 0.02), _m_step)

	# ---- 街面护栏（玻璃 + 扶手 + 立柱）
	for side in [-1.0, 1.0]:
		var gx: float = side * (SHAFT_HALF + 0.28)
		var z0: float = CONC_Z1
		var z1: float = ENTRY_TOP_Z
		Geo.box(self, Vector3(0.05, 1.02, z1 - z0), Vector3(gx, 0.53, (z0 + z1) * 0.5), _m_glass_clear)
		Geo.box(self, Vector3(0.10, 0.06, z1 - z0 + 0.10), Vector3(gx, 1.06, (z0 + z1) * 0.5), _m_steel)
		Geo.box(self, Vector3(0.06, 0.10, z1 - z0 + 0.10), Vector3(gx, 0.05, (z0 + z1) * 0.5), _m_steel)
		var n: int = 7
		for i in n + 1:
			var pz: float = z0 + (z1 - z0) * float(i) / float(n)
			Geo.box(self, Vector3(0.07, 1.04, 0.07), Vector3(gx, 0.53, pz), _m_steel)
		# 护栏底部压条
		Geo.box(self, Vector3(0.30, 0.05, z1 - z0 + 0.10), Vector3(gx, 0.14, (z0 + z1) * 0.5), _m_pave_edge)
		_prop_box(Vector3(0.16, 1.20, z1 - z0), Vector3(gx, 0.60, (z0 + z1) * 0.5))
	# ---- 出入口地上部分后部围栏：梯井靠站房那一侧的临空边（z≈CONC_Z1）
	#      这里原来是台阶下面的挡墙露出街面一点点压顶，人能一脚跨过去直接摔进梯井（落差 4m+），
	#      现在沿整个洞口宽度做一道玻璃栏板 + 扶手，两端接到两侧栏板，把洞口围成三面闭合
	var rail_z: float = CONC_Z1 - 0.28
	var rln: float = (SHAFT_HALF + 0.28) * 2.0 + 0.10
	Geo.box(self, Vector3(rln, 1.02, 0.05), Vector3(0.0, 0.53, rail_z), _m_glass_clear)
	Geo.box(self, Vector3(rln + 0.10, 0.06, 0.10), Vector3(0.0, 1.06, rail_z), _m_steel)
	Geo.box(self, Vector3(rln + 0.10, 0.10, 0.06), Vector3(0.0, 0.05, rail_z), _m_steel)
	Geo.box(self, Vector3(rln + 0.20, 0.05, 0.32), Vector3(0.0, 0.14, rail_z), _m_pave_edge)
	for i in 7:
		var px2: float = -rln * 0.5 + rln * float(i) / 6.0
		Geo.box(self, Vector3(0.07, 1.04, 0.07), Vector3(px2, 0.53, rail_z), _m_steel)
	_prop_box(Vector3(rln, 1.20, 0.16), Vector3(0.0, 0.60, rail_z))

	# ---- 雨棚：钢结构 + 玻璃顶 + 灯带 + 门楣
	var cz0: float = ENTRY_TOP_Z - 0.4
	var cz1: float = PLAZA_Z1 - 1.6
	var czc: float = (cz0 + cz1) * 0.5
	var canopy_h := 4.35
	for side in [-1.0, 1.0]:
		for pz2 in [cz0 + 0.5, czc, cz1 - 0.3]:
			Geo.box(self, Vector3(0.26, canopy_h, 0.26), Vector3(side * 6.55, canopy_h * 0.5, pz2), _m_steel)
			_prop_box(Vector3(0.30, canopy_h, 0.30), Vector3(side * 6.55, canopy_h * 0.5, pz2))
			Geo.box(self, Vector3(0.52, 0.10, 0.52), Vector3(side * 6.55, 0.05, pz2), _m_pave_edge)
	var ribs: int = 6
	for i in ribs + 1:
		var rz: float = cz0 + (cz1 - cz0) * float(i) / float(ribs)
		Geo.box(self, Vector3(13.4, 0.22, 0.16), Vector3(0.0, canopy_h, rz), _m_steel)
	Geo.box(self, Vector3(13.4, 0.18, cz1 - cz0), Vector3(0.0, canopy_h + 0.20, czc), _m_glass_clear)
	for side in [-1.0, 1.0]:
		Geo.box(self, Vector3(0.18, 0.30, cz1 - cz0), Vector3(side * 6.6, canopy_h, czc), _m_steel)
	# 顶棚灯带
	for i in 3:
		var lz3: float = cz0 + 1.4 + float(i) * 4.2
		Geo.light_strip(self, Vector3(11.6, 0.06, 0.22), Vector3(0.0, canopy_h - 0.16, lz3))
		Geo.omni(self, Vector3(0.0, canopy_h - 0.9, lz3), Color(1.0, 0.95, 0.86), 1.8, 12.0)
	# 门楣（正面 + 背面）
	Geo.box(self, Vector3(13.4, 0.62, 0.30), Vector3(0.0, canopy_h + 0.52, cz1 + 0.05), _m_sign)
	Geo.box(self, Vector3(13.4, 0.10, 0.34), Vector3(0.0, canopy_h + 0.20, cz1 + 0.05), _m_line)
	for sgn in [1.0, -1.0]:
		var yaw2: float = 0.0 if sgn > 0.0 else 180.0
		Geo.label(self, "METRO · 地铁", 0.0046, Color(0.86, 0.94, 1.0),
			Vector3(-3.9, canopy_h + 0.52, cz1 + 0.05 + sgn * 0.17), Vector3(0.0, yaw2, 0.0), 1)
		Geo.label(self, station_name + "站", 0.0088, Color(1, 1, 1),
			Vector3(2.4, canopy_h + 0.53, cz1 + 0.05 + sgn * 0.17), Vector3(0.0, yaw2, 0.0), 1)
		Geo.label(self, "1 号线", 0.0040, Color(0.62, 0.90, 0.96),
			Vector3(5.2, canopy_h + 0.53, cz1 + 0.05 + sgn * 0.17), Vector3(0.0, yaw2, 0.0), 1)
	# 入口内悬挂导向（挂在雨棚下面：牌位往棚里挪，吊杆接到棚顶玻璃下皮，别再浮空）
	var hg_z: float = ENTRY_TOP_Z + 1.60
	var hg_top: float = canopy_h + 0.11          # 棚顶玻璃下皮 4.46
	var hg_bot: float = 3.50                     # 牌子上沿
	Geo.box(self, Vector3(3.8, 0.80, 0.10), Vector3(0.0, hg_bot - 0.40, hg_z), _m_sign)
	for sgn in [1.0, -1.0]:
		var yaw3: float = 0.0 if sgn > 0.0 else 180.0
		Geo.label(self, "↓ 站厅 · 乘车", 0.0032, Color(1, 1, 1),
			Vector3(0.0, hg_bot - 0.34, hg_z + sgn * 0.07), Vector3(0.0, yaw3, 0.0))
		Geo.label(self, "Concourse / To Trains", 0.0019, Color(0.78, 0.90, 0.96),
			Vector3(0.0, hg_bot - 0.56, hg_z + sgn * 0.07), Vector3(0.0, yaw3, 0.0))
	for sx in [-1.0, 1.0]:
		# 吊杆：从牌上沿一直到棚顶玻璃下皮
		Geo.box(self, Vector3(0.06, hg_top - hg_bot, 0.06),
			Vector3(sx * 1.7, (hg_top + hg_bot) * 0.5, hg_z), _m_steel)
		# 棚顶固定板（看着像吊在棚架上，不再是悬空杆）
		Geo.box(self, Vector3(0.22, 0.06, 0.22), Vector3(sx * 1.7, hg_top - 0.03, hg_z), _m_steel)


# ---------------------------------------------------------------- 运行时
func _process(delta: float) -> void:
	_time += delta
	var total := 6.0 * 3600.0 + 30.0 * 60.0 + _time
	var hh := int(total / 3600.0) % 24
	var mm := int(total / 60.0) % 60
	var txt := "%02d:%02d" % [hh, mm]
	for lb in _clock_labels:
		if lb != null:
			lb.text = txt


func open_gates(open: bool) -> void:
	if open == _gate_open:
		return
	_gate_open = open
	for flap in _gate_flaps:
		var tween := create_tween()
		tween.tween_property(flap, "rotation:y", 1.25 if open else 0.0, 0.28)
	for b in _gate_blockers:
		if b is CollisionShape3D:
			b.disabled = open
