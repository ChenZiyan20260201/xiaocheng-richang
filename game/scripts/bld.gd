extends RefCounted
class_name Bld
## 建筑建模小工具：楼板开洞、楼梯、门窗、电梯门、家具常用件。全部走 Geo 的网格/碰撞缓存。

const T := 0.24        # 常规墙厚
const GLASS_T := 0.06

static var _m: Dictionary = {}


# ---------------------------------------------------------------- 材质
static func m(key: String) -> Material:
	if _m.has(key):
		return _m[key]
	var mat: Material
	match key:
		"conc":
			mat = Geo.mat("b_conc", Color(0.55, 0.55, 0.56), 0.92)
		"conc_dark":
			mat = Geo.mat("b_conc_d", Color(0.34, 0.35, 0.37), 0.95)
		"wall":
			mat = Geo.mat("b_wall", Color(0.80, 0.79, 0.76), 0.9)
		"wall_warm":
			mat = Geo.mat("b_wall_w", Color(0.86, 0.82, 0.75), 0.9)
		"tile":
			mat = Geo.mat("b_tile", Color(0.72, 0.75, 0.76), 0.35, 0.0, Color.BLACK, 0.0, 1.0)
		"tile_warm":
			mat = Geo.mat("b_tile_w", Color(0.70, 0.62, 0.54), 0.5)
		"wood":
			mat = Geo.mat("b_wood", Color(0.52, 0.36, 0.22), 0.75)
		"wood_dark":
			mat = Geo.mat("b_wood_d", Color(0.31, 0.21, 0.14), 0.7)
		"fabric":
			mat = Geo.mat("b_fabric", Color(0.34, 0.36, 0.42), 0.95)
		"fabric_warm":
			mat = Geo.mat("b_fabric_w", Color(0.62, 0.40, 0.30), 0.95)
		"steel":
			mat = Geo.mat("b_steel", Color(0.62, 0.65, 0.68), 0.35, 0.75)
		"dark":
			mat = Geo.mat("b_dark", Color(0.11, 0.12, 0.14), 0.8)
		"glass":
			mat = Geo.glass(Color(0.64, 0.78, 0.85), 0.16)
		"glass_clear":
			mat = Geo.glass(Color(0.80, 0.88, 0.92), 0.10)
		"glass_facade":
			mat = Geo.glass(Color(0.46, 0.58, 0.63), 0.46)
		"white":
			mat = Geo.mat("b_white", Color(0.93, 0.94, 0.95), 0.6)
		"ceiling":
			mat = Geo.mat("b_ceiling", Color(0.97, 0.97, 0.96), 0.98, 0.0, Color(1.0, 0.99, 0.96), 0.36)
		"grass":
			mat = Geo.mat("b_grass", Color(0.30, 0.42, 0.28), 1.0)
		"leaf":
			mat = Geo.mat("b_leaf", Color(0.20, 0.44, 0.24), 0.85)
		"soil":
			mat = Geo.mat("b_soil", Color(0.20, 0.16, 0.12), 0.95)
		"screen":
			mat = Geo.mat("b_screen", Color(0.05, 0.08, 0.12), 0.3, 0.2, Color(0.35, 0.72, 0.85), 1.4)
		"screen_dim":
			mat = Geo.mat("b_screen_d", Color(0.06, 0.07, 0.09), 0.4, 0.1, Color(0.22, 0.40, 0.52), 0.7)
		"lamp":
			mat = Geo.mat("b_lamp", Color(1.0, 0.97, 0.92), 0.3, 0.0, Color(1.0, 0.94, 0.82), 1.6)
		"sign":
			mat = Geo.mat("b_sign", Color(0.08, 0.16, 0.34), 0.5)
		"beacon":
			mat = Geo.mat("b_beacon", Color(0.9, 0.2, 0.2), 0.4, 0.0, Color(1.0, 0.2, 0.15), 2.4)
		"accent":
			mat = Geo.mat("b_accent", Color(0.16, 0.52, 0.48), 0.6)
		_:
			mat = Geo.mat("b_conc", Color(0.55, 0.55, 0.56), 0.92)
	_m[key] = mat
	return mat


