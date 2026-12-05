extends Node3D
## 程序化城市生成：沥青地面 + 街区基底 + 楼房（带碰撞）+ 道路标线。
## 楼房窗户用 shaders/building.gdshader 按世界坐标绘制，缩放不会拉伸。

@export var grid_size := 6
@export var block_size := 40.0
@export var road_width := 16.0
## 城市放大后按距离裁剪远景楼栋，保证帧率
@export var cull_radius := 290.0

# 禁建区（站台/站牌等），元素为 {"center": Vector3, "half": Vector2}
var keep_clear: Array = []
var ground_holes: Array = []


func set_keep_clear(list: Array) -> void:
	keep_clear = list


## 地面开挖：每项 {center: Vector2(x, z), half: Vector2(hx, hz)}，用于地铁出入口等
func set_ground_holes(list: Array) -> void:
	ground_holes = list


func _blocked(base: Vector3, w: float, d: float) -> bool:
	for k in keep_clear:
		var c: Vector3 = k["center"]
		var h: Vector2 = k["half"]
		var dx: float = absf(base.x - c.x) - (h.x + w * 0.5)
		var dz: float = absf(base.z - c.z) - (h.y + d * 0.5)
		if dx < 0.0 and dz < 0.0:
			return true
	return false
@export var min_buildings := 1
@export var max_buildings := 4
@export var min_height := 10.0
@export var max_height := 66.0
@export var city_seed := 20261128

const PALETTE: Array[Color] = [
	Color(0.20, 0.23, 0.29),
	Color(0.26, 0.24, 0.28),
	Color(0.17, 0.21, 0.25),
	Color(0.29, 0.27, 0.24),
	Color(0.19, 0.23, 0.30),
	Color(0.25, 0.29, 0.32),
]

var _rng := RandomNumberGenerator.new()
var _pitch := 0.0
var _extent := 0.0
var _box := BoxMesh.new()
var _building_materials: Array[ShaderMaterial] = []
var _ground_material: StandardMaterial3D
var _pad_material: StandardMaterial3D
var _mark_material: StandardMaterial3D


var _cull_bodies: Array[Node3D] = []
var _cull_focus: Node3D = null
var _cull_timer: float = 0.0

func _ready() -> void:
	generate()


## 城市边长（米），供出生点等使用
func city_extent() -> float:
	return grid_size * (block_size + road_width)


## 主街道中心线的 z 坐标
func street_start_z() -> float:
	return city_extent() * 0.5 - 12.0


func generate() -> void:
	for child in get_children():
		child.queue_free()
	_rng.seed = city_seed
	_pitch = block_size + road_width
	_extent = grid_size * _pitch
	_box.size = Vector3.ONE
	_make_materials()
	_build_ground()
	_build_blocks()
	_build_road_marks()


func _make_materials() -> void:
	var shader: Shader = load("res://shaders/building.gdshader")
	_building_materials.clear()
	for color in PALETTE:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("base_color", color)
		mat.set_shader_parameter("window_color", Color(1.0, 0.86, 0.62))
		mat.set_shader_parameter("emission_strength", 0.85)
		_building_materials.append(mat)

	_ground_material = StandardMaterial3D.new()
	_ground_material.albedo_color = Color(0.055, 0.06, 0.075)
	_ground_material.roughness = 0.85

	_pad_material = StandardMaterial3D.new()
	_pad_material.albedo_color = Color(0.16, 0.17, 0.19)
	_pad_material.roughness = 0.9

	_mark_material = StandardMaterial3D.new()
	_mark_material.albedo_color = Color(0.85, 0.84, 0.78)
	_mark_material.emission_enabled = true
	_mark_material.emission = Color(0.6, 0.6, 0.55)
	_mark_material.emission_energy_multiplier = 0.35
	_mark_material.roughness = 0.7


func set_cull_focus(node: Node3D) -> void:
	_cull_focus = node
	_cull_timer = 0.0

func _process(delta: float) -> void:
	if _cull_focus == null or _cull_bodies.is_empty():
		return
	_cull_timer -= delta
	if _cull_timer > 0.0:
		return
	_cull_timer = 0.15
	var p: Vector3 = _cull_focus.global_position
	var r2: float = cull_radius * cull_radius
	for b in _cull_bodies:
		if not is_instance_valid(b):
			continue
		var bp: Vector3 = b.global_position
		var dx: float = bp.x - p.x
		var dz: float = bp.z - p.z
		b.visible = (dx * dx + dz * dz) <= r2

func _block_center(index: int) -> float:
	return (index - (grid_size - 1) * 0.5) * _pitch


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	add_child(body)

	var half: float = (_extent + 600.0) * 0.5
	var rects: Array = [Rect2(-half, -half, half * 2.0, half * 2.0)]
	for h in ground_holes:
		var c: Vector2 = h["center"]
		var hh: Vector2 = h["half"]
		var hole := Rect2(c - hh, hh * 2.0)
		var next: Array = []
		for r in rects:
			var rr: Rect2 = r
			var inter: Rect2 = rr.intersection(hole)
			if inter.size.x <= 0.01 or inter.size.y <= 0.01:
				next.append(rr)
				continue
			# 上 / 下 / 左 / 右 四块
			if inter.position.y > rr.position.y + 0.01:
				next.append(Rect2(rr.position.x, rr.position.y, rr.size.x, inter.position.y - rr.position.y))
			var low: float = inter.position.y + inter.size.y
			if rr.position.y + rr.size.y > low + 0.01:
				next.append(Rect2(rr.position.x, low, rr.size.x, rr.position.y + rr.size.y - low))
			if inter.position.x > rr.position.x + 0.01:
				next.append(Rect2(rr.position.x, inter.position.y, inter.position.x - rr.position.x, inter.size.y))
			var right: float = inter.position.x + inter.size.x
			if rr.position.x + rr.size.x > right + 0.01:
				next.append(Rect2(right, inter.position.y, rr.position.x + rr.size.x - right, inter.size.y))
		rects = next

	for r in rects:
		var rr: Rect2 = r
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = rr.size
		ground.mesh = plane
		ground.material_override = _ground_material
		ground.name = "Ground"
		ground.position = Vector3(rr.position.x + rr.size.x * 0.5, 0.0, rr.position.y + rr.size.y * 0.5)
		add_child(ground)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rr.size.x, 0.4, rr.size.y)
		shape.shape = box
		shape.position = Vector3(rr.position.x + rr.size.x * 0.5, -0.2, rr.position.y + rr.size.y * 0.5)
		body.add_child(shape)


