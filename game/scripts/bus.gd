extends Node3D
class_name CityBus
## 环线公交：程序化建模（车身由圆角型材挤出、玻璃、车轮、车厢内饰）+ 沿线行驶与靠站开门。

const CRUISE_SPEED := 8.4
const ACCEL := 1.8
const BRAKE := 2.2
const DWELL_SECONDS := 4.5
const YAW_RATE := 1.05          # 最大转向角速度（rad/s），避免转弯一顿一顿
const CORNER_SPEED := 4.4       # 弯道限速
const WHEEL_RADIUS := 0.52

const BODY_HW := 1.25
const BODY_BOTTOM := 0.62
const BODY_TOP := 3.16
const BODY_FRONT := -5.7
const BODY_BACK := 5.7
const FLOOR_Y := 0.96
const WIN_BOTTOM := 1.62
const WIN_TOP := 2.64

var route: BusRoute
var state := "drive"          # drive / dwell
var speed := 0.0
var arc_position := 0.0
var next_stop := 0
var dwell_timer := 0.0
var line_name := "3 路 · 环城线"

var seat: Node3D
var seat_cam: Camera3D
var _hull: StaticBody3D
var _body: Node3D
var _wheels: Array[Node3D] = []
const DOOR_SILL := 0.98  # 门洞下沿（地板面）
const DOOR_SPANS := [[-5.27, -4.17], [0.71, 2.00]]
const DOOR_Z := [-4.72, 1.35]  # 前门 / 后门中心（车身坐标）

var _doors: Array[Node3D] = []
var _door_angle := 0.0
var _door_target := 0.0
var _next_stop_label: Label3D
var _destination_label: Label3D
var _wheel_spin := 0.0
var _yaw_ready := false
var _target_yaw := 0.0

static var _mat_cache: Dictionary = {}


func setup(bus_route: BusRoute, start_arc: float, line_text: String = "3 路 · 环城线") -> void:
	route = bus_route
	arc_position = start_arc
	line_name = line_text
	if _body == null:
		_build_model()
	_place(0.0)


func _material(key: String, color: Color, roughness: float, metallic: float = 0.0,
		emission: Color = Color.BLACK, emission_energy: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var cache_key := "%s|%s|%.2f|%.2f|%s|%.2f|%.2f" % [key, color.to_html(), roughness, metallic,
		emission.to_html(), emission_energy, alpha]
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat_cache[cache_key] = mat
	return mat


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO, name: String = "") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	if not name.is_empty():
		inst.name = name
	parent.add_child(inst)
	return inst


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO, sides: int = 20) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


static func _taper(z: float) -> float:
	if z <= BODY_FRONT + 0.01:
		return 0.93
	if z >= BODY_BACK - 0.01:
		return 0.93
	return 1.0


static func _in_door_span(z: float) -> bool:
	for span in DOOR_SPANS:
		if z > float(span[0]) - 0.06 and z < float(span[1]) + 0.06:
			return true
	return false


func _add_collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	parent.add_child(shape)


func set_hull_collision(enabled: bool) -> void:
	if _hull == null:
		return
	# 立即生效：用 set_deferred 会晚一帧，上车那一帧外壳还在，
	# 角色会被实心车身挤出去（表现为刚上车就被弹到车外/掉出世界）
	for c in _hull.get_children():
		if c is CollisionShape3D:
			c.disabled = not enabled


func cabin_entry_local() -> Vector3:
	# 前门内侧的登车平台（右侧让开车门、投币箱与座椅），y 是脚底位置
	return Vector3(0.05, FLOOR_Y + 0.06, -3.02)


func body_transform() -> Transform3D:
	## 车身（含内饰、碰撞）的世界变换，用来把玩家“粘”在车上
	if _body == null:
		return global_transform
	return _body.global_transform


