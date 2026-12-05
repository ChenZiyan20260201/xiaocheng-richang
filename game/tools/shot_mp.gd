extends SceneTree
## 多人面板出图（本机地址、房间列表、加入房间状态）
func _init(): call_deferred("_run")
func _run():
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/main_menu.tscn").instantiate() if ResourceLoader.exists("res://scenes/main_menu.tscn") else load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.6).timeout
	scene.call("_open_multiplayer")
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/mp.png")
	print("ok " + out + "/mp.png")
	quit()