# ---------------------------------------------------------------- 基础体块
static func box(parent: Node3D, size: Vector3, pos: Vector3, key: String, name := "") -> MeshInstance3D:
	return Geo.box(parent, size, pos, m(key), name)


static func solid(parent: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, key: String) -> MeshInstance3D:
	return Geo.slab(parent, body, size, pos, m(key))


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, key: String, rot := Vector3.ZERO, seg := 12) -> MeshInstance3D:
	return Geo.cylinder(parent, r, h, pos, m(key), rot, seg)


static func label(parent: Node3D, text: String, pixel: float, pos: Vector3, rot_deg := Vector3.ZERO,
		color := Color(0.96, 0.97, 1.0), outline := 0) -> Label3D:
	return Geo.label(parent, text, pixel, color, pos, rot_deg, outline)


## 楼板开洞：把一块矩形板拆成洞口四周的几块
static func plate_hole(parent: Node3D, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float,
		hx0: float, hx1: float, hz0: float, hz1: float, y: float, thick: float, key: String) -> void:
	var cy: float = y - thick * 0.5
	if hz0 > z0 + 0.01:
		solid(parent, body, Vector3(x1 - x0, thick, hz0 - z0), Vector3((x0 + x1) * 0.5, cy, (z0 + hz0) * 0.5), key)
	if z1 > hz1 + 0.01:
		solid(parent, body, Vector3(x1 - x0, thick, z1 - hz1), Vector3((x0 + x1) * 0.5, cy, (hz1 + z1) * 0.5), key)
	if hx0 > x0 + 0.01:
		solid(parent, body, Vector3(hx0 - x0, thick, hz1 - hz0), Vector3((x0 + hx0) * 0.5, cy, (hz0 + hz1) * 0.5), key)
	if x1 > hx1 + 0.01:
		solid(parent, body, Vector3(x1 - hx1, thick, hz1 - hz0), Vector3((hx1 + x1) * 0.5, cy, (hz0 + hz1) * 0.5), key)


## 楼板多洞：holes 为 [[hx0,hx1,hz0,hz1], ...]，按禁区切成小块
static func plate_holes(parent: Node3D, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float,
		holes: Array, y: float, thick: float, key: String) -> void:
	var zs: Array = [z0, z1]
	for h in holes:
		zs.append(clampf(float(h[2]), z0, z1))
		zs.append(clampf(float(h[3]), z0, z1))
	zs.sort()
	for i in zs.size() - 1:
		var za: float = zs[i]
		var zb: float = zs[i + 1]
		if zb - za < 0.01:
			continue
		var zc: float = (za + zb) * 0.5
		var xs: Array = [x0, x1]
		for h in holes:
			if float(h[2]) < zc and float(h[3]) > zc:
				xs.append(clampf(float(h[0]), x0, x1))
				xs.append(clampf(float(h[1]), x0, x1))
		xs.sort()
		for j in xs.size() - 1:
			var xa: float = xs[j]
			var xb: float = xs[j + 1]
			if xb - xa < 0.01:
				continue
			var xc: float = (xa + xb) * 0.5
			var cut := false
			for h in holes:
				if xc > float(h[0]) and xc < float(h[1]) and zc > float(h[2]) and zc < float(h[3]):
					cut = true
			if cut:
				continue
			solid(parent, body, Vector3(xb - xa, thick, zb - za),
				Vector3((xa + xb) * 0.5, y - thick * 0.5, zc), key)