func _build_model() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	var paint := _material("paint", Color(0.88, 0.89, 0.90), 0.32, 0.15)
	var accent := _material("accent", Color(0.11, 0.55, 0.49), 0.38, 0.2)
	var trim := _material("trim", Color(0.07, 0.08, 0.09), 0.55)
	var glass := _material("glass", Color(0.30, 0.45, 0.52), 0.05, 0.1,
		Color.BLACK, 0.0, 0.16)
	var seat_mat := _material("seat", Color(0.15, 0.19, 0.25), 0.85)
	var seat_accent := _material("seat_accent", Color(0.16, 0.42, 0.39), 0.8)
	var floor_mat := _material("floor", Color(0.17, 0.18, 0.20), 0.9)
	var panel_mat := _material("panel", Color(0.72, 0.74, 0.77), 0.6)
	var light_mat := _material("interior_light", Color(0.95, 0.95, 0.9), 0.4, 0.0,
		Color(1.0, 0.96, 0.88), 2.2)
	var head_mat := _material("headlight", Color(1.0, 0.96, 0.86), 0.2, 0.0,
		Color(1.0, 0.95, 0.82), 3.0)
	var tail_mat := _material("taillight", Color(0.7, 0.08, 0.06), 0.3, 0.0,
		Color(1.0, 0.15, 0.1), 2.4)
	var tire_mat := _material("tire", Color(0.045, 0.045, 0.05), 0.95)
	var rim_mat := _material("rim", Color(0.62, 0.64, 0.67), 0.3, 0.85)
	var chrome := _material("chrome", Color(0.8, 0.82, 0.85), 0.2, 0.95)

	# 车身：裙板 + 中段（在车门处真正断开）+ 上段，中间留出窗带
	var seam_z := [-5.70, -5.27, -4.17, 0.71, 2.00, 5.70]  # 车门洞前后的断开位置（右侧）
	var skirt := MeshInstance3D.new()
	skirt.mesh = _build_shell_mesh(BODY_BOTTOM, DOOR_SILL, 0.08, 0.10)
	skirt.material_override = paint
	skirt.name = "ShellSkirt"
	_body.add_child(skirt)

	for seg in range(0, seam_z.size(), 2):
		var z0: float = seam_z[seg]
		var z1: float = seam_z[seg + 1]
		var part := MeshInstance3D.new()
		part.mesh = _build_shell_mesh(DOOR_SILL, WIN_BOTTOM, 0.06, 0.08,
			[{"z": z0, "s": _taper(z0)}, {"z": z1, "s": _taper(z1)}])
		part.material_override = paint
		part.name = "ShellMid%d" % seg
		_body.add_child(part)

	var shell_up := MeshInstance3D.new()
	shell_up.mesh = _build_shell_mesh(WIN_TOP, BODY_TOP, 0.30, 0.06)
	shell_up.material_override = paint
	shell_up.name = "ShellUpper"
	_body.add_child(shell_up)

	# 左侧补板：门洞只开在右侧，左侧用同色板把断口封住
	for span in DOOR_SPANS:
		var p0: float = span[0]
		var p1: float = span[1]
		_add_box(_body, Vector3(0.04, WIN_BOTTOM - DOOR_SILL + 0.06, p1 - p0 + 0.02),
			Vector3(-(BODY_HW - 0.02), (DOOR_SILL + WIN_BOTTOM) * 0.5, (p0 + p1) * 0.5), paint)

	# 腰线、裙边（车门处断开）
	for side: float in [-1.0, 1.0]:
		for seg in range(0, seam_z.size(), 2):
			var z0: float = seam_z[seg]
			var z1: float = seam_z[seg + 1]
			_add_box(_body, Vector3(0.02, 0.30, z1 - z0), Vector3(side * (BODY_HW + 0.005), 1.18, (z0 + z1) * 0.5), accent)
		_add_box(_body, Vector3(0.02, 0.12, 10.8), Vector3(side * (BODY_HW + 0.004), 2.62, 0.0), accent)

	# 侧窗玻璃与窗柱（玻璃按车门洞分成两段）
	for side: float in [-1.0, 1.0]:
		for span in [[-3.95, 0.71], [2.00, 4.65]]:
			var g0: float = span[0]
			var g1: float = span[1]
			_add_box(_body, Vector3(0.03, WIN_TOP - WIN_BOTTOM + 0.02, g1 - g0),
				Vector3(side * (BODY_HW + 0.006), (WIN_BOTTOM + WIN_TOP) * 0.5, (g0 + g1) * 0.5), glass)
		for i in 9:
			var z := -3.9 + i * 1.07
			if _in_door_span(z):
				continue
			_add_box(_body, Vector3(0.07, WIN_TOP - WIN_BOTTOM + 0.10, 0.07), Vector3(side * (BODY_HW + 0.01), (WIN_BOTTOM + WIN_TOP) * 0.5, z), trim)
		_add_box(_body, Vector3(0.06, 1.1, 0.30), Vector3(side * (BODY_HW + 0.01), 2.16, 4.6), trim)
		_add_box(_body, Vector3(0.06, 1.1, 0.30), Vector3(side * (BODY_HW + 0.01), 2.16, -4.1), trim)

	# 前后风挡
	_add_box(_body, Vector3(2.26, 1.20, 0.04), Vector3(0.0, 2.20, BODY_FRONT - 0.03), glass,
		Vector3(-5.0, 0.0, 0.0), "Windshield")
	_add_box(_body, Vector3(2.18, 0.96, 0.04), Vector3(0.0, 2.18, BODY_BACK + 0.03), glass,
		Vector3(5.0, 0.0, 0.0), "RearGlass")

	# 前后保险杠、灯具、后视镜
	_add_box(_body, Vector3(2.44, 0.34, 0.30), Vector3(0.0, 0.74, BODY_FRONT + 0.02), trim)
	_add_box(_body, Vector3(2.44, 0.34, 0.30), Vector3(0.0, 0.74, BODY_BACK - 0.02), trim)
	for side: float in [-1.0, 1.0]:
		_add_cylinder(_body, 0.17, 0.08, Vector3(side * 0.82, 1.12, BODY_FRONT + 0.03), head_mat,
			Vector3(90.0, 0.0, 0.0), 18)
		_add_box(_body, Vector3(0.34, 0.16, 0.06), Vector3(side * 0.86, 1.30, BODY_BACK - 0.01), tail_mat)
		# 后视镜
		_add_box(_body, Vector3(0.06, 0.05, 0.42), Vector3(side * (BODY_HW + 0.22), 2.32, BODY_FRONT + 0.32), trim)
		_add_box(_body, Vector3(0.06, 0.26, 0.5), Vector3(side * (BODY_HW + 0.44), 2.24, BODY_FRONT + 0.18), trim)
		_add_box(_body, Vector3(0.02, 0.20, 0.44), Vector3(side * (BODY_HW + 0.47), 2.24, BODY_FRONT + 0.18), chrome)

	# 车牌、车顶设备
	_add_box(_body, Vector3(0.52, 0.16, 0.04), Vector3(0.0, 0.72, BODY_FRONT - 0.14), chrome)
	_add_box(_body, Vector3(1.5, 0.24, 2.4), Vector3(0.0, BODY_TOP + 0.08, 0.6), paint)
	_add_box(_body, Vector3(0.72, 0.08, 0.72), Vector3(0.0, BODY_TOP + 0.05, -2.4), trim)

	# 前路牌（发光字）
	_add_box(_body, Vector3(1.9, 0.34, 0.05), Vector3(0.0, 2.90, BODY_FRONT - 0.01), trim)
	_destination_label = _make_label(_body, line_name, 0.0020, Color(1.0, 0.78, 0.32),
		Vector3(0.0, 2.90, BODY_FRONT - 0.05), Vector3(0.0, 180.0, 0.0))

	# 车门（右侧，前后各一）：门洞开在车身表面，门板外挂，开门不穿模
	var concrete := _material("step", Color(0.42, 0.44, 0.46), 0.85)
	for door in [
		{"z": -4.72, "w": 1.05},
		{"z": 1.35, "w": 1.25},
	]:
		var half: float = door["w"] * 0.5
		var dz: float = door["z"]
		# 门洞包边（洞口是真开着的，能看见车厢内部）
		_add_box(_body, Vector3(0.10, 0.10, door["w"] + 0.12), Vector3(BODY_HW, 2.58, dz), trim)
		_add_box(_body, Vector3(0.10, 0.10, door["w"] + 0.12), Vector3(BODY_HW, DOOR_SILL - 0.02, dz), trim)
		_add_box(_body, Vector3(0.10, 1.62, 0.08), Vector3(BODY_HW, 1.77, dz - half - 0.03), trim)
		_add_box(_body, Vector3(0.10, 1.62, 0.08), Vector3(BODY_HW, 1.77, dz + half + 0.03), trim)
		# 登车门台（车外踏板）
		_add_box(_body, Vector3(0.40, 0.06, door["w"] - 0.06), Vector3(BODY_HW + 0.19, 0.68, dz), concrete)
		# 外挂门板
		var pivot := Node3D.new()
		pivot.position = Vector3(BODY_HW + 0.055, 0.68, dz - half)
		pivot.name = "DoorPivot"
		_body.add_child(pivot)
		_add_box(pivot, Vector3(0.05, 1.58, door["w"] - 0.04), Vector3(0.0, 1.11, half), paint)
		_add_box(pivot, Vector3(0.02, 0.86, door["w"] - 0.20), Vector3(0.036, 1.48, half), glass)
		_add_box(pivot, Vector3(0.06, 0.30, door["w"] - 0.04), Vector3(0.0, 0.42, half), accent)
		_add_box(pivot, Vector3(0.07, 0.06, door["w"] - 0.04), Vector3(0.0, 2.52, half), accent)
		_add_box(pivot, Vector3(0.07, 0.05, door["w"] - 0.04), Vector3(0.0, 0.99, half), trim)
		_doors.append(pivot)

	# 车身外壳碰撞（供车外玩家碰到车身；上车后关闭）
	_hull = StaticBody3D.new()
	_hull.name = "HullBody"
	_hull.collision_layer = 2
	_hull.collision_mask = 0
	_body.add_child(_hull)
	_add_collider(_hull, Vector3(2.52, 2.60, 11.30), Vector3(0.0, 1.90, 0.0))

	# 车厢内部碰撞：地板 / 四壁 / 顶，供车内走动
	var cab := StaticBody3D.new()
	cab.name = "CabinBody"
	cab.collision_layer = 2
	cab.collision_mask = 0
	_body.add_child(cab)
	_add_collider(cab, Vector3(2.28, 0.10, 10.6), Vector3(0.0, FLOOR_Y - 0.05, 0.0))
	_add_collider(cab, Vector3(0.10, 2.20, 10.6), Vector3(-1.14, 1.92, 0.0))
	# 右侧墙按门洞断开，门洞位置可以直接走到门口
	for seg in [[-5.30, -5.27], [-4.17, 0.71], [2.00, 5.30]]:
		var z0: float = seg[0]
		var z1: float = seg[1]
		var wall_len: float = z1 - z0
		if wall_len < 0.02:
			continue
		_add_collider(cab, Vector3(0.10, 2.20, wall_len), Vector3(1.14, 1.92, (z0 + z1) * 0.5))
	_add_collider(cab, Vector3(2.28, 2.20, 0.10), Vector3(0.0, 1.92, -4.55))
	_add_collider(cab, Vector3(2.28, 2.20, 0.10), Vector3(0.0, 1.92, 5.10))
	# 座椅的碰撞（按排给薄板，避免把过道堵死）
	for row in 10:
		var rz := -3.0 + row * 0.78
		_add_collider(cab, Vector3(0.56, 0.70, 0.14), Vector3(-0.82, 1.66, rz + 0.27))
		if not _blocks_rear_door(rz):
			_add_collider(cab, Vector3(0.56, 0.70, 0.14), Vector3(0.82, 1.66, rz + 0.27))

	# 车轮：前 2 单轮，后 4 双轮
	for axle in [
		{"z": -3.55, "dual": false},
		{"z": 3.35, "dual": true},
	]:
		for side: float in [-1.0, 1.0]:
			var offsets := [0.0]
			if axle["dual"]:
				offsets = [-0.16, 0.16]
			for extra in offsets:
				var wheel := Node3D.new()
				wheel.position = Vector3(side * (BODY_HW - 0.02 + extra), WHEEL_RADIUS, axle["z"])
				_body.add_child(wheel)
				_add_cylinder(wheel, WHEEL_RADIUS, 0.30, Vector3.ZERO, tire_mat,
					Vector3(0.0, 0.0, 90.0), 24)
				_add_cylinder(wheel, WHEEL_RADIUS * 0.58, 0.32, Vector3.ZERO, rim_mat,
					Vector3(0.0, 0.0, 90.0), 16)
				_wheels.append(wheel)

	# 轮拱：车轮后方的暗色圆形轮罩
	for axle in [
		{"z": -3.55},
		{"z": 3.35},
	]:
		for side: float in [-1.0, 1.0]:
			for extra: float in ([0.0] if axle["z"] > 0.0 else [0.0]):
				_add_cylinder(_body, 0.66, 0.03,
					Vector3(side * (BODY_HW + 0.008), WHEEL_RADIUS, axle["z"]),
					_material("arch", Color(0.22, 0.24, 0.26), 0.7),
					Vector3(0.0, 0.0, 90.0), 24)

	_build_interior(seat_mat, seat_accent, floor_mat, panel_mat, light_mat, trim, glass, chrome)

	# 车门开合
	_door_angle = 0.0


