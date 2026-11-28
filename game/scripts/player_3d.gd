extends CharacterBody3D
## 第一人称控制：WASD / 方向键移动，Shift 加速，空格跳跃，鼠标转视角。

const WALK_SPEED := 5.6
const SPRINT_SPEED := 9.8
const ACCELERATION := 11.0
const JUMP_VELOCITY := 5.2
const GRAVITY := 16.0
const PITCH_LIMIT := 1.5  # 约 86°

var _pitch := 0.0
var _bob_time := 0.0
var _base_camera_height := 1.62

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	collision_mask = 1 | 2  # 世界 + 公交
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_base_camera_height = camera.position.y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens: float = Settings.mouse_sensitivity * 0.0022
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * sens, -PITCH_LIMIT, PITCH_LIMIT)
		camera.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# 用世界朝向：在车厢里玩家是车的子节点，局部朝向会跟着父节点转
	var direction := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var target_speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var target := direction * target_speed
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta * target_speed)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta * target_speed)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	move_and_slide()
	_update_head_bob(delta)


func _update_head_bob(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.4:
		_bob_time += delta * horizontal_speed * 1.6
		camera.position.y = _base_camera_height + sin(_bob_time * 2.0) * 0.045
	else:
		camera.position.y = lerpf(camera.position.y, _base_camera_height, clampf(delta * 8.0, 0.0, 1.0))


func set_control_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	if not enabled:
		velocity = Vector3.ZERO
