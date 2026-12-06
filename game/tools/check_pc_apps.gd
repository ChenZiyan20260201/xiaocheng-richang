extends SceneTree
## 电脑里几个打工软件的自检：清点库存 / 算账 / 手速
func _init(): call_deferred("_run")

func _run():
	var P: Node = root.get_node("/root/Profile")
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var nb: Node = null
	for c in scene.get_children():
		if c.get("pc_ui") != null:
			nb = c
			break
	if nb == null:
		print("APPS 没找到 neighborhood")
		quit(); return
	var ui = nb.get("pc_ui")
	ui.open("home")
	await create_timer(0.3).timeout
	var m0: int = int(P.get("money"))
	# 清点库存：点正确答案
	ui.call("_show_count")
	await create_timer(0.2).timeout
	var ans: int = ui.get("_count_answer")
	print("APPS count question answer=%d" % ans)
	ui.call("_count_answer_with", ui.get("_count_buttons")[0])
	await create_timer(0.9).timeout
	# 找正确按钮再答一题
	var btns: Array = ui.get("_count_buttons")
	for b in btns:
		if int(b.text) == int(ui.get("_count_answer")):
			b.emit_signal("pressed")
			break
	await create_timer(0.8).timeout
	print("APPS after count money=%d (+%d)" % [int(P.get("money")), int(P.get("money")) - m0])
	# 算账：答对两题
	var m1: int = int(P.get("money"))
	ui.call("_show_math")
	await create_timer(0.2).timeout
	for i in range(2):
		var a: int = ui.get("_math_answer")
		ui.call("_on_math_submit", str(a))
		await create_timer(0.2).timeout
	print("APPS after math money=%d (+%d)" % [int(P.get("money")), int(P.get("money")) - m1])
	# 手速：30 下
	var m2: int = int(P.get("money"))
	ui.call("_show_speed")
	await create_timer(0.1).timeout
	ui.call("_speed_press")
	for i in range(30):
		ui.call("_speed_press")
	ui.set("_speed_left", 0.01)
	await create_timer(0.2).timeout
	print("APPS after speed money=%d (+%d) hits=%d" % [int(P.get("money")), int(P.get("money")) - m2, int(ui.get("_speed_hits"))])
	ui.close()
	print("APPS DONE")
	quit()
