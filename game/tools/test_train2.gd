extends SceneTree
## v2.2.2 验收：车厢连接处站立/行走不掉下列车
func _initialize() -> void: _run.call_deferred()

var _fails := 0


func _chk(ok: bool, msg: String) -> void:
	print(("  ✓ " if ok else "  ✗ ") + msg)
	if not ok:
		_fails += 1


func _local(tr, p: Vector3) -> Vector3:
	return tr.body_transform().affine_inverse() * p


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.5).timeout
	var metro = scene.get_node("Metro")
	var player: CharacterBody3D = scene.get_node("Player")
	var tr = metro.trains[0]
	tr.state = "run"
	tr.x = 0.0
	tr.speed = tr.CRUISE
	tr._apply_transform()
	await physics_frame
	scene._board_train(tr)
	await physics_frame

	# 1) 连接处静立
	for jx in [-9.65, -10.1, -9.2, 9.65]:
		player.global_position = tr.body_transform() * Vector3(jx, 0.30, 0.0)
		player.velocity = Vector3.ZERO
		await physics_frame
		await physics_frame
		await create_timer(1.2).timeout
		var lp: Vector3 = _local(tr, player.global_position)
		_chk(lp.y > -0.4, "连接处静立 jx=%.2f → 局部 y=%.2f" % [jx, lp.y])

	# 2) 从车头走到车尾，跨过两个连接处
	var start_x: float = -tr.TOTAL_LEN * 0.5 + 1.8
	player.global_position = tr.body_transform() * Vector3(start_x, 0.20, 0.0)
	player.global_transform.basis = tr.body_transform().basis
	player.velocity = Vector3.ZERO
	await physics_frame
	var min_lp := 1e9
	var fell_x := 99.0
	var reached := false
	var t := 0.0
	while t < 16.0:
		player.touch_move = Vector2(1.0, 0.0)
		await physics_frame
		var q: Vector3 = _local(tr, player.global_position)
		min_lp = minf(min_lp, q.y)
		if q.y < -0.5 and fell_x > 90.0:
			fell_x = q.x
		t += 0.016
		if q.x > tr.TOTAL_LEN * 0.5 - 1.4:
			reached = true
			break
	player.touch_move = Vector2.ZERO
	_chk(min_lp > -0.5, "贯穿走完全程最低局部 y=%.2f" % min_lp)
	_chk(fell_x > 90.0, "无掉落点" if fell_x > 90.0 else "掉落在局部 x=%.2f" % fell_x)
	_chk(reached, "成功走到另一端")

	print("RESULT %s (%d fails)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)
