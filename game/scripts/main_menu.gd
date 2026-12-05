extends Node3D
## 主菜单：3D 城市背景 + 标题 + 按钮 + 设置面板。

@onready var start_button: Button = $UI/UIRoot/Menu/StartButton
@onready var settings_button: Button = $UI/UIRoot/Menu/SettingsButton
@onready var quit_button: Button = $UI/UIRoot/Menu/QuitButton
@onready var settings_panel: Control = $UI/UIRoot/SettingsPanel
@onready var title: Label = $UI/UIRoot/Brand/Title
@onready var subtitle: Label = $UI/UIRoot/Brand/Subtitle
@onready var footer: Label = $UI/UIRoot/Footer
@onready var menu_box: VBoxContainer = $UI/UIRoot/Menu

var _mp_layer: Control = null
var _mp_name: LineEdit = null
var _mp_ip: LineEdit = null
var _mp_port: LineEdit = null
var _mp_msg: Label = null
var _rooms_box: VBoxContainer = null

var _ac_layer: Control = null
var _ac_user: LineEdit = null
var _ac_pass: LineEdit = null
var _ac_msg: Label = null
var _ac_login_box: VBoxContainer = null
var _ac_done_box: VBoxContainer = null
var _ac_who: Label = null
var _ac_busy := false
var _ac_button: Button = null


func _ready() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	UIStyle.style_title(title, 74)
	title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	UIStyle.style_body(subtitle, 20)
	subtitle.add_theme_color_override("font_color", UIStyle.ACCENT)
	UIStyle.style_body(footer, 15)
	$UI/UIRoot/Version.text = "v%s · Godot 4.5.2" % ProjectSettings.get_setting("application/config/version", "")

	for button in [start_button, settings_button, quit_button]:
		UIStyle.style_button(button, 22)
		button.custom_minimum_size = Vector2(320.0, 54.0)

	_build_mp_button()
	_build_mp_panel()
	_build_account_button()
	_build_account_panel()
	start_button.pressed.connect(_on_start)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.visible = false
	start_button.text = "继续游戏" if Profile.has_last else "开始游戏"
	start_button.grab_focus()


func _on_start() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _build_mp_button() -> void:
	var button := Button.new()
	button.name = "MultiButton"
	button.text = "多人模式"
	UIStyle.style_button(button, 22)
	button.custom_minimum_size = Vector2(320.0, 54.0)
	menu_box.add_child(button)
	menu_box.move_child(button, 1)
	button.pressed.connect(_open_multiplayer)


func _build_account_button() -> void:
	# 右上角一枚账号胶囊，不占菜单列表的位置
	var button := Button.new()
	button.name = "AccountButton"
	button.text = "账号 · 游客"
	UIStyle.style_button(button, 17)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -300.0
	button.offset_top = 26.0
	button.offset_right = -30.0
	button.offset_bottom = 72.0
	$UI/UIRoot.add_child(button)
	_ac_button = button
	button.pressed.connect(_open_account)
	Account.changed.connect(_refresh_account_text)
	_refresh_account_text()


func _refresh_account_text() -> void:
	if _ac_button != null:
		_ac_button.text = "账号 · %s" % Account.display_name()
	if _ac_who != null and Account.is_logged_in():
		_ac_who.text = "已登录：%s\n存档：user://profiles/%s.cfg（只存在本机）" % [
			Account.user_name, Account.safe_name(Account.user_name)]


