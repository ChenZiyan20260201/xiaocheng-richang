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
var _session_earn := 0
var _session_jobs := 0
var _where := "home"
var _account_label: Label = null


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
	for key in ["累计赚取", "完成单数", "累计字数", "最高单笔"]:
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
	tip.text = "工资都在这儿：去「打字赚钱」照着屏幕上的字打一遍，打完回车，按字数结算。"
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
	_wallet_box.visible = true
	_work_box.visible = false
	_refresh_wallet()


func _show_work() -> void:
	_wallet_box.visible = false
	_work_box.visible = true
	_work_input.grab_focus()


func _refresh_wallet() -> void:
	_money_label.text = Profile.money_text()
	_stat_labels["累计赚取"].text = "¥ %d" % Profile.earned_total
	_stat_labels["完成单数"].text = "%d 单" % Profile.jobs_done
	_stat_labels["累计字数"].text = "%d 字" % Profile.chars_typed
	_stat_labels["最高单笔"].text = "¥ %d" % Profile.best_job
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
	_work_msg.text = "字数是 %d 个字符，每字 0.2 元，整句一次打对另加 1 元。" % _target.length()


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
	var pay: int = Profile.pay_job(_target.length(), 1)
	_session_earn += pay
	_session_jobs += 1
	_work_msg.text = "完成 +¥%d（%d 字 × 0.2 + 1 元整句奖励）" % [pay, _target.length()]
	_work_msg.add_theme_color_override("font_color", UIStyle.ACCENT)
	_work_session.text = "本次开机：%d 单 · ¥%d" % [_session_jobs, _session_earn]
	_refresh_wallet()
	_new_target()
	_work_input.grab_focus()
