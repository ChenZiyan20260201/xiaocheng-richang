extends SceneTree
## 主菜单出图：SHOT_OUT 目录，SHOT_ACCOUNT=1 时打开账号面板
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var cred: String = OS.get_environment("SHOT_LOGIN")
	if cred != "":
		var bits: PackedStringArray = cred.split(":")
		var r: Dictionary = await root.get_node("/root/Account").login(bits[0], bits[1])
		print("login ", r)
		root.get_node("/root/Profile").reload()
		scene.call("_refresh_account_text")
	if OS.get_environment("SHOT_ACCOUNT") == "1":
		scene.call("_open_account")
		await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var name: String = OS.get_environment("SHOT_NAME")
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name, " -> ", out)
	quit()
