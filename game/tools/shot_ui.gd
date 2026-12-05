extends SceneTree
## SHOT_UI=pc|floor  截图电脑界面 / 电梯面板
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var kind: String = OS.get_environment("SHOT_UI")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var town = scene.get_node("Neighborhood")
	var player: CharacterBody3D = scene.get_node("Player")
	player.set_control_enabled(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if kind == "floor":
		floor_ui_open(town)
	else:
		town.pc_ui.open("家 · 卧室电脑")
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/ui_%s.png" % [out, kind])
	print("saved ui_", kind)
	quit()
func floor_ui_open(town) -> void:
	town.floor_ui.open(33)
