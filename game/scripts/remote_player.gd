extends Node3D
class_name RemotePlayer
## 远端玩家形象：方块小人 + 头顶名牌，位置/朝向做平滑插值，走路时摆腿。

const GEO := preload("res://scripts/geo.gd")

var display_name := ""
var body_color := Color(0.36, 0.68, 0.95)

var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _moving := false
var _phase := 0.0
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _name_label: Label3D
var _has_target := false


func setup(name_text: String, color: Color) -> void:
	display_name = name_text
	body_color = color
	_build()


func _build() -> void:
	var jacket := GEO.mat("rp_jacket_%s" % body_color.to_html(false), body_color, 0.72)
	var pants := GEO.mat("rp_pants", Color(0.20, 0.23, 0.29), 0.85)
	var skin := GEO.mat("rp_skin", Color(0.92, 0.79, 0.66), 0.75)
	var shoe := GEO.mat("rp_shoe", Color(0.14, 0.15, 0.18), 0.7)

	# 腿（以髋为轴摆动）
	for i in 2:
		var hip := Node3D.new()
		hip.position = Vector3(-0.11 + 0.22 * float(i), 0.72, 0.0)
		add_child(hip)
		GEO.box(hip, Vector3(0.15, 0.62, 0.17), Vector3(0.0, -0.31, 0.0), pants)
		GEO.box(hip, Vector3(0.16, 0.09, 0.24), Vector3(0.0, -0.64, 0.03), shoe)
		_legs.append(hip)

	# 躯干 + 头
	_torso = Node3D.new()
	add_child(_torso)
	GEO.box(_torso, Vector3(0.40, 0.56, 0.24), Vector3(0.0, 1.06, 0.0), jacket)
	GEO.box(_torso, Vector3(0.42, 0.10, 0.26), Vector3(0.0, 1.37, 0.0), jacket)
	GEO.sphere(_torso, 0.165, Vector3(0.0, 1.56, 0.0), skin)
	GEO.box(_torso, Vector3(0.30, 0.10, 0.30), Vector3(0.0, 1.66, 0.0), GEO.mat("rp_hair", Color(0.16, 0.13, 0.12), 0.9))
	# 背包，好看也好认
	GEO.box(_torso, Vector3(0.26, 0.30, 0.14), Vector3(0.0, 1.10, 0.19),
		GEO.mat("rp_bag", Color(0.30, 0.36, 0.44), 0.8))

	# 手臂
	for i in 2:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(-0.26 + 0.52 * float(i), 1.30, 0.0)
		add_child(shoulder)
		GEO.box(shoulder, Vector3(0.12, 0.52, 0.14), Vector3(0.0, -0.26, 0.0), jacket)
		GEO.box(shoulder, Vector3(0.13, 0.11, 0.13), Vector3(0.0, -0.55, 0.0), skin)
		_arms.append(shoulder)

	# 头顶名牌
	_name_label = GEO.label(self, display_name, 0.0040, Color(1.0, 1.0, 1.0),
		Vector3(0.0, 2.02, 0.0), Vector3.ZERO, 0)
	_name_label.font_size = 64
	_name_label.outline_size = 7
	_name_label.outline_modulate = Color(0.03, 0.05, 0.09, 0.9)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.render_priority = 3

	# 脚下的小光圈，远处也能看见有人
	GEO.cylinder(self, 0.30, 0.02, Vector3(0.0, 0.02, 0.0),
		GEO.mat("rp_ring_%s" % body_color.to_html(false), body_color.lightened(0.15), 0.5,
			0.0, body_color, 0.35), Vector3.ZERO, 18)


func set_name_text(text: String) -> void:
	if _name_label != null and _name_label.text != text:
		_name_label.text = text


func apply_state(pos: Vector3, yaw: float, moving: bool, snap := false) -> void:
	_target_pos = pos
	_target_yaw = yaw
	_moving = moving
	if snap or not _has_target:
		global_position = pos
		rotation.y = yaw
		_has_target = true


func _process(delta: float) -> void:
	if not _has_target:
		return
	# 位置用指数平滑，网络 20 Hz 也不会抖
	var k: float = 1.0 - exp(-14.0 * delta)
	global_position = global_position.lerp(_target_pos, k)
	rotation.y = lerp_angle(rotation.y, _target_yaw, 1.0 - exp(-12.0 * delta))

	_phase += delta * (9.0 if _moving else 3.0)
	if _moving:
		var swing: float = sin(_phase) * 0.55
		if _legs.size() == 2:
			_legs[0].rotation.x = swing
			_legs[1].rotation.x = -swing
			_arms[0].rotation.x = -swing * 0.8
			_arms[1].rotation.x = swing * 0.8
		if _torso != null:
			_torso.position.y = absf(sin(_phase)) * 0.03
	else:
		for i in 2:
			if _legs.size() == 2:
				_legs[i].rotation.x = lerp(_legs[i].rotation.x, 0.0, 0.15)
				_arms[i].rotation.x = lerp(_arms[i].rotation.x, 0.0, 0.15)
		if _torso != null:
			_torso.position.y = lerp(_torso.position.y, 0.0, 0.15)
	# 站着时轻轻呼吸
	if not _moving and _torso != null:
		_torso.position.y = sin(_phase) * 0.012
