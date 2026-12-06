extends Node3D
class_name BusStop
## 公交站台：挡雨棚、长椅、垃圾桶、站牌（含线路图与当前站高亮）。
## 全部构件带碰撞，站台紧贴路缘，按 +Z 朝马路建模。

var stop_name := "站点"
var stop_code := "XC00"
var line_text := "3 路 · 环城线"
var stop_names: Array[String] = []
var current_index := 0

var _live_label: Label3D
var _live_panel: MeshInstance3D
var _body: StaticBody3D


func setup(name_text: String, code: String, names: Array[String], index: int, line := "3 路 · 环城线") -> void:
	stop_name = name_text
	line_text = line
	stop_code = code
	stop_names = names
	current_index = index
	_build()


func _material(color: Color, roughness: float, metallic: float = 0.0,
		emission: Color = Color.BLACK, energy: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


func _label(parent: Node3D, text: String, size_px: float, color: Color, pos: Vector3,
		align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = size_px
	label.modulate = color
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = pos
	parent.add_child(label)
	return label


func _collide(size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	shape.rotation_degrees = rot_deg
	_body.add_child(shape)


func _build() -> void:
	var steel := _material(Color(0.30, 0.33, 0.36), 0.4, 0.7)
	var dark := _material(Color(0.09, 0.10, 0.12), 0.6)
	var concrete := _material(Color(0.30, 0.31, 0.33), 0.9)
	var glass := _material(Color(0.46, 0.58, 0.64), 0.08, 0.1, Color.BLACK, 0.0, 0.24)
	var teal := _material(Color(0.13, 0.60, 0.53), 0.45, 0.2)
	var warm := _material(Color(1.0, 0.95, 0.85), 0.4, 0.0, Color(1.0, 0.92, 0.78), 2.0)
	var board_bg := _material(Color(0.05, 0.09, 0.11), 0.55)

	add_to_group("bus_stops")

	_body = StaticBody3D.new()
	_body.name = "StopBody"
	add_child(_body)

	# 站台：靠路缘的人行道加宽，站台主体在里侧
	_box(self, Vector3(11.2, 0.14, 1.10), Vector3(0.0, 0.07, 1.35), concrete)
	_collide(Vector3(11.2, 0.14, 1.10), Vector3(0.0, 0.07, 1.35))
	_box(self, Vector3(10.4, 0.16, 3.6), Vector3(0.0, 0.10, -0.55), concrete)
	_collide(Vector3(10.4, 0.16, 3.6), Vector3(0.0, 0.10, -0.55))
	# 站缘压条（临路一侧）
	_box(self, Vector3(11.2, 0.06, 0.20), Vector3(0.0, 0.20, 1.86), teal)

	# 雨棚
	for x: float in [-3.7, 3.7]:
		_cyl(self, 0.07, 2.75, Vector3(x, 1.46, -1.05), steel)
		_cyl(self, 0.07, 2.55, Vector3(x, 1.36, 0.75), steel)
		_collide(Vector3(0.14, 2.75, 0.14), Vector3(x, 1.46, -1.05))
		_collide(Vector3(0.14, 2.55, 0.14), Vector3(x, 1.36, 0.75))
	_box(self, Vector3(8.4, 0.12, 3.1), Vector3(0.0, 2.90, -0.2), steel, Vector3(-2.0, 0.0, 0.0))
	_box(self, Vector3(8.2, 0.06, 2.9), Vector3(0.0, 2.82, -0.2), glass, Vector3(-2.0, 0.0, 0.0))
	for x: float in [-3.9, 3.9]:
		_box(self, Vector3(0.10, 0.30, 3.1), Vector3(x, 2.86, -0.2), dark)

	# 背板玻璃（带碰撞）
	_box(self, Vector3(7.4, 1.85, 0.06), Vector3(0.0, 1.35, -1.30), glass)
	_collide(Vector3(7.4, 1.85, 0.10), Vector3(0.0, 1.35, -1.30))
	_box(self, Vector3(7.4, 0.10, 0.10), Vector3(0.0, 2.30, -1.30), steel)
	_box(self, Vector3(7.4, 0.10, 0.10), Vector3(0.0, 0.40, -1.30), steel)

	# 灯带
	_box(self, Vector3(7.6, 0.05, 0.12), Vector3(0.0, 2.78, 0.95), warm)

	# 长椅
	_box(self, Vector3(4.3, 0.10, 0.46), Vector3(0.2, 0.50, -0.75), dark)
	_collide(Vector3(4.3, 0.10, 0.46), Vector3(0.2, 0.50, -0.75))
	for x: float in [-1.8, 0.2, 2.2]:
		_box(self, Vector3(0.10, 0.42, 0.36), Vector3(x, 0.30, -0.75), steel)

	# 垃圾桶
	_cyl(self, 0.24, 0.78, Vector3(-3.0, 0.55, -0.62), steel)
	_cyl(self, 0.26, 0.06, Vector3(-3.0, 0.96, -0.62), dark)
	_collide(Vector3(0.5, 0.78, 0.5), Vector3(-3.0, 0.55, -0.62))

	# 站牌：立柱 + 线路图灯箱（立在站台靠内侧，面朝马路）
	var board_x := 4.30
	_box(self, Vector3(0.36, 0.06, 0.36), Vector3(board_x, 0.20, -1.05), steel)
	_cyl(self, 0.055, 2.15, Vector3(board_x, 1.24, -1.05), steel)
	_collide(Vector3(0.14, 2.15, 0.14), Vector3(board_x, 1.24, -1.05))

	var panel := Node3D.new()
	panel.name = "SignBoard"
	panel.position = Vector3(board_x, 0.0, -1.00)
	add_child(panel)

	_box(panel, Vector3(1.56, 2.06, 0.10), Vector3(0.0, 1.60, -0.02), steel)
	_box(panel, Vector3(1.48, 1.98, 0.06), Vector3(0.0, 1.60, 0.04), board_bg)
	_box(panel, Vector3(1.48, 0.32, 0.04), Vector3(0.0, 2.43, 0.06), teal)
	_collide(Vector3(1.56, 2.06, 0.12), Vector3(board_x, 1.60, -1.02))

	_label(panel, line_text, 0.0019, Color(1, 1, 1), Vector3(0.0, 2.43, 0.09))
	_label(panel, "当前站  %s  %s" % [stop_name, stop_code], 0.0015, Color(1.0, 0.86, 0.48),
		Vector3(0.0, 2.17, 0.09))

	# 实时到站信息（LED 屏，车过没过这站都有数据）
	_box(panel, Vector3(1.44, 0.24, 0.03), Vector3(0.0, 1.99, 0.075),
		_material(Color(0.03, 0.05, 0.05), 0.4))
	_live_panel = _box(panel, Vector3(1.40, 0.20, 0.01), Vector3(0.0, 1.99, 0.092),
		_material(Color(0.02, 0.03, 0.03), 0.3))
	_live_label = _label(panel, "实时 · 连接中", 0.0013, Color(1.0, 0.64, 0.24),
		Vector3(0.0, 1.99, 0.10))

	var top := 1.80
	var step := 0.235
	var span := step * maxf(stop_names.size() - 1, 1)
	_box(panel, Vector3(0.026, span + 0.10, 0.02), Vector3(-0.56, top - span * 0.5, 0.07), teal)

	for i in stop_names.size():
		var y := top - i * step
		var active := i == current_index
		var color := Color(0.45, 1.0, 0.88) if active else Color(0.80, 0.86, 0.90)
		var dot_mat: Material = _material(Color(0.40, 1.0, 0.86), 0.3, 0.0, Color(0.25, 0.9, 0.78), 1.8) \
			if active else _material(Color(0.62, 0.67, 0.71), 0.5)
		var dot := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.055
		cyl.bottom_radius = 0.055
		cyl.height = 0.03
		cyl.radial_segments = 16
		dot.mesh = cyl
		dot.material_override = dot_mat
		dot.position = Vector3(-0.56, y, 0.09)
		dot.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		dot.name = "Dot%d" % i
		panel.add_child(dot)
		_label(panel, stop_names[i], 0.0014, color, Vector3(-0.44, y, 0.09),
			HORIZONTAL_ALIGNMENT_LEFT)

	_box(panel, Vector3(1.20, 0.014, 0.02), Vector3(0.0, 0.94, 0.07), steel)
	_label(panel, "首班 06:00    末班 22:30", 0.0013, Color(0.74, 0.80, 0.84),
		Vector3(0.0, 0.82, 0.09))
	_label(panel, "票价 1 元 · 支持扫码", 0.0013, Color(0.74, 0.80, 0.84), Vector3(0.0, 0.69, 0.09))

	# 雨棚站名（面向马路）
	_box(self, Vector3(3.6, 0.42, 0.08), Vector3(0.0, 2.62, 1.28), teal)
	_label(self, stop_name, 0.0020, Color(1, 1, 1), Vector3(0.0, 2.62, 1.34))


## 站牌实时信息：下一班到站时间与距离（车过没过站都在刷新）
func set_live_info(text: String, arriving: bool = false) -> void:
	if _live_label == null:
		return
	_live_label.text = text
	_live_label.modulate = Color(0.45, 1.0, 0.62) if arriving else Color(1.0, 0.64, 0.24)
