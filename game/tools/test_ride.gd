extends SceneTree
## 车厢内站立稳定性 + 车轮轴向外检
## 1) 把玩家放进行进中的车厢，逐物理帧记录玩家相对车厢的局部坐标，看是否被"推着走"
## 2) 记录车轮圆柱轴（局部 Y 轴）在世界里的朝向，滚起来后它必须保持不变（一直是 Z 向）
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var game: Node = scene
	var tr: MetroTrain = metro.get_node("TrainEast")
	# 等列车跑起来
	var guard := 0.0
	while guard < 40.0 and tr.speed < 8.0:
		await create_timer(0.2).timeout
		guard += 0.2
	print("train speed = %.2f" % tr.speed)
	if tr._wheels.is_empty():
		print("RESULT: FAIL 没有车轮节点")
		quit()
		return

	# --- 车轮轴向 ---
	var w: Node3D = tr._wheels[0]
	var axle0: Vector3 = (w.basis * Vector3(0.0, 1.0, 0.0)).normalized()
	# --- 玩家上车 ---
	var player: CharacterBody3D = scene.get_node("Player")
	player.global_position = tr.body_transform() * Vector3(0.0, 0.05, 0.0)
	player.velocity = Vector3.ZERO
	game.set("_riding_train", tr)
	game.set("_ride_prev", tr.body_transform())
	var l0: Vector3 = tr.cabin_local(player.global_position)
	var worst := 0.0
	var min_y := 999.0
	for i in 240:  # 约 4 秒
		await physics_frame
		var l: Vector3 = tr.cabin_local(player.global_position)
		var drift := Vector2(l.x - l0.x, l.z - l0.z).length()
		worst = maxf(worst, drift)
		min_y = minf(min_y, l.y)

	var axle1: Vector3 = (w.basis * Vector3(0.0, 1.0, 0.0)).normalized()
	var axle_err: float = rad_to_deg(axle0.angle_to(axle1))
	print("车轮轴向 起始 %s → 现在 %s，偏转 %.2f°" % [axle0, axle1, axle_err])
	print("车厢内水平漂移最大 %.3f m，最低点 y=%.3f（车厢地板 y≈0）" % [worst, min_y])
	var ok := axle_err < 1.0 and worst < 0.25 and min_y > -0.30
	print("RESULT: %s" % ("PASS 站在车厢里不再被推着走，车轮绕轴滚" if ok else "FAIL"))
	quit()
