extends Control
## 设置面板：主音量 / 鼠标灵敏度 / 全屏 / 画质，改动即时生效并写入配置文件。

signal closed

@onready var volume_slider: HSlider = $Margin/Box/VolumeRow/VolumeSlider
@onready var volume_value: Label = $Margin/Box/VolumeRow/VolumeValue
@onready var sens_slider: HSlider = $Margin/Box/SensRow/SensSlider
@onready var sens_value: Label = $Margin/Box/SensRow/SensValue
@onready var fullscreen_check: CheckButton = $Margin/Box/FullRow/FullCheck
@onready var quality_option: OptionButton = $Margin/Box/QualityRow/QualityOption
@onready var res_option: OptionButton = $Margin/Box/ResRow/ResOption
@onready var close_button: Button = $Margin/Box/CloseButton
@onready var title_label: Label = $Margin/Box/Title

var _syncing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIStyle.style_panel(self, 26)
	UIStyle.style_title(title_label, 30)
	UIStyle.style_button(close_button)
	quality_option.clear()
	for q in ["低", "中", "高"]:
		quality_option.add_item(q)
	res_option.clear()
	for res in Settings.RESOLUTIONS:
		res_option.add_item("%d × %d" % [res.x, res.y])
	_sync_from_settings()

	volume_slider.value_changed.connect(_on_volume_changed)
	sens_slider.value_changed.connect(_on_sens_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	quality_option.item_selected.connect(_on_quality_selected)
	res_option.item_selected.connect(_on_resolution_selected)
	close_button.pressed.connect(close)
	visible = false


func open() -> void:
	_sync_from_settings()
	visible = true
	close_button.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _sync_from_settings() -> void:
	_syncing = true
	volume_slider.value = Settings.master_volume * 100.0
	sens_slider.value = Settings.mouse_sensitivity * 100.0
	fullscreen_check.button_pressed = Settings.fullscreen
	quality_option.selected = Settings.quality
	_sync_resolution_option()
	res_option.disabled = Settings.fullscreen
	_update_labels()
	_syncing = false


func _sync_resolution_option() -> void:
	var index := _resolution_index(Settings.resolution)
	if index < 0:
		# 配置文件里的自定义分辨率不在列表内：临时插入一项
		res_option.add_item(Settings.resolution_text())
		index = res_option.item_count - 1
	res_option.selected = index


func _resolution_index(res: Vector2i) -> int:
	for i in Settings.RESOLUTIONS.size():
		if Settings.RESOLUTIONS[i] == res:
			return i
	return -1


func _selected_resolution() -> Vector2i:
	var index := res_option.selected
	if index >= 0 and index < Settings.RESOLUTIONS.size():
		return Settings.RESOLUTIONS[index]
	return Settings.resolution


func _update_labels() -> void:
	volume_value.text = "%d%%" % int(round(volume_slider.value))
	sens_value.text = "%.2f" % (sens_slider.value / 100.0)


func _on_volume_changed(value: float) -> void:
	_update_labels()
	if _syncing:
		return
	Settings.set_master_volume(value / 100.0)


func _on_sens_changed(_value: float) -> void:
	_update_labels()
	if _syncing:
		return
	Settings.set_mouse_sensitivity(sens_slider.value / 100.0)


func _on_fullscreen_toggled(pressed: bool) -> void:
	res_option.disabled = pressed
	if _syncing:
		return
	Settings.set_fullscreen(pressed)


func _on_resolution_selected(index: int) -> void:
	if _syncing:
		return
	if index >= 0 and index < Settings.RESOLUTIONS.size():
		Settings.set_resolution(Settings.RESOLUTIONS[index])


func _on_quality_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_quality(index)
