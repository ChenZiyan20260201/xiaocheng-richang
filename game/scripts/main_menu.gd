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
var _mp_host_btn: Button = null
var _mp_join_btn: Button = null
var _mp_ip_label: Label = null
var _mp_joining := false

var _ac_layer: Control = null
var _ac_user: LineEdit = null
var _ac_pass: LineEdit = null
var _ac_msg: Label = null
var _ac_login_box: VBoxContainer = null
var _ac_done_box: VBoxContainer = null
var _ac_who: Label = null
var _ac_busy := false
var _ac_button: Button = null

var _bg: TextureRect = null
var _theme: Dictionary = {}
var _update_label: Label = null
var _ac_update: Label = null

# 内测通道面板
var _in_layer: Control = null
var _in_code: LineEdit = null
var _in_msg: Label = null
var _in_state: Label = null
var _in_build: Label = null
var _in_button: Button = null
var _in_busy := false
var _in_url := ""
var _update_notes: Array = []


func _ready() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	UIStyle.style_title(title, 74)
	title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	UIStyle.style_body(subtitle, 20)
	subtitle.add_theme_color_override("font_color", UIStyle.ACCENT)
	UIStyle.style_body(footer, 15)
	$UI/UIRoot/Version.text = "v%s · Godot 4.5.2" % ProjectSettings.get_setting("application/config/version", "")

	_apply_theme()
	_build_update_label()

	for button in [start_button, settings_button, quit_button]:
		UIStyle.style_button(button, 22)
		button.custom_minimum_size = Vector2(320.0, 54.0)

	_build_mp_button()
	_build_mp_panel()
	_build_account_button()
	_build_account_panel()
	_build_insider_button()
	_build_insider_panel()
	start_button.pressed.connect(_on_start)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.visible = false
	start_button.text = "继续游戏" if Profile.has_last else "开始游戏"
	start_button.grab_focus()
	if Account.is_logged_in():
		_auto_sync()


func _on_start() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/game/game.tscn")


# ---------------- 版本主题：主界面大图 ----------------

## 读 assets/menu/themes.json：版本对上哪条就用哪条的图、强调色、压暗程度
func _apply_theme() -> void:
	_theme = _pick_theme()
	if _theme.is_empty():
		return
	var image_path := String(_theme.get("image", ""))
	var tex := _load_theme_texture(image_path)
	if tex != null:
		_bg = TextureRect.new()
		_bg.name = "ThemeBackground"
		_bg.texture = tex
		_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$UI/UIRoot.add_child(_bg)
		$UI/UIRoot.move_child(_bg, 0)
		# 有图就不必再实时渲染 3D 城区
		var city := get_node_or_null("City")
		if city != null:
			city.visible = false
	var shade_rect := $UI/UIRoot/Shade as ColorRect
	if shade_rect != null:
		shade_rect.color = Color(0.02, 0.03, 0.05, float(_theme.get("shade", 0.42)))
	var accent := Color(String(_theme.get("accent", "#3fe0c8")))
	subtitle.add_theme_color_override("font_color", accent)
	var name_tag := Label.new()
	name_tag.name = "ThemeName"
	name_tag.text = "主题 · %s" % String(_theme.get("name", ""))
	UIStyle.style_body(name_tag, 14)
	name_tag.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.72))
	name_tag.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	name_tag.offset_left = -300.0
	name_tag.offset_top = -84.0
	name_tag.offset_right = -30.0
	name_tag.offset_bottom = -56.0
	name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	$UI/UIRoot.add_child(name_tag)


func _pick_theme() -> Dictionary:
	var themes: Array = []
	if FileAccess.file_exists("res://assets/menu/themes.json"):
		var f := FileAccess.open("res://assets/menu/themes.json", FileAccess.READ)
		if f != null:
			var data: Variant = JSON.parse_string(f.get_as_text())
			if data is Dictionary and data.get("themes") is Array:
				themes = data["themes"]
	if themes.is_empty():
		return {}
	var cur := String(ProjectSettings.get_setting("application/config/version", ""))
	for t in themes:
		if t is Dictionary and String(t.get("version", "")) == cur:
			return t
	var best: Dictionary = {}
	for t in themes:
		if t is Dictionary and _ver_le(String(t.get("version", "")), cur):
			best = t
	if best.is_empty() and themes[0] is Dictionary:
		best = themes[0]
	return best


