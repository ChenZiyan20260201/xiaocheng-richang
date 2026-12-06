extends CanvasLayer
class_name PcUI
## 电脑界面：查余额 + 打字打工。钱只在这里出现，HUD 不显示。

signal closed

const LINES: Array[String] = [
	"CITY LIFE 2026",
	"METRO LINE 1 XIAOCHENG",
	"ORDER A2048 PAID",
	"HELLO XIAOCHENG PLAZA",
	"BUS 4 ARRIVES 08:30",
	"STATION BOOK STORE 33F",
	"TYPE THIS LINE TO EARN",
	"DAILY REPORT 2026-12-01",
	"KEYBOARD 1234567890",
	"SMALL TOWN BIG DAY",
]

var _root: Control
var _money_label: Label
var _stat_labels: Dictionary = {}
var _work_target: Label
var _work_input: LineEdit
var _work_msg: Label
var _work_session: Label
var _wallet_box: Control
var _work_box: Control
var _tab_wallet: Button
var _tab_work: Button
var _target := ""
var _session_earn := 0.0
var _session_jobs := 0
var _where := "home"
var _account_label: Label = null
# 新增的几个「小软件」
var _count_box: VBoxContainer = null
var _math_box: VBoxContainer = null
var _speed_box: VBoxContainer = null
var _tabs_bar: HBoxContainer = null
var _app_boxes: Array[Control] = []

# 清点库存
var _count_grid: Label = null
var _count_prompt: Label = null
var _count_status: Label = null
var _count_buttons: Array[Button] = []
var _count_round := 0
var _count_earn := 0.0
var _count_answer := 0
var _count_target := "★"

# 算账
var _math_prompt: Label = null
var _math_input: LineEdit = null
var _math_status: Label = null
var _math_answer := 0
var _math_round := 0
var _math_earn := 0.0
var _math_streak := 0

# 手速
var _speed_big: Button = null
var _speed_status: Label = null
var _speed_time: Label = null
var _speed_hits := 0
var _speed_left := 0.0
var _speed_running := false