## 双跑楼梯：核心筒 x0..x0+w / z0..z0+d（d 至少 4.8），每层两跑，各 9 级
## 北端平台 z0..z0+1.2（与楼板同高），梯段 z0+1.2..z0+3.6，中间休息平台 z0+3.6..z0+4.8
static func stairs(parent: Node3D, body: StaticBody3D, origin: Vector3, floors: int, fh: float,
		w: float, d: float, arrival_platform := true) -> void:
	var steps := 9
	var rise: float = fh * 0.5 / float(steps)
	var tread: float = 2.4 / float(steps)
	var half: float = w * 0.5
	var ax0: float = origin.x + half - 0.02
	var ax1: float = origin.x + w - 0.02
	var bx0: float = origin.x + 0.02
	var bx1: float = origin.x + half + 0.02
	var z_a0: float = origin.z + 1.2
	var z_mid0: float = origin.z + 3.6
	# 中间休息平台（每层一个）
	for f in floors:
		var y_mid: float = origin.y + float(f) * fh + fh * 0.5
		solid(parent, body, Vector3(w, 0.16, 1.2), Vector3(origin.x + half, y_mid - 0.08, z_mid0 + 0.6), "conc")
	# 梯段
	for f in floors:
		var y0: float = origin.y + float(f) * fh
		for i in steps:
			var z: float = z_a0 + (float(i) + 0.5) * tread
			solid(parent, body, Vector3(ax1 - ax0, rise, tread),
				Vector3((ax0 + ax1) * 0.5, y0 + (float(i) + 0.5) * rise, z), "conc")
			var zb: float = z_mid0 - (float(i) + 0.5) * tread
			solid(parent, body, Vector3(bx1 - bx0, rise, tread),
				Vector3((bx0 + bx1) * 0.5, y0 + fh * 0.5 + (float(i) + 0.5) * rise, zb), "conc")
	# 每层的北端到达平台：出楼梯间的门就开在这块板上（1F 有底板，从 2F 起做）
	# 楼板本身如果已经把这块铺满（洞口只挖梯段），就别再补一层同高的平台，否则两层顶面共面会闪
	if arrival_platform:
		for f in range(1, floors + 1):
			solid(parent, body, Vector3(w, 0.18, 1.2),
				Vector3(origin.x + half, origin.y + float(f) * fh - 0.09, origin.z + 0.6), "conc")
	# 扶手（斜杆 + 立杆），只做外侧那一侧，省面数
	for f in floors:
		var y0b: float = origin.y + float(f) * fh
		var run: float = z_mid0 - z_a0
		var ang: float = atan2(fh * 0.5, run)
		var rail_a := box(parent, Vector3(0.06, 0.06, sqrt(run * run + (fh * 0.5) * (fh * 0.5))),
			Vector3(ax1 + 0.02, y0b + fh * 0.25 + 0.95, (z_a0 + z_mid0) * 0.5), "steel")
		rail_a.rotation.x = ang
		var rail_b := box(parent, Vector3(0.06, 0.06, sqrt(run * run + (fh * 0.5) * (fh * 0.5))),
			Vector3(bx0 - 0.02, y0b + fh * 0.75 + 0.95, (z_a0 + z_mid0) * 0.5), "steel")
		rail_b.rotation.x = -ang


## 一段外墙：下部矮墙 + 玻璃带 + 上部过梁（沿 x 或 z）
static func wall_band(parent: Node3D, body: StaticBody3D, a: Vector3, b: Vector3, base_y: float,
		sill := 0.9, head := 2.3, top := 3.0, thickness := T, glass_key := "glass_facade") -> void:
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var ln: float = (b - a).length()
	if ln < 0.05:
		return
	var mid: Vector3 = (a + b) * 0.5
	var size := Vector3(ln, 1.0, thickness) if along_x else Vector3(thickness, 1.0, ln)
	var p := Vector3(mid.x, 0.0, mid.z)
	# 窗下墙
	solid(parent, body, Vector3(size.x, sill, size.z), Vector3(p.x, base_y + sill * 0.5, p.z), "wall")
	# 玻璃
	box(parent, Vector3(size.x, head - sill, GLASS_T) if along_x else Vector3(GLASS_T, head - sill, size.z),
		Vector3(p.x, base_y + (sill + head) * 0.5, p.z), glass_key)
	# 过梁
	solid(parent, body, Vector3(size.x, top - head, size.z), Vector3(p.x, base_y + (head + top) * 0.5, p.z), "wall")
	# 竖梃：玻璃带每 2.4 米一根，立面不塌成一条长玻璃
	var n: int = maxi(1, int(ln / 2.4))
	for i in range(1, n + 1):
		var q: Vector3 = a.lerp(b, float(i) / float(n + 1))
		if along_x:
			box(parent, Vector3(0.09, head - sill, thickness * 1.35), Vector3(q.x, base_y + (sill + head) * 0.5, q.z), "steel")
		else:
			box(parent, Vector3(thickness * 1.35, head - sill, 0.09), Vector3(q.x, base_y + (sill + head) * 0.5, q.z), "steel")