func _build_interior(seat_mat: Material, seat_accent: Material, floor_mat: Material,
		panel_mat: Material, light_mat: Material, trim: Material, glass: Material,
		chrome: Material) -> void:
	var interior := Node3D.new()
	interior.name = "Interior"
	_body.add_child(interior)

	_add_box(interior, Vector3(2.34, 0.08, 10.8), Vector3(0.0, FLOOR_Y - 0.04, 0.0), floor_mat)
	_add_box(interior, Vector3(2.36, 0.06, 10.8), Vector3(0.0, 2.90, 0.0), panel_mat)
	for side: float in [-1.0, 1.0]:
		# 窗下墙板 + 窗上沿（中间留出玻璃窗带）
		_add_box(interior, Vector3(0.09, 0.84, 10.8), Vector3(side * 1.16, 1.38, 0.0), panel_mat)
		_add_box(interior, Vector3(0.09, 0.40, 10.8), Vector3(side * 1.16, 2.70, 0.0), panel_mat)
		# 窗台压条
		_add_box(interior, Vector3(0.10, 0.05, 10.8), Vector3(side * 1.15, 1.82, 0.0), trim)
		# 顶部灯带
		_add_box(interior, Vector3(0.18, 0.04, 9.4), Vector3(side * 0.62, 2.88, 0.2), light_mat)
		# 行李架（带支架）
		var rack := _material("rack", Color(0.34, 0.37, 0.40), 0.45, 0.3)
		_add_box(interior, Vector3(0.36, 0.05, 9.0), Vector3(side * 1.00, 2.56, 0.2), rack)
		_add_box(interior, Vector3(0.05, 0.22, 9.0), Vector3(side * 0.83, 2.48, 0.2), rack)
		for z: float in [-3.0, -1.0, 1.0, 3.0]:
			_add_box(interior, Vector3(0.05, 0.20, 0.05), Vector3(side * 1.12, 2.40, z), rack)

	# 过道地贴
	_add_box(interior, Vector3(0.30, 0.012, 10.2), Vector3(0.0, FLOOR_Y + 0.005, 0.0),
		_material("aisle", Color(0.12, 0.34, 0.32), 0.85))

	# 座椅：左右各 10 排（后门右侧两排让开，门洞前后不摆椅子）
	for row in 10:
		var z := -3.0 + row * 0.78
		for side: float in [-1.0, 1.0]:
			if side > 0.0 and _blocks_rear_door(z):
				continue
			var x := side * 0.82
			_add_box(interior, Vector3(0.52, 0.12, 0.48), Vector3(x, 1.36, z), seat_mat)
			_add_box(interior, Vector3(0.52, 0.60, 0.10), Vector3(x, 1.68, z + 0.27), seat_mat,
				Vector3(-8.0, 0.0, 0.0))
			_add_box(interior, Vector3(0.34, 0.16, 0.09), Vector3(x, 2.02, z + 0.30), seat_accent,
				Vector3(-8.0, 0.0, 0.0))
			_add_box(interior, Vector3(0.44, 0.06, 0.10), Vector3(x, 1.52, z + 0.30), seat_accent)

	# 扶手：立柱 + 顶部横杆
	for i in 3:
		var px: float = 0.62 if i == 0 else -0.62
		var pz: float = [-2.9, 0.9, 2.75][i]
		_add_cylinder(interior, 0.032, 1.96, Vector3(px, 1.94, pz), chrome, Vector3.ZERO, 12)
	for side: float in [-1.0, 1.0]:
		_add_cylinder(interior, 0.028, 8.6, Vector3(side * 0.58, 2.52, 0.3), chrome,
			Vector3(90.0, 0.0, 0.0), 10)
		for z: float in [-3.2, -0.2, 2.8]:
			_add_cylinder(interior, 0.026, 0.38, Vector3(side * 0.58, 2.76, z), chrome, Vector3.ZERO, 8)

	# 驾驶区（中控台只占左侧，右侧让出前门通道）
	_add_box(interior, Vector3(1.32, 0.55, 0.85), Vector3(-0.46, 1.42, -4.62), trim)
	_add_box(interior, Vector3(1.32, 0.18, 0.32), Vector3(-0.46, 1.74, -4.90), panel_mat)
	_add_box(interior, Vector3(0.44, 0.26, 0.04), Vector3(-0.46, 1.80, -4.72), light_mat)
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.15
	wheel_mesh.outer_radius = 0.21
	wheel_mesh.rings = 16
	wheel_mesh.ring_segments = 12
	var steering := MeshInstance3D.new()
	steering.mesh = wheel_mesh
	steering.material_override = trim
	steering.position = Vector3(-0.58, 1.62, -4.26)
	steering.rotation_degrees = Vector3(62.0, 0.0, 0.0)
	interior.add_child(steering)
	_add_cylinder(interior, 0.03, 0.34, Vector3(-0.58, 1.42, -4.36), trim, Vector3(62.0, 0.0, 0.0), 10)
	# 司机座椅
	_add_box(interior, Vector3(0.56, 0.14, 0.52), Vector3(-0.58, 1.34, -3.86), seat_mat)
	_add_box(interior, Vector3(0.56, 0.62, 0.12), Vector3(-0.58, 1.68, -3.62), seat_mat, Vector3(-10.0, 0.0, 0.0))
	# 投币箱 / 刷卡机（放在司机侧，不挡前门到车厢的通道）
	_add_box(interior, Vector3(0.34, 0.86, 0.30), Vector3(-0.62, 1.45, -3.98), panel_mat)
	_add_box(interior, Vector3(0.22, 0.16, 0.03), Vector3(-0.62, 1.78, -3.88), light_mat)
	# 司机隔断：只隔左侧司机位，右侧留出上车通道
	_add_box(interior, Vector3(0.70, 0.86, 0.06), Vector3(-0.81, 1.40, -3.42), panel_mat)
	_add_box(interior, Vector3(0.70, 0.86, 0.06), Vector3(-0.81, 2.42, -3.42), glass)
	_add_box(interior, Vector3(0.74, 0.05, 0.07), Vector3(-0.81, 1.85, -3.42), trim)
	_add_box(interior, Vector3(0.74, 0.05, 0.07), Vector3(-0.81, 2.86, -3.42), trim)

	# 车内报站屏
	var screen_mat := _material("screen", Color(0.04, 0.06, 0.07), 0.3, 0.0,
		Color(0.06, 0.10, 0.12), 0.6)
	_add_box(interior, Vector3(1.00, 0.34, 0.05), Vector3(0.0, 2.58, -3.36), trim)
	_add_box(interior, Vector3(0.90, 0.26, 0.02), Vector3(0.0, 2.58, -3.32), screen_mat)
	_next_stop_label = _make_label(interior, "下一站 · 小城广场", 0.0016, Color(1.0, 0.74, 0.30),
		Vector3(0.0, 2.58, -3.30), Vector3(0.0, 180.0, 0.0))

	# 车内照明
	for z: float in [-2.7, 0.0, 2.7]:
		var lamp := OmniLight3D.new()
		lamp.name = "CabinLamp"
		lamp.position = Vector3(0.0, 2.80, z)
		lamp.light_color = Color(1.0, 0.95, 0.87)
		lamp.light_energy = 1.25
		lamp.omni_range = 5.2
		lamp.omni_attenuation = 1.2
		lamp.shadow_enabled = false
		interior.add_child(lamp)

	# 乘客视角（坐在第一排左侧靠窗，朝前看）
	seat = Node3D.new()
	seat.name = "Seat"
	seat.position = Vector3(0.0, 1.98, 1.05)
	_body.add_child(seat)
	seat_cam = Camera3D.new()
	seat_cam.name = "SeatCamera"
	seat_cam.fov = 76.0
	seat_cam.near = 0.05
	seat.add_child(seat_cam)
	seat_cam.current = false