func _build_account_panel() -> void:
	_ac_layer = Control.new()
	_ac_layer.name = "AccountPanel"
	_ac_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ac_layer.visible = false
	$UI/UIRoot.add_child(_ac_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ac_layer.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -320.0
	panel.offset_top = -186.0
	panel.offset_right = 320.0
	panel.offset_bottom = 186.0
	UIStyle.style_panel(panel, 30)
	_ac_layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "账号"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title(title, 32)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "账号在官网 xcrc.pages.dev 上注册，游戏里用同一组账号密码登录。\n登录后钱和打工记录会按账号分开存在这台电脑上（user://profiles）。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(560.0, 52.0)
	UIStyle.style_body(tip, 15)
	tip.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	box.add_child(tip)

	# 未登录：账号密码表单
	_ac_login_box = VBoxContainer.new()
	_ac_login_box.add_theme_constant_override("separation", 10)
	box.add_child(_ac_login_box)
	_ac_user = _mk_edit(_ac_login_box, "账号", "官网注册的账号")
	_ac_pass = _mk_edit(_ac_login_box, "密码", "至少 6 位")
	_ac_pass.secret = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_ac_login_box.add_child(row)
	var login_btn := Button.new()
	login_btn.text = "登录"
	UIStyle.style_button(login_btn, 18)
	login_btn.custom_minimum_size = Vector2(180.0, 46.0)
	login_btn.pressed.connect(_on_account_login)
	row.add_child(login_btn)
	var guest_btn := Button.new()
	guest_btn.text = "先当游客玩"
	UIStyle.style_button(guest_btn, 16)
	guest_btn.custom_minimum_size = Vector2(180.0, 46.0)
	guest_btn.pressed.connect(_close_account)
	row.add_child(guest_btn)

	# 已登录：显示账号 + 退出
	_ac_done_box = VBoxContainer.new()
	_ac_done_box.add_theme_constant_override("separation", 12)
	_ac_done_box.visible = false
	box.add_child(_ac_done_box)
	_ac_who = Label.new()
	_ac_who.text = ""
	_ac_who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ac_who.custom_minimum_size = Vector2(560.0, 52.0)
	UIStyle.style_body(_ac_who, 17)
	_ac_done_box.add_child(_ac_who)
	var logout_row := HBoxContainer.new()
	logout_row.add_theme_constant_override("separation", 12)
	_ac_done_box.add_child(logout_row)
	var logout_btn := Button.new()
	logout_btn.text = "退出登录（回到游客）"
	UIStyle.style_button(logout_btn, 16)
	logout_btn.custom_minimum_size = Vector2(260.0, 46.0)
	logout_btn.pressed.connect(_on_account_logout)
	logout_row.add_child(logout_btn)
	var close_btn := Button.new()
	close_btn.text = "关闭"
	UIStyle.style_button(close_btn, 16)
	close_btn.custom_minimum_size = Vector2(140.0, 46.0)
	close_btn.pressed.connect(_close_account)
	logout_row.add_child(close_btn)

	_ac_msg = Label.new()
	_ac_msg.text = ""
	_ac_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ac_msg.custom_minimum_size = Vector2(560.0, 40.0)
	UIStyle.style_body(_ac_msg, 15)
	box.add_child(_ac_msg)

	_refresh_account_boxes()


func _refresh_account_boxes() -> void:
	var logged: bool = Account.is_logged_in()
	if _ac_login_box != null:
		_ac_login_box.visible = not logged
	if _ac_done_box != null:
		_ac_done_box.visible = logged
	_refresh_account_text()


func _open_account() -> void:
	_ac_msg.text = ""
	if _ac_user != null and Account.is_logged_in():
		_ac_user.text = Account.user_name
	_refresh_account_boxes()
	_ac_layer.visible = true
	if not Account.is_logged_in() and _ac_user != null:
		_ac_user.grab_focus()


func _close_account() -> void:
	_ac_layer.visible = false
	start_button.grab_focus()


func _on_account_login() -> void:
	if _ac_busy:
		return
	var user_name: String = _ac_user.text.strip_edges()
	var password: String = _ac_pass.text
	if user_name == "" or password == "":
		_ac_msg.text = "账号和密码都要填。"
		return
	_ac_busy = true
	_ac_msg.text = "正在登录…"
	var res: Dictionary = await Account.login(user_name, password)
	_ac_busy = false
	if not bool(res.get("ok", false)):
		_ac_msg.text = String(res.get("error", "登录失败"))
		return
	Profile.reload()
	_ac_pass.text = ""
	_ac_msg.text = "登录成功，正在读取「%s」的本地存档。" % Account.user_name
	_refresh_account_boxes()


func _on_account_logout() -> void:
	Account.logout()
	Profile.reload()
	_ac_msg.text = "已退出，当前是游客存档。"
	_refresh_account_boxes()


func _build_mp_panel() -> void:
	_mp_layer = Control.new()
	_mp_layer.name = "MultiplayerPanel"
	_mp_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_layer.visible = false
	$UI/UIRoot.add_child(_mp_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_layer.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -372.0
	panel.offset_top = -232.0
	panel.offset_right = 372.0
	panel.offset_bottom = 232.0
	UIStyle.style_panel(panel, 30)
	_mp_layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "多人模式"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title(title, 32)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "一人点「建立房间」当房主，朋友填地址加入；同一局域网里开着的房间会自动出现在左边，点一下直接进。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(660.0, 44.0)
	UIStyle.style_body(tip, 15)
	tip.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	box.add_child(tip)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	box.add_child(cols)

	# 左栏：局域网房间
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size = Vector2(330.0, 0.0)
	cols.add_child(left)
	var lan_title := Label.new()
	lan_title.text = "局域网里的房间（点一下直接进）"
	UIStyle.style_body(lan_title, 15)
	lan_title.add_theme_color_override("font_color", UIStyle.ACCENT)
	left.add_child(lan_title)
	_rooms_box = VBoxContainer.new()
	_rooms_box.add_theme_constant_override("separation", 6)
	left.add_child(_rooms_box)
	var empty_hint := Label.new()
	empty_hint.text = "正在搜索同一局域网里开着的房间…\n没有就手填右边的 IP。"
	empty_hint.name = "EmptyHint"
	empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_hint.custom_minimum_size = Vector2(320.0, 60.0)
	UIStyle.style_body(empty_hint, 14)
	empty_hint.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	_rooms_box.add_child(empty_hint)
	var my_ip := Label.new()
	my_ip.text = "本机地址 %s\n端口默认 %d" % [Net.local_ip(), Net.PORT]
	my_ip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	my_ip.custom_minimum_size = Vector2(320.0, 46.0)
	UIStyle.style_body(my_ip, 13)
	my_ip.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	left.add_child(my_ip)

	# 右栏：名字 / IP / 端口 / 按钮
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(320.0, 0.0)
	cols.add_child(right)

	_mp_name = _mk_edit(right, "你的名字", "旅行者")
	_mp_ip = _mk_edit(right, "房主 IP", "192.168.1.7")
	_mp_port = _mk_edit(right, "端口", "34567")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	right.add_child(row)
	var host_btn := Button.new()
	host_btn.text = "建立房间"
	UIStyle.style_button(host_btn, 18)
	host_btn.custom_minimum_size = Vector2(0.0, 48.0)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(_on_host)
	row.add_child(host_btn)
	var join_btn := Button.new()
	join_btn.text = "加入房间"
	UIStyle.style_button(join_btn, 18)
	join_btn.custom_minimum_size = Vector2(0.0, 48.0)
	join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_btn.pressed.connect(_on_join)
	row.add_child(join_btn)

	_mp_msg = Label.new()
	_mp_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_msg.custom_minimum_size = Vector2(320.0, 40.0)
	UIStyle.style_body(_mp_msg, 15)
	_mp_msg.add_theme_color_override("font_color", Color(1.0, 0.66, 0.55))
	right.add_child(_mp_msg)

	var back := Button.new()
	back.text = "返回"
	UIStyle.style_button(back, 19)
	back.custom_minimum_size = Vector2(0.0, 46.0)
	back.pressed.connect(_close_multiplayer)
	box.add_child(back)



func _mk_edit(box: VBoxContainer, caption: String, placeholder: String) -> LineEdit:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(96.0, 0.0)
	UIStyle.style_body(label, 17)
	line.add_child(label)
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.custom_minimum_size = Vector2(400.0, 44.0)
	edit.add_theme_font_size_override("font_size", 18)
	line.add_child(edit)
	return edit


func _open_multiplayer() -> void:
	_mp_msg.text = ""
	_mp_port.text = str(Net.PORT)
	_mp_layer.visible = true
	Net.room_list_changed.connect(_refresh_rooms)
	var err := Net.start_discovery()
	if err != "":
		_mp_msg.text = err
	_refresh_rooms(Net.room_list())


func _refresh_rooms(rooms: Array) -> void:
	if _rooms_box == null:
		return
	for child in _rooms_box.get_children():
		child.queue_free()
	if rooms.is_empty():
		var empty_hint := Label.new()
		empty_hint.text = "正在搜索同一局域网里开着的房间…（没有就手填 IP）"
		UIStyle.style_body(empty_hint, 14)
		empty_hint.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		_rooms_box.add_child(empty_hint)
		return
	for room in rooms.slice(0, 3):
		var btn := Button.new()
		btn.text = "%s 的房间 · %d 人" % [String(room["name"]), int(room["players"])]
		btn.tooltip_text = "点一下直接连上 %s:%d" % [String(room["ip"]), int(room["port"])]
		btn.clip_text = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIStyle.style_button(btn, 16)
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		var ip := String(room["ip"])
		var port := int(room["port"])
		btn.pressed.connect(func() -> void:
			_mp_ip.text = ip
			_mp_port.text = str(port)
			_on_join())
		_rooms_box.add_child(btn)


func _close_multiplayer() -> void:
	_mp_layer.visible = false
	Net.stop_discovery()


func _name_or_default() -> String:
	var n: String = _mp_name.text.strip_edges()
	if n == "":
		n = "旅行者"
	return n.substr(0, 12)


func _color_for(name_text: String) -> Color:
	var h: float = float(abs(name_text.hash()) % 360) / 360.0
	return Color.from_hsv(h, 0.55, 0.95)


func _port_value() -> int:
	var p: int = int(_mp_port.text.strip_edges())
	if p <= 0 or p > 65535:
		p = Net.PORT
	return p


func _on_host() -> void:
	var n := _name_or_default()
	Net.my_name = n
	Net.my_color = _color_for(n)
	var err := Net.host(_port_value(), n)
	if err != "":
		_mp_msg.text = err
		return
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_join() -> void:
	var ip := _mp_ip.text.strip_edges()
	if ip == "":
		_mp_msg.text = "先填房主的 IP（局域网一般是 192.168.x.x）"
		return
	var n := _name_or_default()
	Net.my_name = n
	Net.my_color = _color_for(n)
	var err := Net.join(ip, _port_value(), n)
	if err != "":
		_mp_msg.text = err
		return
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


func _on_settings() -> void:
	settings_panel.open()


func _on_settings_closed() -> void:
	settings_button.grab_focus()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _mp_layer != null and _mp_layer.visible:
		_close_multiplayer()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and settings_panel.visible:
		settings_panel.close()
		get_viewport().set_input_as_handled()