## 门洞墙：墙上开一个门洞（along x 或 z），返回门洞中心
static func door_wall(parent: Node3D, body: StaticBody3D, a: Vector3, b: Vector3, base_y: float,
		top: float, door_w: float, door_h: float, at := 0.5, thickness := T) -> void:
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var ln: float = (b - a).length()
	if ln < door_w + 0.2:
		return
	var dir: Vector3 = (b - a) / ln
	var c: Vector3 = a + dir * (ln * at)
	var left_len: float = ln * at - door_w * 0.5
	var right_len: float = ln * (1.0 - at) - door_w * 0.5
	var mid_y: float = base_y + top * 0.5
	if along_x:
		if left_len > 0.02:
			solid(parent, body, Vector3(left_len, top, thickness),
				Vector3(a.x + left_len * 0.5, mid_y, c.z), "wall")
		if right_len > 0.02:
			solid(parent, body, Vector3(right_len, top, thickness),
				Vector3(b.x - right_len * 0.5, mid_y, c.z), "wall")
		solid(parent, body, Vector3(door_w, top - door_h, thickness),
			Vector3(c.x, base_y + door_h + (top - door_h) * 0.5, c.z), "wall")
	else:
		if left_len > 0.02:
			solid(parent, body, Vector3(thickness, top, left_len),
				Vector3(c.x, mid_y, a.z + left_len * 0.5), "wall")
		if right_len > 0.02:
			solid(parent, body, Vector3(thickness, top, right_len),
				Vector3(c.x, mid_y, b.z - right_len * 0.5), "wall")
		solid(parent, body, Vector3(thickness, top - door_h, door_w),
			Vector3(c.x, base_y + door_h + (top - door_h) * 0.5, c.z), "wall")


## 电梯门（两扇推拉 + 门套 + 呼叫按钮），面朝 +z；返回门洞中心
static func elevator_door(parent: Node3D, cx: float, floor_y: float, z: float, w := 2.2, h := 2.3,
		detailed := true) -> Vector3:
	# 门套
	box(parent, Vector3(w + 0.5, 0.18, 0.70), Vector3(cx, floor_y + h + 0.09, z), "steel")
	for sx in [-1.0, 1.0]:
		box(parent, Vector3(0.25, h, 0.70), Vector3(cx + sx * (w * 0.5 + 0.12), floor_y + h * 0.5, z), "steel")
		# 门扇
		box(parent, Vector3(w * 0.5 - 0.03, h - 0.06, 0.10),
			Vector3(cx + sx * (w * 0.25), floor_y + (h - 0.06) * 0.5 + 0.03, z + 0.22), "steel")
	# 楼层显示条
	box(parent, Vector3(0.9, 0.22, 0.06), Vector3(cx, floor_y + h + 0.40, z + 0.36), "dark")
	# 呼叫按钮柱（右侧）
	if detailed:
		box(parent, Vector3(0.14, 1.05, 0.10), Vector3(cx + w * 0.5 + 0.85, floor_y + 0.52, z + 0.30), "steel")
		box(parent, Vector3(0.10, 0.10, 0.04), Vector3(cx + w * 0.5 + 0.85, floor_y + 0.94, z + 0.36), "sign")
	return Vector3(cx, floor_y, z + 1.05)