func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.name = "PcRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 600)
	panel.position = Vector2(-430, -300)
	UIStyle.style_panel(panel, 26)
	_root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	# 标题栏
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var title := Label.new()
	title.name = "Title"
	title.text = "小城日常 · 个人电脑"
	UIStyle.style_title(title, 26)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "关机 (Esc)"
	UIStyle.style_button(close_btn, 18)
	close_btn.custom_minimum_size = Vector2(150, 44)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var sub := Label.new()
	sub.text = "桌面 · Personal Computer　—　钱只在电脑里查得到"
	UIStyle.style_body(sub, 16)
	col.add_child(sub)

	# 标签页
	var tabs := HBoxContainer.new()
	_tabs_bar = tabs
	tabs.add_theme_constant_override("separation", 10)
	col.add_child(tabs)
	_tab_wallet = Button.new()
	_tab_wallet.text = "我的余额"
	UIStyle.style_button(_tab_wallet, 19)
	_tab_wallet.custom_minimum_size = Vector2(180, 48)
	_tab_wallet.pressed.connect(_show_wallet)
	tabs.add_child(_tab_wallet)
	_tab_work = Button.new()
	_tab_work.text = "打字赚钱"
	UIStyle.style_button(_tab_work, 19)
	_tab_work.custom_minimum_size = Vector2(180, 48)
	_tab_work.pressed.connect(_show_work)
	tabs.add_child(_tab_work)

	var tab_count := _mk_tab("清点库存", _show_count)
	var tab_math := _mk_tab("算账", _show_math)
	var tab_speed := _mk_tab("手速", _show_speed)
	tabs.add_child(tab_count)
	tabs.add_child(tab_math)
	tabs.add_child(tab_speed)

	# 余额页
	_wallet_box = VBoxContainer.new()
	_wallet_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wallet_box.add_theme_constant_override("separation", 12)
	col.add_child(_wallet_box)
	var money_cap := Label.new()
	money_cap.text = "余额"
	UIStyle.style_body(money_cap, 17)
	_wallet_box.add_child(money_cap)
	_money_label = Label.new()
	_money_label.text = "¥ 0"
	_money_label.add_theme_font_size_override("font_size", 54)
	_money_label.add_theme_color_override("font_color", UIStyle.ACCENT)
	_wallet_box.add_child(_money_label)
	for key in ["累计赚取", "完成单数", "累计字数", "待发工资"]:
		var row := HBoxContainer.new()
		_wallet_box.add_child(row)
		var k := Label.new()
		k.text = key
		k.custom_minimum_size = Vector2(160, 0)
		UIStyle.style_body(k, 18)
		row.add_child(k)
		var v := Label.new()
		v.text = "-"
		v.add_theme_font_size_override("font_size", 18)
		v.add_theme_color_override("font_color", UIStyle.TEXT)
		row.add_child(v)
		_stat_labels[key] = v
	var tip := Label.new()
	tip.text = "四个软件都能挣：打字、清点库存、算账、手速。工资先记在「待发工资」里，每分钟最多到账 ¥1，攒够 1 元就自动进余额。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(tip, 16)
	_wallet_box.add_child(tip)
	_account_label = Label.new()
	_account_label.text = ""
	_account_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(_account_label, 14)
	_account_label.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	_wallet_box.add_child(_account_label)

	# 打工页
	_work_box = VBoxContainer.new()
	_work_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_work_box.add_theme_constant_override("separation", 12)
	col.add_child(_work_box)
	var wcap := Label.new()
	wcap.text = "把下面这行字照着打一遍（英文/数字，直接键盘输入）"
	UIStyle.style_body(wcap, 16)
	_work_box.add_child(wcap)
	_work_target = Label.new()
	_work_target.text = ""
	_work_target.add_theme_font_size_override("font_size", 30)
	_work_target.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_work_target.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_work_box.add_child(_work_target)
	_work_input = LineEdit.new()
	_work_input.placeholder_text = "在这里输入，回车提交"
	_work_input.custom_minimum_size = Vector2(0, 54)
	_work_input.add_theme_font_size_override("font_size", 22)
	_work_input.text_submitted.connect(_on_submit)
	_work_box.add_child(_work_input)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	_work_box.add_child(btns)
	var submit := Button.new()
	submit.text = "提交 (Enter)"
	UIStyle.style_button(submit, 19)
	submit.custom_minimum_size = Vector2(200, 48)
	submit.pressed.connect(func() -> void: _on_submit(_work_input.text))
	btns.add_child(submit)
	var reroll := Button.new()
	reroll.text = "换一句"
	UIStyle.style_button(reroll, 19)
	reroll.custom_minimum_size = Vector2(140, 48)
	reroll.pressed.connect(_new_target)
	btns.add_child(reroll)
	_work_msg = Label.new()
	_work_msg.text = ""
	_work_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_work_msg.add_theme_font_size_override("font_size", 18)
	_work_msg.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	_work_box.add_child(_work_msg)
	_work_session = Label.new()
	_work_session.text = ""
	UIStyle.style_body(_work_session, 17)
	_work_box.add_child(_work_session)


	_build_count_box(col)
	_build_math_box(col)
	_build_speed_box(col)
	_app_boxes = [_wallet_box, _work_box, _count_box, _math_box, _speed_box]
	_show_only(_wallet_box)


# ---------------- 清点库存
func _build_count_box(col: VBoxContainer) -> void:
	_count_box = VBoxContainer.new()
	_count_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_count_box.add_theme_constant_override("separation", 12)
	col.add_child(_count_box)
	var cap := Label.new()
	cap.text = "清点库存 · 数清屏幕上指定的符号有几个，一轮 5 题（答对 ¥0.3，后三题连对再加 ¥0.1）"
	UIStyle.style_body(cap, 16)
	_count_box.add_child(cap)
	_count_prompt = Label.new()
	_count_prompt.add_theme_font_size_override("font_size", 24)
	_count_prompt.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_count_box.add_child(_count_prompt)
	_count_grid = Label.new()
	_count_grid.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_count_grid.add_theme_font_size_override("font_size", 30)
	_count_grid.add_theme_color_override("font_color", UIStyle.ACCENT)
	_count_grid.custom_minimum_size = Vector2(0, 120)
	_count_box.add_child(_count_grid)
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 12)
	_count_box.add_child(opts)
	for i in range(4):
		var b := Button.new()
		b.custom_minimum_size = Vector2(120, 52)
		UIStyle.style_button(b, 22)
		b.pressed.connect(func() -> void: _count_answer_with(b))
		opts.add_child(b)
		_count_buttons.append(b)
	_count_status = Label.new()
	_count_status.text = ""
	_count_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(_count_status, 17)
	_count_box.add_child(_count_status)


