extends CanvasLayer
## 触屏操作层：左下虚拟摇杆 + 右下按钮（跳 / 跑 / 交互 / 菜单），只在手机端出现。

const JoystickScript := preload("res://scripts/touch_joystick.gd")

var joystick: Control
var jump_button: Button
var sprint_button: Button
var action_button: Button
var menu_button: Button

var _player: CharacterBody3D
var _game: Node


func setup(player: CharacterBody3D, game: Node) -> void:
	_player = player
	_game = game


func _ready() -> void:
	layer = 5

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	joystick = JoystickScript.new()
	joystick.name = "Joystick"
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(46.0, -326.0)
	joystick.size = Vector2(280.0, 280.0)
	root.add_child(joystick)
	joystick.moved.connect(_on_move)

	jump_button = _make_button(root, "跳", Vector2(-275.0, -230.0), Vector2(120.0, 120.0), Color(0.20, 0.86, 0.78))
	sprint_button = _make_button(root, "跑", Vector2(-275.0, -380.0), Vector2(104.0, 104.0), Color(0.36, 0.55, 0.92))
	action_button = _make_button(root, "乘车", Vector2(-130.0, -300.0), Vector2(132.0, 132.0), Color(0.95, 0.68, 0.28))
	menu_button = _make_button(root, "菜单", Vector2(-95.0, -105.0), Vector2(84.0, 84.0), Color(0.55, 0.60, 0.68))

	jump_button.pressed.connect(_on_jump)
	sprint_button.pressed.connect(_on_sprint)
	action_button.pressed.connect(_on_action)
	menu_button.pressed.connect(_on_menu)
	_update_sprint_visual()


func _make_button(parent: Control, text: String, offset: Vector2, size_px: Vector2,
		accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.custom_minimum_size = size_px
	b.size = size_px
	b.position = offset
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 26)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.30)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(int(size_px.x * 0.5))
	var pressed_box := normal.duplicate() as StyleBoxFlat
	pressed_box.bg_color = Color(accent.r, accent.g, accent.b, 0.62)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed_box)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 1))
	parent.add_child(b)
	return b


func _on_move(vec: Vector2) -> void:
	if _player != null and _player.has_method("set_touch_move"):
		_player.set_touch_move(vec)


func _on_jump() -> void:
	if _player != null and _player.has_method("request_touch_jump"):
		_player.request_touch_jump()


func _on_sprint() -> void:
	if _player == null:
		return
	_player.touch_sprint = not _player.touch_sprint
	_update_sprint_visual()


func _update_sprint_visual() -> void:
	if sprint_button == null or _player == null:
		return
	var on: bool = _player.touch_sprint
	sprint_button.text = "跑·开" if on else "跑"
	sprint_button.modulate = Color(1, 1, 1, 1) if on else Color(1, 1, 1, 0.72)


func _on_action() -> void:
	if _game != null and _game.has_method("touch_interact"):
		_game.touch_interact()


func _on_menu() -> void:
	if _game != null and _game.has_method("touch_menu"):
		_game.touch_menu()


func set_action_text(text: String) -> void:
	if action_button != null:
		action_button.text = text
