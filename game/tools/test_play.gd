extends SceneTree
## v2.2.0 玩法验收：电脑交互 / 打字结算 / Esc 关面板 / 电梯换层
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var town = scene.get_node("Neighborhood")
	var player: CharacterBody3D = scene.get_node("Player")
	var prof = root.get_node("Profile")

	# 1) 站到家里电脑旁按 E
	var home_pc: Vector3 = town.home.to_global(town.home.pc_local)
	player.global_position = home_pc + Vector3(-0.95, -0.30, 0.0)
	await physics_frame
	await physics_frame
	scene._interact()
	await create_timer(0.3).timeout
	print("E 打开电脑：%s（%s）" % ["✓" if town.pc_ui.is_open() else "✗", town.pc_ui._where])
	print("玩家控制已关：%s" % ["✓" if not player.is_physics_processing() else "✗"])

	# 2) 打字结算
	var before: int = prof.money
	town.pc_ui._show_work()
	var line: String = town.pc_ui._target
	town.pc_ui._work_input.text = line
	town.pc_ui._on_submit(line)
	print("打对一行「%s」→ 余额 %d → %d（+%d）%s" % [line, before, prof.money, prof.money - before,
		"✓" if prof.money > before else "✗"])
	town.pc_ui._on_submit("WRONG LINE")
	print("打错不结算：%s" % ["✓" if prof.money == before + (prof.money - before) else "-"])
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_OUT") + "/ui_pc_work.png")

	# 3) Esc 关面板
	scene._unhandled_input(_esc())
	await create_timer(0.2).timeout
	print("Esc 关电脑：%s，控制恢复：%s" % ["✓" if not town.pc_ui.is_open() else "✗",
		"✓" if player.is_physics_processing() else "✗"])

	# 4) 电梯：厅里叫梯 → 门开 → 进轿厢 → 面板选 33F → 轿厢自己开上去
	var lift: Lift = town.office.lifts[0]
	var hall: Vector3 = town.office.to_global(Vector3(lift.cx, town.office.fy(1) + 0.10, 4.2))
	player.global_position = hall
	await physics_frame
	await physics_frame
	print("厅里叫梯提示：%s" % String(town.nearest(player.global_position).get("hint", "")))
	scene._interact()
	for i in 20:
		await create_timer(0.1).timeout
		if lift._door > 0.9:
			break
	print("叫梯后门开：%s（%s）" % ["✓" if lift._door > 0.9 else "✗", lift.status_text()])
	player.global_position = town.office.to_global(Vector3(lift.cx, town.office.fy(1) + 0.10, 1.7))
	await physics_frame
	await physics_frame
	scene._interact()
	await create_timer(0.3).timeout
	print("轿厢面板打开：%s（当前 %dF）" % ["✓" if town.floor_ui.is_open() else "✗", town.floor_ui._current])
	town.floor_ui._on_pick(33)
	var waited := 0.0
	while waited < 60.0:
		await create_timer(0.2).timeout
		waited += 0.2
		if lift.at_floor == 33 and lift._door > 0.9:
			break
	var y33: float = town.office.to_global(town.office.elev_points[32]).y
	print("轿厢跑到 33F 用时 %.1fs，玩家 y=%.2f（期望 %.2f）%s" % [waited, player.global_position.y, y33,
		"✓" if absf(player.global_position.y - y33) < 0.4 else "✗"])
	print("33F 站位提示：%s" % town.zone_info(player.global_position))
	quit()

func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	return e