func _show_count() -> void:
	_show_only(_count_box)
	if _count_round == 0:
		_start_count_round()
	_count_box.visible = true


func _start_count_round() -> void:
	_count_round = 0
	_count_earn = 0
	_count_status.text = "一轮 5 题，答对一题 ¥0.3，后三题连对再加 ¥0.1。"
	_next_count_question()


func _next_count_question() -> void:
	if _count_round >= 5:
		_count_prompt.text = "这一轮结束"
		_count_grid.text = ""
		for b in _count_buttons:
			b.text = "—"
			b.disabled = true
		_count_status.text = "本轮 5 题赚了 ¥%.1f（待发）。想接着干就再点一下「清点库存」。" % _count_earn
		_count_round = 0
		return
	_count_round += 1
	var syms := ["★", "●", "▲", "■", "◆"]
	_count_target = syms[randi() % syms.size()]
	var others: Array[String] = []
	for sym in syms:
		if sym != _count_target:
			others.append(sym)
	var total := randi_range(18, 30)
	var target_count := 0
	var text := ""
	for i in range(total):
		var sym := _count_target if randf() < 0.3 else String(others[randi() % others.size()])
		if sym == _count_target:
			target_count += 1
		text += sym
		if (i + 1) % 8 == 0:
			text += "\n"
	_count_answer = target_count
	_count_prompt.text = "第 %d / 5 题：这一屏有几个 %s ？" % [_count_round, _count_target]
	_count_grid.text = text
	var options: Array[int] = [target_count]
	while options.size() < 4:
		var v := target_count + randi_range(-4, 4)
		if v > 0 and not options.has(v):
			options.append(v)
	options.shuffle()
	for i in range(4):
		_count_buttons[i].text = str(options[i])
		_count_buttons[i].disabled = false


func _count_answer_with(btn: Button) -> void:
	var pick := int(btn.text)
	if pick == _count_answer:
		var bonus := 0.1 if _count_round >= 3 else 0.0
		var pay: float = Profile.pay_flat(0.3 + bonus)
		_count_earn += pay
		_count_status.text = "对了，+¥%.1f%s" % [pay, "（连对加成）" if bonus > 0.0 else ""]
		_count_status.add_theme_color_override("font_color", UIStyle.ACCENT)
		_refresh_wallet()
		await get_tree().create_timer(0.45).timeout
		_next_count_question()
	else:
		_count_status.text = "不对，正确答案是 %d。这题不算钱，下一题。" % _count_answer
		_count_status.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
		for b in _count_buttons:
			b.disabled = true
		await get_tree().create_timer(0.9).timeout
		_next_count_question()


# ---------------- 算账
func _build_math_box(col: VBoxContainer) -> void:
	_math_box = VBoxContainer.new()
	_math_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_math_box.add_theme_constant_override("separation", 12)
	col.add_child(_math_box)
	var cap := Label.new()
	cap.text = "算账 · 帮店里对账，两位加减，答对 ¥0.3，连对最多再加 ¥0.3"
	UIStyle.style_body(cap, 16)
	_math_box.add_child(cap)
	_math_prompt = Label.new()
	_math_prompt.add_theme_font_size_override("font_size", 44)
	_math_prompt.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_math_prompt.custom_minimum_size = Vector2(0, 70)
	_math_box.add_child(_math_prompt)
	_math_input = LineEdit.new()
	_math_input.placeholder_text = "填答案，回车提交"
	_math_input.custom_minimum_size = Vector2(0, 54)
	_math_input.add_theme_font_size_override("font_size", 24)
	_math_input.text_submitted.connect(_on_math_submit)
	_math_box.add_child(_math_input)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_math_box.add_child(row)
	var sub := Button.new()
	sub.text = "对账 (Enter)"
	UIStyle.style_button(sub, 19)
	sub.custom_minimum_size = Vector2(180, 48)
	sub.pressed.connect(func() -> void: _on_math_submit(_math_input.text))
	row.add_child(sub)
	var again := Button.new()
	again.text = "换一题"
	UIStyle.style_button(again, 19)
	again.custom_minimum_size = Vector2(140, 48)
	again.pressed.connect(_next_math_question)
	row.add_child(again)
	_math_status = Label.new()
	_math_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(_math_status, 17)
	_math_box.add_child(_math_status)


