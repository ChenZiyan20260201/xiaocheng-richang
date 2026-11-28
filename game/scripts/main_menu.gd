extends Node3D
## 主菜单：3D 城市背景 + 标题 + 按钮 + 设置面板。

@onready var start_button: Button = $UI/UIRoot/Menu/StartButton
@onready var settings_button: Button = $UI/UIRoot/Menu/SettingsButton
@onready var quit_button: Button = $UI/UIRoot/Menu/QuitButton
@onready var settings_panel: Control = $UI/UIRoot/SettingsPanel
@onready var title: Label = $UI/UIRoot/Brand/Title
@onready var subtitle: Label = $UI/UIRoot/Brand/Subtitle
@onready var footer: Label = $UI/UIRoot/Footer


func _ready() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	UIStyle.style_title(title, 74)
	title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	UIStyle.style_body(subtitle, 20)
	subtitle.add_theme_color_override("font_color", UIStyle.ACCENT)
	UIStyle.style_body(footer, 15)

	for button in [start_button, settings_button, quit_button]:
		UIStyle.style_button(button, 22)
		button.custom_minimum_size = Vector2(320.0, 54.0)

	start_button.pressed.connect(_on_start)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.visible = false
	start_button.grab_focus()


func _on_start() -> void:
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_settings() -> void:
	settings_panel.open()


func _on_settings_closed() -> void:
	settings_button.grab_focus()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings_panel.visible:
		settings_panel.close()
		get_viewport().set_input_as_handled()
