extends Control
## 屏幕左下角的虚拟摇杆：按下拖动输出 -1..1 的方向向量（左手拇指）。

signal moved(vec: Vector2)

const DEAD_ZONE := 0.14

var _active := false
var _touch_index := -1
var _knob := Vector2.ZERO
var radius := 92.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(280.0, 280.0)


func _center() -> Vector2:
	return size * 0.5


func _draw() -> void:
	var c := _center()
	draw_circle(c, radius, Color(0.05, 0.07, 0.10, 0.38))
	draw_arc(c, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.42), 2.0, true)
	draw_arc(c, radius * 0.55, 0.0, TAU, 48, Color(1, 1, 1, 0.14), 1.5, true)
	draw_circle(c + _knob, radius * 0.34, Color(0.20, 0.86, 0.78, 0.85))
	draw_arc(c + _knob, radius * 0.34, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 2.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not _active:
			_active = true
			_touch_index = t.index
			_update_knob(t.position)
		elif not t.pressed and t.index == _touch_index:
			_reset()
		accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _active and d.index == _touch_index:
			_update_knob(d.position)
		accept_event()
	elif event is InputEventMouseButton:
		# 桌面端用鼠标也能测
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_active = mb.pressed
			_touch_index = -2
			if mb.pressed:
				_update_knob(mb.position)
			else:
				_reset()
		accept_event()
	elif event is InputEventMouseMotion and _active and _touch_index == -2:
		_update_knob((event as InputEventMouseMotion).position)
		accept_event()


func _update_knob(pos: Vector2) -> void:
	var c := _center()
	var offset := pos - c
	if offset.length() > radius:
		offset = offset.normalized() * radius
	_knob = offset
	queue_redraw()
	var v := offset / radius
	if v.length() < DEAD_ZONE:
		v = Vector2.ZERO
	moved.emit(v)


func _reset() -> void:
	_active = false
	_touch_index = -1
	_knob = Vector2.ZERO
	queue_redraw()
	moved.emit(Vector2.ZERO)


func clear() -> void:
	_reset()
