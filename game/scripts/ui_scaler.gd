extends Control
## UI 根节点：窗口拉伸模式为 disabled（3D 按原生分辨率渲染），
## 这里按窗口高度整体缩放 UI，保证 2560×1600 等高分屏下界面不会变小。

const BASE_HEIGHT := 720.0
const MAX_SCALE := 3.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var window_size := get_viewport_rect().size
	var factor := clampf(window_size.y / BASE_HEIGHT, 1.0, MAX_SCALE)
	scale = Vector2(factor, factor)
	size = window_size / factor