## 主题图支持两种放法：普通图片资源，或 .dat 里直接放的 jpg 字节
## （.dat 不进 Godot 的纹理导入管线，包体小很多，换主题只改这一张图）
func _load_theme_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if path.ends_with(".dat"):
		if not FileAccess.file_exists(path):
			return null
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return null
		var bytes := f.get_buffer(f.get_length())
		var img := Image.new()
		if img.load_jpg_from_buffer(bytes) != OK and img.load_png_from_buffer(bytes) != OK:
			return null
		return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _ver_le(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x > y:
			return false
		if x < y:
			return true
	return true


# ---------------- 登录后检查更新 ----------------

func _build_update_label() -> void:
	_update_label = Label.new()
	_update_label.name = "UpdateLabel"
	_update_label.text = ""
	_update_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_label.custom_minimum_size = Vector2(600.0, 22.0)
	UIStyle.style_body(_update_label, 15)
	_update_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.42))
	$UI/UIRoot/Brand.add_child(_update_label)


func _auto_sync() -> void:
	if not Account.is_logged_in():
		return
	_update_label.text = "正在检查账号和云端存档…"
	var ok: bool = await Account.verify()
	if not ok:
		_update_label.text = ""
		_refresh_account_boxes()
		return
	await Profile.sync_cloud()
	_refresh_account_boxes()
	await _check_update()


func _check_update() -> void:
	if not Account.is_logged_in():
		_update_label.text = ""
		return
	var res: Dictionary = await Account.check_update()
	if not bool(res.get("ok", false)):
		_update_label.text = ""
		if _ac_update != null:
			_ac_update.text = "检查更新失败：%s" % String(res.get("error", ""))
		return
	var mine := String(res.get("mine", ""))
	if bool(res.get("newer", false)):
		if bool(res.get("insider", false)):
			_update_label.text = "内测版 v%s 已出（当前 v%s） · 内测面板里取包" % [
				String(res.get("latest", "")), mine]
		else:
			_update_label.text = "发现新版本 v%s（当前 v%s） · 到 xcrc.pages.dev 下载" % [
				String(res.get("latest", "")), mine]
		_update_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
	else:
		_update_label.text = "已是最新版本 v%s" % mine
		_update_label.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	_update_notes = res.get("notes", []) as Array
	if _ac_update != null:
		var lines := PackedStringArray()
		if bool(res.get("newer", false)):
			lines.append("新版本 v%s 已发布，当前是 v%s。到 xcrc.pages.dev 下载新版，云存档会跟着账号走。" % [
				String(res.get("latest", "")), mine])
			for n in _update_notes.slice(0, 4):
				lines.append("· %s" % String(n))
		else:
			lines.append("已是最新版本 v%s。" % mine)
		_ac_update.text = "\n".join(lines)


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
		var cloud_line := Profile.cloud_text if Profile.cloud_text != "" else "登录后会把进度存到云端"
		_ac_who.text = "已登录：%s\n存档：云端（跟着账号走）+ 本机缓存 %s\n%s" % [
			Account.user_name, Profile.path.get_file(), cloud_line]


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
	tip.text = "账号在官网 xcrc.pages.dev 上注册，游戏里用同一组账号密码登录。\n登录后钱、打工记录和上次站位都存到云端，每个账号各一份；换电脑登录同一个账号就能接着玩。"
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
	_ac_msg.text = "登录成功，正在同步「%s」的云端存档…" % Account.user_name
	_refresh_account_boxes()
	var synced: Dictionary = await Profile.sync_cloud()
	_ac_msg.text = Profile.cloud_text if Profile.cloud_text != "" else "登录成功。"
	_refresh_account_text()
	await _check_update()
	if _ac_update != null and _ac_update.text != "":
		_ac_msg.text += "\n" + _ac_update.text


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
	_mp_ip_label = my_ip
	my_ip.text = Net.address_hint()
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
	_mp_host_btn = host_btn
	host_btn.text = "建立房间"
	UIStyle.style_button(host_btn, 18)
	host_btn.custom_minimum_size = Vector2(0.0, 48.0)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(_on_host)
	row.add_child(host_btn)
	var join_btn := Button.new()
	_mp_join_btn = join_btn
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
	_mp_joining = false
	_set_mp_busy(false)
	_mp_port.text = str(Net.PORT)
	if _mp_ip_label != null:
		_mp_ip_label.text = Net.address_hint()
	_mp_layer.visible = true
	if not Net.room_list_changed.is_connected(_refresh_rooms):
		Net.room_list_changed.connect(_refresh_rooms)
	if not Net.connect_result.is_connected(_on_connect_result):
		Net.connect_result.connect(_on_connect_result)
	var err := Net.start_discovery()
	if err != "":
		_mp_msg.text = err
	_refresh_rooms(Net.room_list())


