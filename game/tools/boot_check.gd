extends SceneTree
## 冒烟：进游戏场景 3 秒，看有没有脚本报错 / 暂停菜单按钮是否建出来
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(4.0).timeout
	var btn: Variant = scene.get("_cloud_pull_btn")
	print("pause btn=", btn != null, " text=", (btn as Button).text if btn != null else "-")
	print("cloud_rev=", root.get_node("/root/Profile").cloud_rev)
	quit()