## 电梯门框 + 门楣楼层显示 + 呼叫柱（不含门扇；门扇由 Lift 建，好做开合动画）
static func elevator_frame(parent: Node3D, cx: float, floor_y: float, z: float, w := 2.2, h := 2.3) -> Vector3:
	box(parent, Vector3(w + 0.5, 0.18, 0.70), Vector3(cx, floor_y + h + 0.09, z), "steel")
	for sx in [-1.0, 1.0]:
		box(parent, Vector3(0.25, h, 0.70), Vector3(cx + sx * (w * 0.5 + 0.12), floor_y + h * 0.5, z), "steel")
	box(parent, Vector3(0.9, 0.22, 0.06), Vector3(cx, floor_y + h + 0.40, z + 0.36), "dark")
	# 呼叫柱（右侧）
	box(parent, Vector3(0.14, 1.05, 0.10), Vector3(cx + w * 0.5 + 0.85, floor_y + 0.52, z + 0.30), "steel")
	box(parent, Vector3(0.10, 0.10, 0.04), Vector3(cx + w * 0.5 + 0.85, floor_y + 0.94, z + 0.36), "sign")
	return Vector3(cx, floor_y, z + 1.05)


## 盆栽
static func plant(parent: Node3D, pos: Vector3, scale := 1.0) -> void:
	cyl(parent, 0.26 * scale, 0.42 * scale, pos + Vector3(0, 0.21 * scale, 0), "white", Vector3.ZERO, 12)
	var g := Geo.sphere(parent, 0.42 * scale, pos + Vector3(0, 0.78 * scale, 0), m("leaf"), Vector3(1, 0.9, 1))
	g.scale = Vector3(1.0, 0.85, 1.0) * scale
	Geo.sphere(parent, 0.30 * scale, pos + Vector3(0.18 * scale, 1.05 * scale, 0.12 * scale), m("leaf"), Vector3(1, 0.9, 1))


## 一把办公椅 / 座椅（面朝 +z）
static func chair(parent: Node3D, pos: Vector3, key := "dark", yaw_deg := 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	box(holder, Vector3(0.46, 0.08, 0.46), Vector3(0, 0.44, 0), key)
	box(holder, Vector3(0.46, 0.52, 0.08), Vector3(0, 0.72, -0.20), key)
	for sx in [-0.19, 0.19]:
		box(holder, Vector3(0.05, 0.42, 0.05), Vector3(sx, 0.21, 0.18), "steel")


## 桌子（台面 + 四条腿），面朝任意
static func desk(parent: Node3D, pos: Vector3, size: Vector3, top_key := "wood", thick := 0.06) -> void:
	box(parent, Vector3(size.x, thick, size.z), pos + Vector3(0, size.y, 0), top_key)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(parent, Vector3(0.06, size.y, 0.06),
				pos + Vector3(sx * (size.x * 0.5 - 0.08), size.y * 0.5, sz * (size.z * 0.5 - 0.08)), "steel")


## 显示器（含支架），面朝 +z
static func monitor(parent: Node3D, pos: Vector3, w := 0.62, h := 0.36, screen_key := "screen") -> void:
	box(parent, Vector3(0.10, 0.16, 0.06), pos + Vector3(0, 0.08, 0), "dark")
	box(parent, Vector3(w, h, 0.04), pos + Vector3(0, 0.16 + h * 0.5, 0.02), "dark")
	box(parent, Vector3(w - 0.05, h - 0.05, 0.02), pos + Vector3(0, 0.16 + h * 0.5, 0.05), screen_key)


## 电脑主机 + 显示器 + 键盘（摆在桌面上，pos 为桌面上表面）
static func computer(parent: Node3D, pos: Vector3, yaw_deg := 0.0) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	box(holder, Vector3(0.20, 0.44, 0.42), Vector3(-0.52, 0.22, -0.06), "dark")   # 主机
	box(holder, Vector3(0.16, 0.02, 0.34), Vector3(-0.52, 0.45, -0.06), "screen_dim")
	monitor(holder, Vector3(0, 0.0, -0.10), 0.66, 0.40, "screen")
	box(holder, Vector3(0.44, 0.02, 0.16), Vector3(0, 0.01, 0.18), "white")       # 键盘
	box(holder, Vector3(0.09, 0.02, 0.14), Vector3(0.34, 0.01, 0.20), "white")    # 鼠标垫