func _refresh_rooms(rooms: Array) -> void:
	if _rooms_box == null:
		return
	for child in _rooms_box.get_children():
		_rooms_box.remove_child(child)
		child.queue_free()
	if rooms.is_empty():
		var empty_hint := Label.new()
		empty_hint.text = "正在搜索同一局域网里开着的房间…\n搜不到就手填右边房主的 IP，或自己先建立房间。"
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
	if _mp_joining:
		Net.leave()
		_mp_joining = false
		_set_mp_busy(false)
	Net.stop_discovery()


func _set_mp_busy(busy: bool) -> void:
	if _mp_host_btn != null:
		_mp_host_btn.disabled = busy
	if _mp_join_btn != null:
		_mp_join_btn.disabled = busy


## 只有握手成功才进游戏；失败就把原因留在面板上，不再进空房间
func _on_connect_result(ok: bool, message: String) -> void:
	if not _mp_joining:
		return
	_mp_joining = false
	_set_mp_busy(false)
	if ok:
		_mp_msg.text = "已连上房主，进入小城…"
		get_tree().change_scene_to_file("res://scenes/game/game.tscn")
	else:
		_mp_msg.text = message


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
	if _mp_joining:
		return
	var ip := _mp_ip.text.strip_edges()
	if ip == "":
		_mp_msg.text = "先填房主的 IP（局域网一般是 192.168.x.x）"
		return
	var port := _port_value()
	var n := _name_or_default()
	Net.my_name = n
	Net.my_color = _color_for(n)
	var err := Net.join(ip, port, n)
	if err != "":
		_mp_msg.text = err
		return
	_mp_joining = true
	_set_mp_busy(true)
	_mp_msg.text = "正在连接 %s:%d …（最多 6 秒，连不上会告诉你原因）" % [ip, port]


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


# ---------------- 内测通道 ----------------

func _build_insider_button() -> void:
	# 账号胶囊下面再挂一枚，不占菜单列表
	var button := Button.new()
	button.name = "InsiderButton"
	button.text = "内测版 · 未启用"
	UIStyle.style_button(button, 15)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -300.0
	button.offset_top = 82.0
	button.offset_right = -30.0
	button.offset_bottom = 122.0
	$UI/UIRoot.add_child(button)
	_in_button = button
	button.pressed.connect(_open_insider)
	_refresh_insider_text()


func _refresh_insider_text() -> void:
	if _in_button == null:
		return
	if Account.has_insider():
		var ver := Account.insider_version
		_in_button.text = "内测版 · v%s" % ver if ver != "" else "内测版 · 已启用"
		_in_button.add_theme_color_override("font_color", Color(0.36, 0.86, 0.78))
	else:
		_in_button.text = "内测版 · 未启用"
		_in_button.remove_theme_color_override("font_color")


