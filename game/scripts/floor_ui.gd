extends CanvasLayer
class_name FloorUI
## 电梯楼层选择：一格格按钮，1~33F。选完回调给 Neighborhood 去搬人。

signal picked(floor: int)
signal closed

var _root: Control
var _grid: GridContainer
var _title: Label
var _current := 1
var _lift: Lift = null
var _buttons := {}


func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(720, 560)
	panel.position = Vector2(-360, -280)
	UIStyle.style_panel(panel, 24)
	_root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	_title = Label.new()
	_title.text = "电梯 · 选择楼层"
	UIStyle.style_title(_title, 26)
	head.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close_btn := Button.new()
	close_btn.text = "取消 (Esc)"
	UIStyle.style_button(close_btn, 18)
	close_btn.custom_minimum_size = Vector2(150, 44)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var sub := Label.new()
	sub.name = "Sub"
	sub.text = "选一层：先关门，轿厢自己开上去，到站再开门"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.style_body(sub, 16)
	col.add_child(sub)

	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	col.add_child(_grid)

	for f in range(33, 0, -1):
		var b := Button.new()
		b.text = "%dF" % f
		UIStyle.style_button(b, 19)
		b.custom_minimum_size = Vector2(102, 52)
		b.pressed.connect(_on_pick.bind(f))
		_grid.add_child(b)
		_buttons[f] = b


func open(current_floor: int, lift: Lift = null) -> void:
	_current = current_floor
	_lift = lift
	_root.visible = true
	_title.text = "电梯 · 现在 %dF" % current_floor
	var sub := _root.find_child("Sub", true, false) as Label
	if sub != null:
		if lift != null:
			sub.text = "%s · 站好别贴门，到站先开门再出去" % lift.status_text()
		else:
			sub.text = "选一层：先关门，轿厢自己开上去，到站再开门"
	for f in _buttons.keys():
		var b: Button = _buttons[f]
		b.disabled = int(f) == current_floor
		if int(f) == current_floor:
			b.text = "%dF  现在" % f
		else:
			b.text = "%dF" % f


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	closed.emit()


func is_open() -> bool:
	return _root.visible


func _on_pick(floor: int) -> void:
	close()
	picked.emit(floor)
