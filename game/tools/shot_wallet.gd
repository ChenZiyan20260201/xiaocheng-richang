extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var P: Node = root.get_node("/root/Profile")
	P.set("wage_pool", 2.4)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	for c in scene.get_children():
		if c.get("pc_ui") != null:
			c.get("pc_ui").open("home")
			break
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/wallet.png")
	print("ok")
	quit()