func _build_insider_panel() -> void:
	_in_layer = Control.new()
	_in_layer.name = "InsiderPanel"
	_in_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_in_layer.visible = false
	$UI/UIRoot.add_child(_in_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_in_layer.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -360.0
	panel.offset_top = -256.0
	panel.offset_right = 360.0
	panel.offset_bottom = 256.0
	UIStyle.style_panel(panel, 30)
	_in_layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "内测通道"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title(title, 32)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "每周一个内测版。填上作者发来的内测版本码，这台机器就一直走内测通道；码换了要重新输。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(620.0, 44.0)
	UIStyle.style_body(tip, 15)
	tip.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	box.add_child(tip)

	_in_code = _mk_edit(box, "内测码", "XC-XXXX-XXXX")
	_in_code.max_length = 24
	_in_code.text_changed.connect(func(_t: String) -> void: _in_code.text = _in_code.text.to_upper())

	_in_state = Label.new()
	_in_state.text = ""
	_in_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_in_state.custom_minimum_size = Vector2(620.0, 22.0)
	UIStyle.style_body(_in_state, 16)
	box.add_child(_in_state)

	_in_build = Label.new()
	_in_build.text = ""
	_in_build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_in_build.custom_minimum_size = Vector2(620.0, 76.0)
	UIStyle.style_body(_in_build, 15)
	box.add_child(_in_build)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	var enter := Button.new()
	enter.text = "启用内测"
	UIStyle.style_button(enter, 16)
	enter.custom_minimum_size = Vector2(160.0, 46.0)
	enter.pressed.connect(_on_insider_enter)
	row.add_child(enter)

	var dl := Button.new()
	dl.text = "打开内测下载页"
	UIStyle.style_button(dl, 16)
	dl.custom_minimum_size = Vector2(200.0, 46.0)
	dl.pressed.connect(func() -> void: OS.shell_open("https://xcrc.pages.dev/insider"))
	row.add_child(dl)

	var copy := Button.new()
	copy.text = "复制内测包直链"
	UIStyle.style_button(copy, 16)
	copy.custom_minimum_size = Vector2(200.0, 46.0)
	copy.pressed.connect(_on_insider_copy)
	row.add_child(copy)

	var off := Button.new()
	off.text = "退出内测"
	UIStyle.style_button(off, 16)
	off.custom_minimum_size = Vector2(140.0, 46.0)
	off.pressed.connect(_on_insider_off)
	row.add_child(off)

	var close := Button.new()
	close.text = "关闭"
	UIStyle.style_button(close, 16)
	close.custom_minimum_size = Vector2(120.0, 46.0)
	close.pressed.connect(_close_insider)
	row.add_child(close)

	_in_msg = Label.new()
	_in_msg.text = ""
	_in_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_in_msg.custom_minimum_size = Vector2(620.0, 48.0)
	UIStyle.style_body(_in_msg, 15)
	box.add_child(_in_msg)

	_refresh_insider_panel()


func _refresh_insider_panel() -> void:
	if _in_state == null:
		return
	if Account.has_insider():
		_in_state.text = "当前：内测通道已启用（%s）" % (
			"v" + Account.insider_version if Account.insider_version != "" else "凭证有效")
		_in_state.add_theme_color_override("font_color", Color(0.36, 0.86, 0.78))
		_in_build.text = "这台机器会先拿内测包。正式版照旧能玩，两个版本的云存档通用。"
		_in_code.text = ""
		_in_code.placeholder_text = "已启用，换码就填新的"
	else:
		_in_state.text = "当前：正式版通道"
		_in_state.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		_in_build.text = "没有内测码就走正式版：xcrc.pages.dev 上的安装包一直是公开的，内测包只对输过码的人开放。"
	_refresh_insider_text()


func _open_insider() -> void:
	_in_msg.text = ""
	_refresh_insider_panel()
	_in_layer.visible = true
	_in_code.grab_focus()


func _close_insider() -> void:
	_in_layer.visible = false
	start_button.grab_focus()


func _on_insider_enter() -> void:
	if _in_busy:
		return
	var code: String = _in_code.text.strip_edges()
	if code == "":
		if Account.has_insider():
			_in_msg.text = "已经启用了。要换码就把新的内测码填进来。"
		else:
			_in_msg.text = "内测码是空的，先填上作者发的那串。"
		return
	_in_busy = true
	_in_msg.text = "正在验证内测码…"
	var res: Dictionary = await Account.insider_redeem(code)
	_in_busy = false
	if not bool(res.get("ok", false)):
		_in_msg.text = String(res.get("error", "内测码不对"))
		return
	var build: Dictionary = res.get("build", {})
	_in_url = ""
	var files: Dictionary = build.get("files", {}) if build.get("files") is Dictionary else {}
	var win: Dictionary = files.get("windows", {}) if files.get("windows") is Dictionary else {}
	var rel := String(win.get("url", ""))
	if rel != "":
		_in_url = "https://xcrc.pages.dev" + rel
	var ver := String(build.get("version", ""))
	_in_msg.text = "内测码通过。"
	if ver != "":
		_in_msg.text += " 这周的内测版是 v%s。" % ver
	else:
		_in_msg.text += " 这周的内测包还没放上来，出了会自动提示。"
	_refresh_insider_panel()
	await _check_update()


func _on_insider_off() -> void:
	if not Account.has_insider():
		_in_msg.text = "现在就是正式版通道。"
		return
	Account.insider_clear()
	_in_url = ""
	_in_msg.text = "已退出内测，回到正式版通道。要再进来得重新输码。"
	_refresh_insider_panel()


func _on_insider_copy() -> void:
	if _in_url == "":
		_in_msg.text = "还没拿到内测包链接，先输码验证。"
		return
	DisplayServer.clipboard_set(_in_url)
	_in_msg.text = "内测包直链已复制。这个链接带你的凭证，别公开发出去。"