func _show_math() -> void:
	_show_only(_math_box)
	_math_box.visible = true
	if _math_prompt.text == "":
		_math_status.text = "对一题 ¥0.3，连着对第 4 题起每题多给 ¥0.1（上限 ¥0.6）。"
		_next_math_question()
	_math_input.grab_focus()


func _next_math_question() -> void:
	var a := randi_range(12, 98)
	var b := randi_range(11, 88)
	if randf() < 0.55:
		if b > a:
			var t := a
			a = b
			b = t
		_math_prompt.text = "%d − %d = ?" % [a, b]
		_math_answer = a - b
	else:
		_math_prompt.text = "%d + %d = ?" % [a, b]
		_math_answer = a + b
	_math_input.text = ""
	_math_input.grab_focus()


func _on_math_submit(text: String) -> void:
	if not _root.visible or not _math_box.visible:
		return
	var typed := text.strip_edges()
	if typed == "":
		return
	if int(typed) == _math_answer:
		_math_streak += 1
		var bonus: float = minf(float((_math_streak - 1) / 2) * 0.1, 0.3)
		var pay: float = Profile.pay_flat(0.3 + bonus)
		_math_round += 1
		_math_earn += pay
		_math_status.text = "对了，+¥%.1f（连对 %d 题）· 本次算账 ¥%.1f" % [pay, _math_streak, _math_earn]
		_math_status.add_theme_color_override("font_color", UIStyle.ACCENT)
		_refresh_wallet()
		_next_math_question()
	else:
		_math_streak = 0
		_math_status.text = "算错了，对的是 %d。再对一次接着算。" % _math_answer
		_math_status.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
		_math_input.text = ""
		_math_input.grab_focus()


# ---------------- 手速
func _build_speed_box(col: VBoxContainer) -> void:
	_speed_box = VBoxContainer.new()
	_speed_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_speed_box.add_theme_constant_override("separation", 12)
	col.add_child(_speed_box)
	var cap := Label.new()
	cap.text = "手速 · 10 秒里按得越多越好，每 8 下 ¥0.1（一轮最多 ¥1.5）"
	UIStyle.style_body(cap, 16)
	_speed_box.add_child(cap)
	_speed_time = Label.new()
	_speed_time.text = "10.0 s"
	_speed_time.add_theme_font_size_override("font_size", 40)
	_speed_time.add_theme_color_override("font_color", UIStyle.ACCENT)
	_speed_box.add_child(_speed_time)
	_speed_big = Button.new()
	_speed_big.text = "开始（10 秒）"
	UIStyle.style_button(_speed_big, 24)
	_speed_big.custom_minimum_size = Vector2(0, 110)
	_speed_big.pressed.connect(_speed_press)
	_speed_box.add_child(_speed_big)
	_speed_status = Label.new()
	_speed_status.text = "按按钮或空格。手速越快，这一轮赚得越多。"
	_speed_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(_speed_status, 17)
	_speed_box.add_child(_speed_status)


func _show_speed() -> void:
	_show_only(_speed_box)
	_speed_box.visible = true
	if not _speed_running:
		_speed_time.text = "10.0 s"
		_speed_big.text = "开始（10 秒）"


func _speed_press() -> void:
	if not _root.visible or not _speed_box.visible:
		return
	if not _speed_running:
		_speed_running = true
		_speed_hits = 0
		_speed_left = 10.0
		_speed_big.text = "按！0 下"
		_speed_status.text = "开始，猛按！"
		_speed_status.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		return
	_speed_hits += 1
	_speed_big.text = "按！%d 下" % _speed_hits


