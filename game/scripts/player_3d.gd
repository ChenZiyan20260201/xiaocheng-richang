extends CharacterBody3D
## 第一人称控制：WASD / 方向键移动，Shift 加速，空格跳跃，鼠标转视角。

const WALK_SPEED := 5.6
const SPRINT_SPEED := 9.8
const ACCELERATION := 11.0
const JUMP_VELOCITY := 5.2
const GRAVITY := 16.0
const PITCH_LIMIT := 1.5  # 约 86°
const STEP_HEIGHT := 0.34  # 可自动迈上的台阶高度

var touch_move := Vector2.ZERO   # 虚拟摇杆输入
var touch_sprint := false        # 跑步按钮（切换式）
var _touch_jump := false

var _pitch := 0.0
var controls_enabled := true   # 关掉只是不吃输入，物理照跑（开着界面站在电梯里也不会掉下去）
var _bob_time := 0.0
var _base_camera_height := 1.62

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	collision_mask = 1 | 2  # 世界 + 公交
	_base_camera_height = camera.position.y
	if not is_touch_device():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


static func is_touch_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func set_touch_move(vec: Vector2) -> void:
	touch_move = vec


func request_touch_jump() -> void:
	_touch_jump = true


func _unhandled_input(event: InputEvent) -> void:
	# 触屏右侧拖动转视角
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.position.x > get_viewport().get_visible_rect().size.x * 0.34:
			var touch_sens: float = Settings.mouse_sensitivity * 0.0032
			rotate_y(-drag.relative.x * touch_sens)
			_pitch = clampf(_pitch - drag.relative.y * touch_sens, -PITCH_LIMIT, PITCH_LIMIT)
			camera.rotation.x = _pitch
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens: float = Settings.mouse_sensitivity * 0.0022
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * sens, -PITCH_LIMIT, PITCH_LIMIT)
		camera.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if touch_move.length() > 0.05:
			input_dir = touch_move
	# 用世界朝向：在车厢里玩家是车的子节点，局部朝向会跟着父节点转
	var direction := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var target_speed := SPRINT_SPEED if (controls_enabled and (Input.is_action_pressed("sprint") or touch_sprint)) else WALK_SPEED
	var target := direction * target_speed
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta * target_speed)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta * target_speed)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif controls_enabled and (Input.is_action_just_pressed("jump") or _touch_jump):
		velocity.y = JUMP_VELOCITY
	_touch_jump = false

	_try_step_up(delta)
	move_and_slide()
	_update_head_bob(delta)


## 自动迈台阶：遇到 0.34m 以内的矮障碍（路缘石、站台边）自动抬脚，不用跳
func _try_step_up(delta: float) -> void:
	if not is_on_floor():
		return
	var horiz := Vector3(velocity.x, 0.0, velocity.z) * delta
	if horiz.length() < 0.0005:
		return
	var probe := horiz.normalized() * maxf(horiz.length(), 0.06)
	if not test_move(global_transform, probe):
		return  # 前方畅通
	var lifted := global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(lifted, probe):
		return  # 抬起来还是过不去，说明是墙
	# 抬高后前探可行 → 直接上台阶，落地交给重力
	global_position += Vector3.UP * STEP_HEIGHT


func _update_head_bob(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.4:
		_bob_time += delta * horizontal_speed * 1.6
		camera.position.y = _base_camera_height + sin(_bob_time * 2.0) * 0.045
	else:
		camera.position.y = lerpf(camera.position.y, _base_camera_height, clampf(delta * 8.0, 0.0, 1.0))


func set_control_enabled(enabled: bool) -> void:
	# 只切输入，不关物理：界面开着时人还站在轿厢地板上，跟着轿厢一起升降
	controls_enabled = enabled
	if not enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		_touch_jump = false
