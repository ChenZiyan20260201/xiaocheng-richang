extends SceneTree
## 暂停面板出图（含灵敏度、云端状态、保存并退出按钮）
func _init(): call_deferred("_run")
func _run():
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.4).timeout
	scene.call("_pause")
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pause.png")
	print("ok")
	quit()
