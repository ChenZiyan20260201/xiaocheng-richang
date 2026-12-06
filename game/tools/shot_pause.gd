extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(3.0).timeout
	scene._pause()
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pause.png")
	print("pause shot ok")
	quit()