func _build_blocks() -> void:
	var slots := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
	for gx in grid_size:
		for gz in grid_size:
			var center := Vector3(_block_center(gx), 0.0, _block_center(gz))
			_add_pad(center)

			for i in range(slots.size() - 1, 0, -1):
				var j := _rng.randi_range(0, i)
				var tmp: Vector2i = slots[i]
				slots[i] = slots[j]
				slots[j] = tmp

			var count := _rng.randi_range(min_buildings, max_buildings)
			for k in count:
				var slot: Vector2i = slots[k]
				var w := _rng.randf_range(block_size * 0.26, block_size * 0.40)
				var d := _rng.randf_range(block_size * 0.26, block_size * 0.40)
				# 越靠中心越高，形成天际线
				var dist: float = Vector2(center.x, center.z).length() / maxf(_extent * 0.5, 1.0)
				var h: float = _rng.randf_range(min_height, max_height) * (1.3 - dist * 0.6)
				var offset := Vector3(
					slot.x * block_size * 0.235 + _rng.randf_range(-1.5, 1.5),
					0.0,
					slot.y * block_size * 0.235 + _rng.randf_range(-1.5, 1.5)
				)
				if _blocked(center + offset, w, d):
					continue
				_add_building(center + offset, w, h, d)


func _add_pad(center: Vector3) -> void:
	var half: float = block_size * 0.5
	var rects: Array = [Rect2(center.x - half, center.z - half, block_size, block_size)]
	for h in ground_holes:
		var hc: Vector2 = h["center"]
		var hh: Vector2 = h["half"]
		var hole := Rect2(hc - hh, hh * 2.0)
		var next: Array = []
		for r in rects:
			var rr: Rect2 = r
			var inter: Rect2 = rr.intersection(hole)
			if inter.size.x <= 0.01 or inter.size.y <= 0.01:
				next.append(rr)
				continue
			if inter.position.y > rr.position.y + 0.01:
				next.append(Rect2(rr.position.x, rr.position.y, rr.size.x, inter.position.y - rr.position.y))
			var low: float = inter.position.y + inter.size.y
			if rr.position.y + rr.size.y > low + 0.01:
				next.append(Rect2(rr.position.x, low, rr.size.x, rr.position.y + rr.size.y - low))
			if inter.position.x > rr.position.x + 0.01:
				next.append(Rect2(rr.position.x, inter.position.y, inter.position.x - rr.position.x, inter.size.y))
			var right: float = inter.position.x + inter.size.x
			if rr.position.x + rr.size.x > right + 0.01:
				next.append(Rect2(right, inter.position.y, rr.position.x + rr.size.x - right, inter.size.y))
		rects = next
	for r in rects:
		var rr: Rect2 = r
		var pad := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(rr.size.x, 0.12, rr.size.y)
		pad.mesh = mesh
		pad.material_override = _pad_material
		pad.position = Vector3(rr.position.x + rr.size.x * 0.5, 0.06, rr.position.y + rr.size.y * 0.5)
		add_child(pad)


func _add_building(base: Vector3, width: float, height: float, depth: float) -> void:
	var body := StaticBody3D.new()
	body.position = base
	body.name = "Building"
	body.add_to_group("buildings")

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _box
	mesh_inst.material_override = _building_materials[_rng.randi_range(0, _building_materials.size() - 1)]
	mesh_inst.scale = Vector3(width, height, depth)
	mesh_inst.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(mesh_inst)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width, height, depth)
	shape.shape = box_shape
	shape.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(shape)

	add_child(body)
	_cull_bodies.append(body)


func _build_road_marks() -> void:
	# 道路中心线：x = (k - grid/2) * pitch 与 z 同式
	var starts: Array[float] = []
	for k in grid_size + 1:
		starts.append((k - grid_size * 0.5) * _pitch)

	var dash := BoxMesh.new()
	dash.size = Vector3(0.28, 0.03, 2.6)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash
	var per_line := int(_extent / 9.0)
	var total := (grid_size + 1) * 2 * per_line
	mm.instance_count = max(total, 1)

	var idx := 0
	for line in starts.size():
		var offset: float = starts[line]
		for i in per_line:
			var t := -_extent * 0.5 + 4.5 + i * 9.0
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(offset, 0.08, t)))
			idx += 1
			mm.set_instance_transform(idx, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(t, 0.08, offset)))
			idx += 1
	mm.visible_instance_count = idx

	var multimesh_inst := MultiMeshInstance3D.new()
	multimesh_inst.multimesh = mm
	multimesh_inst.material_override = _mark_material
	multimesh_inst.name = "RoadMarks"
	add_child(multimesh_inst)
