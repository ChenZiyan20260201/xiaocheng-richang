extends Node
## 3D 冒烟测试：主菜单 / 城市生成 / 玩家移动 / 暂停菜单 / 设置持久化
## 运行：godot --headless --path . res://tests/test_3d.tscn

var _failures: Array[String] = []
var _menu: Node
var _game: Node
var _frame := 0
var _start_z := 0.0
var _start_x := 0.0
var _stage := 0
var _move_start_ms := 0
var _resume_at_ms := 0


func _ready() -> void:
	print("=== SMOKE TEST 3D START ===")
	_check_input_map()

	_menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(_menu)


func _check_input_map() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down", "sprint", "jump", "interact"]:
		var count: int = InputMap.action_get_events(action).size()
		if count < 1:
			_failures.append("input action '%s' has no bindings" % action)


func _process(_delta: float) -> void:
	_frame += 1

	if _frame == 6:
		var menu: Node = _menu
		var start_button: Button = menu.get_node("UI/UIRoot/Menu/StartButton")
		var title: Label = menu.get_node("UI/UIRoot/Brand/Title")
		if start_button.text != "开始游戏":
			_failures.append("start button text wrong: " + start_button.text)
		if title.text.is_empty():
			_failures.append("menu title empty")
		print("menu ok: title='%s', buttons=%d" % [title.text, menu.get_node("UI/UIRoot/Menu").get_child_count()])

		var res_option: OptionButton = menu.get_node("UI/UIRoot/SettingsPanel/Margin/Box/ResRow/ResOption")
		if res_option.item_count != Settings.RESOLUTIONS.size():
			_failures.append("resolution options = %d, expected %d" % [res_option.item_count, Settings.RESOLUTIONS.size()])
		print("resolution options ok: %d 项，当前 %s" % [res_option.item_count, res_option.get_item_text(res_option.selected)])

		_menu.queue_free()
		_game = load("res://scenes/game/game.tscn").instantiate()
		add_child(_game)
		return

	if _frame == 14:
		# 等待 city.generate() 之后的场景稳定
		var city: Node3D = _game.get_node("City")
		var buildings: int = get_tree().get_nodes_in_group("buildings").size()
		if buildings < 10:
			_failures.append("city generated only %d buildings" % buildings)
		print("city ok: %d buildings, extent=%.0fm" % [buildings, city.city_extent()])

		var transit: Node = _game.get_node("Transit")
		if transit.stops.size() != 4:
			_failures.append("bus stops = %d, expected 4" % transit.stops.size())
		if transit.buses.size() != 4:
			_failures.append("buses = %d, expected 4" % transit.buses.size())
		for stop in transit.stops:
			if not stop.has_node("SignBoard"):
				_failures.append("stop '%s' missing sign board" % stop.stop_name)
		print("transit ok: %d stops, %d buses, line=%.0fm" % [
			transit.stops.size(), transit.buses.size(), transit.route.total_length])

		var player: CharacterBody3D = _game.get_node("Player")
		_start_z = player.global_position.z
		_start_x = player.global_position.x
		print("player spawn: (%.1f, %.2f, %.1f)" % [player.global_position.x, player.global_position.y, player.global_position.z])
		Input.action_press("move_up")
		_move_start_ms = Time.get_ticks_msec()
		return

	# 用真实时间判定，无头模式帧率远高于物理帧率
	if _move_start_ms > 0 and Time.get_ticks_msec() - _move_start_ms >= 1200:
		var player: CharacterBody3D = _game.get_node("Player")
		var delta := player.global_position - Vector3(_start_x, 0.0, _start_z)
		delta.y = 0.0
		var moved: float = delta.length()
		if moved < 4.0:
			_failures.append("player moved only %.2fm in 1.2s" % moved)
		var fwd := -player.global_transform.basis.z
		fwd.y = 0.0
		var align: float = delta.normalized().dot(fwd.normalized())
		if align < 0.85:
			_failures.append("player drifted off heading (align=%.2f)" % align)
		print("movement ok: %.2fm in %.2fs, align=%.2f, on_floor=%s" % [moved, (Time.get_ticks_msec() - _move_start_ms) / 1000.0, align, str(player.is_on_floor())])
		Input.action_release("move_up")
		_move_start_ms = 0

		# 暂停菜单
		_game._pause()
		if not get_tree().paused:
			_failures.append("tree not paused after _pause()")
		if not _game.get_node("PauseLayer").visible:
			_failures.append("pause layer not visible")
		print("pause ok: paused=%s" % str(get_tree().paused))
		_resume_at_ms = Time.get_ticks_msec() + 200
		return

	if _resume_at_ms > 0 and Time.get_ticks_msec() >= _resume_at_ms:
		_resume_at_ms = 0
		_game._resume()
		if get_tree().paused:
			_failures.append("tree still paused after _resume()")
		print("resume ok")
		_check_settings()
		_finish()
		return


func _check_settings() -> void:
	var previous: float = Settings.master_volume
	Settings.set_master_volume(0.42)
	var cfg := ConfigFile.new()
	if cfg.load(Settings.CONFIG_PATH) != OK:
		_failures.append("settings.cfg not written")
	else:
		var saved: float = cfg.get_value("audio", "master_volume", -1.0)
		if absf(saved - 0.42) > 0.001:
			_failures.append("master_volume persisted as %.3f" % saved)
		else:
			print("settings ok: master_volume persisted = %.2f" % saved)
	Settings.set_master_volume(previous)

	# 分辨率持久化
	var previous_res: Vector2i = Settings.resolution
	Settings.set_resolution(Vector2i(2560, 1600))
	var cfg2 := ConfigFile.new()
	if cfg2.load(Settings.CONFIG_PATH) != OK:
		_failures.append("settings.cfg missing after set_resolution")
	else:
		var w: int = cfg2.get_value("video", "width", 0)
		var h: int = cfg2.get_value("video", "height", 0)
		if w != 2560 or h != 1600:
			_failures.append("resolution persisted as %dx%d" % [w, h])
		else:
			print("resolution ok: persisted %dx%d" % [w, h])
	Settings.set_resolution(previous_res)


func _finish() -> void:
	print("=== RESULT: ", "FAIL" if not _failures.is_empty() else "ALL PASS", " ===")
	for f in _failures:
		print("  [x] ", f)
	get_tree().quit(0 if _failures.is_empty() else 1)