func _make_label(parent: Node3D, text: String, pixel: float, color: Color, pos: Vector3,
		rot_deg: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 0
	label.position = pos
	label.rotation_degrees = rot_deg
	label.double_sided = false
	parent.add_child(label)
	return label


func _build_shell_mesh(bottom: float = BODY_BOTTOM, top: float = BODY_TOP,
		top_r: float = 0.32, bottom_r: float = 0.18, custom_slices: Array = []) -> ArrayMesh:
	var profile := _rounded_profile(BODY_HW, bottom, top, top_r, bottom_r)
	var slices: Array = custom_slices
	if slices.is_empty():
		slices = [
			{"z": BODY_FRONT, "s": 0.93},
			{"z": BODY_FRONT + 0.34, "s": 1.0},
			{"z": BODY_BACK - 0.34, "s": 1.0},
			{"z": BODY_BACK, "s": 0.93},
		]
	var ymid := (bottom + top) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(slices.size() - 1):
		var a: Dictionary = slices[i]
		var b: Dictionary = slices[i + 1]
		for k in profile.size():
			var k2 := (k + 1) % profile.size()
			var pa0 := _slice_point(profile[k], a, ymid)
			var pa1 := _slice_point(profile[k2], a, ymid)
			var pb0 := _slice_point(profile[k], b, ymid)
			var pb1 := _slice_point(profile[k2], b, ymid)
			_tri(st, pa0, pa1, pb1)
			_tri(st, pa0, pb1, pb0)

	# 前后封口（扇形）
	for slice in [slices[0], slices[slices.size() - 1]]:
		var center := Vector3(0.0, ymid, slice["z"])
		for k in profile.size():
			var k2 := (k + 1) % profile.size()
			_tri(st, center, _slice_point(profile[k2], slice, ymid), _slice_point(profile[k], slice, ymid))

	st.generate_normals()
	return st.commit()


func _slice_point(point: Vector2, slice: Dictionary, ymid: float) -> Vector3:
	var s: float = slice["s"]
	return Vector3(point.x * s, ymid + (point.y - ymid) * s, slice["z"])


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _rounded_profile(half_width: float, bottom: float, top: float,
		top_radius: float, bottom_radius: float) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	var arcs := [
		{"c": Vector2(half_width - bottom_radius, bottom + bottom_radius), "r": bottom_radius, "a0": -90.0, "a1": 0.0},
		{"c": Vector2(half_width - top_radius, top - top_radius), "r": top_radius, "a0": 0.0, "a1": 90.0},
		{"c": Vector2(-half_width + top_radius, top - top_radius), "r": top_radius, "a0": 90.0, "a1": 180.0},
		{"c": Vector2(-half_width + bottom_radius, bottom + bottom_radius), "r": bottom_radius, "a0": 180.0, "a1": 270.0},
	]
	for arc in arcs:
		var steps := 4
		for i in range(steps + 1):
			var angle := deg_to_rad(lerpf(arc["a0"], arc["a1"], float(i) / steps))
			pts.append(arc["c"] + Vector2(cos(angle), sin(angle)) * arc["r"])
	pts.append(pts[0])
	return PackedVector2Array(pts)


# ---------------- 运行 ----------------

func _physics_process(delta: float) -> void:
	if route == null or route.stops.is_empty():
		return

	if state == "dwell":
		dwell_timer -= delta
		_door_target = 1.0
		if dwell_timer <= 0.0:
			state = "drive"
			_door_target = 0.0
			next_stop = (next_stop + 1) % route.stops.size()
			_update_next_stop_label()
	else:
		var gap := route.stop_gap(arc_position, next_stop)
		var desired := CRUISE_SPEED
		if _heading_error() > 0.22:
			desired = CORNER_SPEED
		if gap < 26.0:
			desired = clampf(sqrt(2.0 * BRAKE * maxf(gap - 0.3, 0.0)), 0.7, CRUISE_SPEED)
		var rate := ACCEL if desired >= speed else BRAKE * 1.8
		speed = move_toward(speed, desired, rate * delta)
		arc_position = fposmod(arc_position + speed * delta, route.total_length)
		if gap < 0.55 and speed < 1.4:
			arc_position = fposmod(route.stops[next_stop]["arc"], route.total_length)
			state = "dwell"
			dwell_timer = DWELL_SECONDS
			speed = 0.0

	_place(delta)


## 后门（右侧，z 0.71~2.00）前后不摆座椅
static func _blocks_rear_door(z: float) -> bool:
	return z > 0.36 and z < 1.98


func _heading_error() -> float:
	return absf(wrapf(_target_yaw - rotation.y, -PI, PI))


func _place(delta: float) -> void:
	var pos := route.sample(arc_position)
	var dir := route.tangent(arc_position)
	position = pos
	if dir.length() > 0.001:
		_target_yaw = atan2(-dir.x, -dir.z)
		if not _yaw_ready:
			rotation.y = _target_yaw
			_yaw_ready = true
		elif delta > 0.0:
			# 限制转向角速度：转弯匀速、不抖
			var diff := wrapf(_target_yaw - rotation.y, -PI, PI)
			rotation.y += clampf(diff, -YAW_RATE * delta, YAW_RATE * delta)

	_wheel_spin += speed * delta / WHEEL_RADIUS
	for wheel in _wheels:
		wheel.rotation.x = -_wheel_spin

	_door_angle = move_toward(_door_angle, _door_target, delta * 2.2)
	for door in _doors:
		door.rotation.y = _door_angle * 1.22


func _update_next_stop_label() -> void:
	if _next_stop_label == null or route == null:
		return
	var stop_name: String = route.stops[next_stop]["name"]
	_next_stop_label.text = "下一站 · " + stop_name


func set_line_text(text: String) -> void:
	line_name = text
	if _destination_label:
		_destination_label.text = text


func is_boardable() -> bool:
	return state == "dwell" and _door_angle > 0.35


func door_world_position() -> Vector3:
	if _body == null:
		return global_position
	return _body.global_transform * Vector3(BODY_HW + 0.5, 0.0, -2.6)


func cabin_local(world: Vector3) -> Vector3:
	## 世界坐标 → 车身坐标，用来判断人是不是已经走出车厢
	if _body == null:
		return to_local(world)
	return _body.to_local(world)


func door_world_positions() -> Array:
	## 前门、后门的门槛世界坐标
	var out := []
	if _body == null:
		return out
	for dz in DOOR_Z:
		out.append(_body.global_transform * Vector3(BODY_HW, DOOR_SILL + 0.10, dz))
	return out


func nearest_door_world(world: Vector3) -> Vector3:
	var doors := door_world_positions()
	if doors.is_empty():
		return global_position
	var best: Vector3 = doors[0]
	var best_d := INF
	for d in doors:
		var dist: float = Vector2(d.x - world.x, d.z - world.z).length()
		if dist < best_d:
			best_d = dist
			best = d
	return best


func current_stop_name() -> String:
	if route == null or route.stops.is_empty():
		return ""
	return route.stops[next_stop]["name"]
