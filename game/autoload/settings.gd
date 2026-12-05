extends Node
## 全局设置：主音量、鼠标灵敏度、全屏、画质。持久化到 user://settings.cfg

const CONFIG_PATH := "user://settings.cfg"

## 可选的窗口分辨率（宽 × 高）
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(2560, 1600),
	Vector2i(3200, 1800),
	Vector2i(3840, 2160),
]

var master_volume := 0.8
var mouse_sensitivity := 0.35
var fullscreen := false
var quality := 1  # 0=低 1=中 2=高
var resolution := Vector2i(1280, 720)


func _ready() -> void:
	load_settings()
	apply_audio()
	apply_mobile_display()
	apply_display()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse_sensitivity", mouse_sensitivity)), 0.05, 2.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	quality = clampi(int(cfg.get_value("video", "quality", quality)), 0, 2)
	var w := int(cfg.get_value("video", "width", resolution.x))
	var h := int(cfg.get_value("video", "height", resolution.y))
	resolution = Vector2i(maxi(w, 640), maxi(h, 360))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "width", resolution.x)
	cfg.set_value("video", "height", resolution.y)
	cfg.save(CONFIG_PATH)


func apply_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.001)


func apply_mobile_display() -> void:
	# 手机上按 1280x720 的逻辑分辨率等比缩放 UI，避免高 DPI 屏幕元素过小
	if not OS.has_feature("mobile"):
		return
	var win := get_window()
	if win == null:
		return
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	win.content_scale_size = Vector2i(1280, 720)


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):  # 手机上窗口尺寸由系统管理
		return
	var win := get_window()
	if win == null:
		return
	if fullscreen:
		if win.mode != Window.MODE_FULLSCREEN:
			win.mode = Window.MODE_FULLSCREEN
		return
	if win.mode != Window.MODE_WINDOWED:
		win.mode = Window.MODE_WINDOWED
	if win.size != resolution:
		win.size = resolution
		_center_window(win)


func _center_window(win: Window) -> void:
	var screen := DisplayServer.screen_get_size(win.current_screen)
	if screen.x <= 0 or screen.y <= 0:
		return
	var pos := (screen - resolution) / 2
	win.position = Vector2i(maxi(pos.x, 0), maxi(pos.y, 0))


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.05, 2.0)
	save_settings()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_display()
	save_settings()


func set_resolution(value: Vector2i) -> void:
	resolution = Vector2i(maxi(value.x, 640), maxi(value.y, 360))
	apply_display()
	save_settings()


func resolution_text() -> String:
	return "%d × %d" % [resolution.x, resolution.y]


func set_quality(value: int) -> void:
	quality = clampi(value, 0, 2)
	save_settings()


func quality_name() -> String:
	return ["低", "中", "高"][clampi(quality, 0, 2)]
