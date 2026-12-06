extends CanvasLayer
class_name HouseUI
## 售楼处界面：选楼层 / 选房号、看单价与总价、看房传送、下单买房。

signal closed
signal view_requested(floor: int)

const UNIT_PRICE := 168682          # 元/㎡（用户定的价）
const UNIT_AREA := 133              # 每户建筑面积
const FLOOR_MIN := 2
const FLOOR_MAX := 33

var _root: Control
var _floor_spin: SpinBox
var _unit_btns: Array[Button] = []
var _price_label: Label
var _area_label: Label
var _unit_label: Label
var _money_label: Label
var _status_label: Label
var _msg_label: Label
var _buy_btn: Button
var _view_btn: Button
var _unit := 1


func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.name = "HouseRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(920, 610)
	panel.position = Vector2(-460, -305)
	UIStyle.style_panel(panel, 26)
	_root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	# 标题
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var title := Label.new()
	title.text = "小城 · 云栖里 　售楼处"
	UIStyle.style_title(title, 26)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "离开 (Esc)"
	UIStyle.style_button(close_btn, 18)
	close_btn.custom_minimum_size = Vector2(140, 44)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var sub := Label.new()
	sub.text = "33 层住宅 · 两梯两户 · 每层 4 户 · 2026 现房　|　均价 ¥168,682/㎡"
	UIStyle.style_body(sub, 16)
	col.add_child(sub)

	col.add_child(HSeparator.new())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	# ---------------- 左：选房
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(390, 0)
	body.add_child(left)

	var fl_row := HBoxContainer.new()
	fl_row.add_theme_constant_override("separation", 10)
	left.add_child(fl_row)
	var fl_lab := Label.new()
	fl_lab.text = "楼层"
	UIStyle.style_body(fl_lab, 17)
	fl_lab.custom_minimum_size = Vector2(60, 0)
	fl_row.add_child(fl_lab)
	_floor_spin = SpinBox.new()
	_floor_spin.min_value = FLOOR_MIN
	_floor_spin.max_value = FLOOR_MAX
	_floor_spin.step = 1
	_floor_spin.value = 18
	_floor_spin.custom_minimum_size = Vector2(150, 44)
	_floor_spin.value_changed.connect(func(_v): _refresh())
	fl_row.add_child(_floor_spin)
	var fl_hint := Label.new()
	fl_hint.text = "2–33F 全现房"
	UIStyle.style_body(fl_hint, 14)
	fl_row.add_child(fl_hint)

	var u_lab := Label.new()
	u_lab.text = "房号（每层 4 户：01 朝南、02 朝南、03 朝北、04 朝北）"
	UIStyle.style_body(u_lab, 15)
	left.add_child(u_lab)
	var u_row := HBoxContainer.new()
	u_row.add_theme_constant_override("separation", 10)
	left.add_child(u_row)
	for i in 4:
		var b := Button.new()
		b.text = "0%d" % (i + 1)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(84, 52)
		UIStyle.style_button(b, 20)
		b.pressed.connect(_pick_unit.bind(i + 1))
		u_row.add_child(b)
		_unit_btns.append(b)

	# 房源卡
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStyle.style_panel(card, 18)
	left.add_child(card)
	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 8)
	card.add_child(ccol)
	_unit_label = Label.new()
	_unit_label.text = "18F · 1801"
	UIStyle.style_title(_unit_label, 32)
	ccol.add_child(_unit_label)
	_area_label = Label.new()
	_area_label.text = "建筑面积 133 ㎡"
	UIStyle.style_body(_area_label, 17)
	ccol.add_child(_area_label)
	_price_label = Label.new()
	_price_label.text = "¥ 22,434,706"
	_price_label.add_theme_font_size_override("font_size", 40)
	_price_label.add_theme_color_override("font_color", UIStyle.ACCENT)
	ccol.add_child(_price_label)
	var note := Label.new()
	note.text = "单价 ¥168,682/㎡ × 133 ㎡ = 总价（含精装）"
	UIStyle.style_body(note, 14)
	ccol.add_child(note)

	# ---------------- 右：我的情况
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)

	var mine := PanelContainer.new()
	UIStyle.style_panel(mine, 18)
	right.add_child(mine)
	var mcol := VBoxContainer.new()
	mcol.add_theme_constant_override("separation", 8)
	mine.add_child(mcol)
	var mtitle := Label.new()
	mtitle.text = "我的账户"
	UIStyle.style_body(mtitle, 16)
	mcol.add_child(mtitle)
	_money_label = Label.new()
	_money_label.text = "¥ 0"
	_money_label.add_theme_font_size_override("font_size", 38)
	_money_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	mcol.add_child(_money_label)
	_status_label = Label.new()
	_status_label.text = "尚未购房"
	UIStyle.style_body(_status_label, 16)
	mcol.add_child(_status_label)

	var tip := Label.new()
	tip.text = "按 ¥1/分钟算，全款要 2,243 万分钟，也就是 37.4 万小时。\n价格照你定的挂，买不起就先上来看看房。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(tip, 14)
	right.add_child(tip)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	_msg_label = Label.new()
	_msg_label.text = ""
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(_msg_label, 15)
	right.add_child(_msg_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	right.add_child(btn_row)
	_view_btn = Button.new()
	_view_btn.text = "上去看房（免费）"
	UIStyle.style_button(_view_btn, 19)
	_view_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_btn.pressed.connect(_on_view)
	btn_row.add_child(_view_btn)
	_buy_btn = Button.new()
	_buy_btn.text = "全款买下"
	UIStyle.style_button(_buy_btn, 19)
	_buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_btn.pressed.connect(_on_buy)
	btn_row.add_child(_buy_btn)

	_pick_unit(1)


func open() -> void:
	_root.visible = true
	if Profile.house_floor > 0:
		_floor_spin.value = clampi(Profile.house_floor, FLOOR_MIN, FLOOR_MAX)
		_pick_unit(clampi(Profile.house_unit, 1, 4))
	_msg_label.text = ""
	_refresh()


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	closed.emit()


func is_open() -> bool:
	return _root.visible


func _pick_unit(u: int) -> void:
	_unit = u
	for i in _unit_btns.size():
		_unit_btns[i].button_pressed = (i + 1 == u)
	_refresh()


func _floor() -> int:
	return int(_floor_spin.value)


func _price() -> int:
	return UNIT_PRICE * UNIT_AREA


func _refresh() -> void:
	var f := _floor()
	_unit_label.text = "%dF · %d0%d" % [f, f, _unit]
	_area_label.text = "建筑面积 %d ㎡ · 三室两厅 · %s" % [UNIT_AREA, "南向" if _unit <= 2 else "北向"]
	_price_label.text = "¥ " + _group(_price())
	_money_label.text = "¥ " + _group(int(Profile.money))
	if Profile.house_floor > 0:
		_status_label.text = "已购：%dF · %d0%d　（这一套已经是你的）" % [Profile.house_floor, Profile.house_floor, Profile.house_unit]
		var mine := Profile.house_floor == f and Profile.house_unit == _unit
		_buy_btn.disabled = true
		_buy_btn.text = "已购此套" if mine else "已有一套（限购一套）"
	else:
		_status_label.text = "尚未购房 · 可购一套"
		var enough := int(Profile.money) >= _price()
		_buy_btn.disabled = not enough
		_buy_btn.text = "全款买下" if enough else "余额不足"
		if not enough:
			var gap: float = float(_price() - int(Profile.money)) / 60.0
			_msg_label.text = "还差 ¥%s（按 ¥1/分钟要 %s 小时，约 %.1f 年）" % [
				_group(_price() - int(Profile.money)), _group(int(ceil(gap))), gap / 8760.0]


func _on_buy() -> void:
	if Profile.house_floor > 0:
		_msg_label.text = "你已经有房了，先住着。"
		return
	var f := _floor()
	var p := _price()
	if int(Profile.money) < p:
		_msg_label.text = "钱不够，先回去打工。"
		_refresh()
		return
	if Profile.buy_house(f, _unit, p):
		_msg_label.text = "成交！%dF · %d0%d 归你了，合同已存档。" % [f, f, _unit]
		_refresh()


func _on_view() -> void:
	view_requested.emit(_floor())


func _group(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
