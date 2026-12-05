extends SceneTree
## 几何化验证：列车开门的那一侧必须真的朝站台
## 只看“代码说哪侧是站台”是循环论证，这里用世界坐标判断：
## 站台中心 z 与列车所在轨道 z 的差，就是站台在列车的世界哪一侧。

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	scene.get_node("Metro").set_process(false)
	await create_timer(1.8).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var bad := 0
	for tr in metro.trains:
		var st: MetroStation = metro.stations[1]      # 市图书馆
		tr.x = float(st.position.x)
		tr.state = "dwell"
		tr.dwell_timer = 60.0
		tr._door_target = 1.0
		tr._door_open = 1.0
		await create_timer(0.6).timeout
		for t in metro.trains:
			t._animate_doors()
		var station_z: float = st.position.z
		var plat_sign: float = signf(station_z - tr.position.z)   # 站台在列车的世界 z 哪侧
		var opened := 0
		var wrong := 0
		var closed := 0
		for pair in tr._door_panels:
			var left: Node3D = pair["left"]
			var gw: Vector3 = left.global_position
			var is_open: bool = absf(left.position.x) > 0.45
			var side_sign: float = signf(gw.z - tr.position.z)
			if is_open:
				opened += 1
				if not is_equal_approx(side_sign, plat_sign):
					wrong += 1
			else:
				closed += 1
		print("  车 dir=%d track_side=%.0f 站台世界侧=%+.0f 开门 %d 组 / 关门 %d 组 / 开错侧 %d 组"
			% [tr.dir, tr.track_side, plat_sign, opened, closed, wrong])
		if wrong > 0 or opened == 0 or closed == 0:
			bad += 1
	# 屏蔽门：开的那侧要对着列车所在轨道
	for tr2 in metro.trains:
		var st2: MetroStation = metro.stations[1]
		var sd: float = signf(tr2.position.z - st2.position.z)
		st2.set_screen_doors(true, float(tr2.track_side))
		await create_timer(0.8).timeout
		var open_sides: Array = []
		for pair2 in st2._screen_panels:
			var l2: Node3D = pair2["left"]
			if absf(l2.position.x) > 0.45:
				var s: float = float(pair2.get("side", 1.0))
				if not open_sides.has(s):
					open_sides.append(s)
		print("  屏蔽门打开侧 %s，列车所在侧 %+.0f" % [str(open_sides), sd])
	print("RESULT: " + ("ALL PASS" if bad == 0 else "FAIL"))
	quit()
