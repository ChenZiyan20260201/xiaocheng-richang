extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var out := OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var nb: Node = null
	for c in scene.get_children():
		if c.get("pc_ui") != null:
			nb = c
			break
	var ui = nb.get("pc_ui")
	ui.open("home")
	await create_timer(0.4).timeout
	ui.call("_show_count")
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pc_count.png")
	ui.call("_show_math")
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pc_math.png")
	ui.call("_show_speed")
	await create_timer(0.2).timeout
	ui.call("_speed_press")
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pc_speed.png")
	print("ok")
	quit()
