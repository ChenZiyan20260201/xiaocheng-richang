extends RefCounted
class_name Geo
## 建模小工具：共用材质 / 网格 / 文字牌 / 碰撞体，避免每个模型自己写一遍。

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
static var _shapes: Dictionary = {}


static func mat(key: String, color: Color, rough: float = 0.8, metal: float = 0.0,
		emis: Color = Color.BLACK, emis_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var cache_key := "%s|%.3f|%.2f|%.2f|%.2f|%.2f|%.2f" % [key, color.r + color.g * 3.0 + color.b * 7.0,
		rough, metal, emis.r + emis.g * 3.0 + emis.b * 7.0, emis_e, alpha]
	if _mats.has(cache_key):
		return _mats[cache_key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	if emis_e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = emis_e
	_mats[cache_key] = m
	return m


static func glass(color: Color = Color(0.62, 0.78, 0.85), alpha: float = 0.20) -> StandardMaterial3D:
	var key := "glass|%.2f|%.2f" % [color.r + color.g * 3.0 + color.b * 7.0, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.15
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "b%.3f_%.3f_%.3f" % [size.x, size.y, size.z]
	if _meshes.has(key):
		return _meshes[key]
	var mesh := BoxMesh.new()
	mesh.size = size
	_meshes[key] = mesh
	return mesh


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material,
		name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(size)
	mi.material_override = material
	mi.position = pos
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material,
		scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func cone(parent: Node3D, top_r: float, bot_r: float, height: float, pos: Vector3,
		material: Material, sides := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = height
	m.radial_segments = sides
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3,
		material: Material, rot_deg: Vector3 = Vector3.ZERO, segments := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func label(parent: Node3D, text: String, pixel: float, color: Color, pos: Vector3,
		rot_deg: Vector3 = Vector3.ZERO, outline := 0, name := "") -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.pixel_size = pixel
	lb.modulate = color
	lb.outline_size = outline
	lb.position = pos
	lb.rotation_degrees = rot_deg
	lb.no_depth_test = false
	lb.double_sided = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	if name != "":
		lb.name = name
	parent.add_child(lb)
	return lb


## 程序化材质（world-space 网格/分缝），按 name 缓存
static func shader_mat(name: String, path: String, params: Dictionary) -> ShaderMaterial:
	var key := "shd:" + name
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	_mats[key] = m
	return m


static func collide(parent: Node3D, size: Vector3, pos: Vector3, name := "") -> CollisionShape3D:
	var key := "s%.3f_%.3f_%.3f" % [size.x, size.y, size.z]
	var shape: BoxShape3D
	if _shapes.has(key):
		shape = _shapes[key]
	else:
		shape = BoxShape3D.new()
		shape.size = size
		_shapes[key] = shape
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	if name != "":
		cs.name = name
	parent.add_child(cs)
	return cs


static func solid(parent: Node3D, name: String, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = layer
	body.collision_mask = 0
	parent.add_child(body)
	return body


## 盒子 + 对应碰撞，一次搞定（墙、台阶、地板都常用）
static func slab(parent: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3,
		material: Material, solid := true) -> MeshInstance3D:
	var mi := box(parent, size, pos, material)
	if solid and body != null:
		collide(body, size, pos)
	return mi


## 灯带（自发光盒子）+ 可选的真实光源
static func light_strip(parent: Node3D, size: Vector3, pos: Vector3,
		color: Color = Color(1.0, 0.97, 0.9)) -> MeshInstance3D:
	var m := mat("light_strip", Color(1.0, 0.98, 0.94), 0.3, 0.0, color, 1.5)
	return box(parent, size, pos, m)


static func omni(parent: Node3D, pos: Vector3, color: Color, energy := 1.4, rng := 9.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 0.85
	l.shadow_enabled = false
	parent.add_child(l)
	return l
