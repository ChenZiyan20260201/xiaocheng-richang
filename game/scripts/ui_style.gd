class_name UIStyle
extends RefCounted
## 统一的 UI 配色与控件样式，避免在每个场景里重复写 StyleBox。

const ACCENT := Color(0.31, 0.86, 0.78)
const ACCENT_DARK := Color(0.16, 0.55, 0.51)
const TEXT := Color(0.92, 0.94, 0.96)
const TEXT_MUTED := Color(0.62, 0.67, 0.73)
const PANEL_BG := Color(0.055, 0.065, 0.085, 0.94)
const BUTTON_BG := Color(0.11, 0.13, 0.16, 0.86)
const BUTTON_BG_HOVER := Color(0.16, 0.20, 0.24, 0.95)


static func _box(color: Color, radius: int = 8, border: int = 0, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	if border > 0:
		style.border_width_left = border
		style.border_width_top = border
		style.border_width_right = border
		style.border_width_bottom = border
		style.border_color = border_color
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


static func style_button(button: Button, font_size: int = 21) -> void:
	button.add_theme_stylebox_override("normal", _box(BUTTON_BG, 8, 1, Color(1, 1, 1, 0.10)))
	button.add_theme_stylebox_override("hover", _box(BUTTON_BG_HOVER, 8, 1, ACCENT))
	button.add_theme_stylebox_override("pressed", _box(ACCENT_DARK, 8, 1, ACCENT))
	button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), 8, 1, Color(ACCENT, 0.65)))
	button.add_theme_stylebox_override("disabled", _box(Color(0.1, 0.1, 0.1, 0.5), 8))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.03, 0.09, 0.08))
	button.add_theme_font_size_override("font_size", font_size)
	button.custom_minimum_size.y = 52


static func style_panel(control: Control, margin: int = 26) -> void:
	var style := _box(PANEL_BG, 14, 1, Color(1, 1, 1, 0.09))
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	if control is PanelContainer or control is Panel:
		control.add_theme_stylebox_override("panel", style)


static func style_title(label: Label, font_size: int = 30) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT)


static func style_body(label: Label, font_size: int = 18) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_MUTED)


static func style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.18, 0.21, 0.25)
	track.corner_radius_top_left = 3
	track.corner_radius_top_right = 3
	track.corner_radius_bottom_left = 3
	track.corner_radius_bottom_right = 3
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := track.duplicate()
	fill.bg_color = ACCENT_DARK
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
