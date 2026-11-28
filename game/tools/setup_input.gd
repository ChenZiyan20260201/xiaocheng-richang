extends SceneTree
## 一次性工具脚本：向 project.godot 写入 move_left / move_right / move_up / move_down
## 每个动作同时绑定方向键与 WASD。运行：
##   godot --headless --path . -s res://tools/setup_input.gd


func _initialize() -> void:
	var bindings := {
		"move_left": [KEY_LEFT, KEY_A],
		"move_right": [KEY_RIGHT, KEY_D],
		"move_up": [KEY_UP, KEY_W],
		"move_down": [KEY_DOWN, KEY_S],
		"sprint": [KEY_SHIFT],
		"jump": [KEY_SPACE],
	}
	for action: String in bindings:
		var events: Array = []
		for code: int in bindings[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			ev.device = -1
			events.append(ev)
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.5, "events": events})
	var err := ProjectSettings.save()
	print("SETUP: save project.godot -> ", err)
	for action: String in bindings:
		print("SETUP: ", action, " = ", InputMap.action_get_events(action).size(), " keys")
	quit(0)
