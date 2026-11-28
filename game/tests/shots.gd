extends Node
## 截图工具（需要真实渲染，配合 Xvfb 使用）
## 用法：godot --path . res://tests/shots.tscn -- menu|settings|game /tmp/out.png

var _mode := "menu"
var _out := "/tmp/shot.png"
var _frame := 0
var _scene: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_mode = args[0]
	if args.size() >= 2:
		_out = args[1]

	match _mode:
		"menu":
			_scene = load("res://scenes/ui/main_menu.tscn").instantiate()
		"settings":
			_scene = load("res://scenes/ui/main_menu.tscn").instantiate()
		"game":
			_scene = load("res://scenes/game/game.tscn").instantiate()
		_:
			_scene = load("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(_scene)


func _process(_delta: float) -> void:
	_frame += 1
	if _mode == "settings" and _frame == 8:
		_scene.get_node("UI/UIRoot/SettingsPanel").open()
		_scene.get_node("UI/UIRoot/Shade").visible = true
	if _frame == 30:
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var err := image.save_png(_out)
		print("SHOT %s -> %s (err=%d, %dx%d)" % [_mode, _out, err, image.get_width(), image.get_height()])
		get_tree().quit()