func _process(delta: float) -> void:
	if not _speed_running:
		return
	_speed_left -= delta
	if _speed_left < 0.0:
		_speed_left = 0.0
	_speed_time.text = "%.1f s" % _speed_left
	if _speed_left <= 0.0:
		_finish_speed()


func _finish_speed() -> void:
	_speed_running = false
	var pay: float = minf(snappedf(float(_speed_hits) * 0.0125, 0.1), 1.5)
	if pay > 0.0:
		Profile.pay_flat(pay)
		_refresh_wallet()
		_speed_status.text = "10 秒按了 %d 下，+¥%.1f（待发）。再来一轮？" % [_speed_hits, pay]
		_speed_status.add_theme_color_override("font_color", UIStyle.ACCENT)
	else:
		_speed_status.text = "只按了 %d 下，不到 8 下不给钱。再试一次。" % _speed_hits
		_speed_status.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
	_speed_big.text = "再来一轮（10 秒）"


func _input(event: InputEvent) -> void:
	if not _speed_running or not _speed_box.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_speed_press()
			get_viewport().set_input_as_handled()


func _mk_tab(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UIStyle.style_button(b, 19)
	b.custom_minimum_size = Vector2(148, 48)
	b.pressed.connect(cb)
	return b


func _show_only(box: Control) -> void:
	for b in _app_boxes:
		if b != null:
			b.visible = false
	box.visible = true


func open(where: String) -> void:
	_where = where
	_root.visible = true
	_refresh_wallet()
	_show_wallet()
	_session_earn = 0
	_session_jobs = 0
	_work_session.text = "本次开机：0 单 · ¥0"
	_work_input.text = ""
	_new_target()
	_speed_running = false
	_speed_time.text = "10.0 s"
	_speed_big.text = "开始（10 秒）"
	await get_tree().process_frame
	_work_input.grab_focus()


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	_work_input.release_focus()
	closed.emit()


func is_open() -> bool:
	return _root.visible


func _show_wallet() -> void:
	_show_only(_wallet_box)
	_refresh_wallet()


func _show_work() -> void:
	_show_only(_work_box)
	_work_input.grab_focus()


func _refresh_wallet() -> void:
	_money_label.text = Profile.money_text()
	_stat_labels["累计赚取"].text = "¥ %d" % Profile.earned_total
	_stat_labels["完成单数"].text = "%d 单" % Profile.jobs_done
	_stat_labels["累计字数"].text = "%d 字" % Profile.chars_typed
	_stat_labels["待发工资"].text = Profile.wage_text() + "（每分钟到账 ¥1）"
	if _account_label != null:
		var acc := get_node_or_null("/root/Account")
		if acc != null and acc.is_logged_in():
			_account_label.text = "账号：%s · 存档只保存在本机（%s）" % [acc.user_name, Profile.path]
		else:
			_account_label.text = "账号：游客 · 到主菜单「账号」登录后，钱会按账号分开存"


func _new_target() -> void:
	var pick := LINES[randi() % LINES.size()]
	if pick == _target and LINES.size() > 1:
		pick = LINES[(LINES.find(_target) + 1) % LINES.size()]
	_target = pick
	_work_target.text = _target
	_work_input.text = ""
	_work_msg.text = "字数是 %d 个字符，每字 0.02 元，整句一次打对另加 0.1 元。" % _target.length()


func _on_submit(text: String) -> void:
	if not _root.visible or not _work_box.visible:
		return
	var typed := text.strip_edges()
	if typed == "":
		return
	if typed != _target:
		_work_msg.text = "打错了，再对着上面那行来一遍（区分大小写和空格）。"
		_work_msg.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
		return
	var pay: float = Profile.pay_job(_target.length(), 1)
	_session_earn += pay
	_session_jobs += 1
	_work_msg.text = "完成 +¥%.1f（进了待发工资）" % pay
	_work_msg.add_theme_color_override("font_color", UIStyle.ACCENT)
	_work_session.text = "本次开机：%d 单 · ¥%.1f（待发）" % [_session_jobs, _session_earn]
	_refresh_wallet()
	_new_target()
	_work_input.grab_focus()
