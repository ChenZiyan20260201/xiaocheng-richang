extends Node3D
## 游戏主场景：应用画质设置、生成城市、放置玩家、处理暂停菜单。

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const WORLD_LAYER := 1
const BUS_LAYER := 2
const AUTO_BOARD_RADIUS := 3.8
const AUTO_EXIT_RADIUS := 1.35

@onready var sun: DirectionalLight3D = $Sun
@onready var city: Node3D = $City
@onready var transit: TransitSystem = $Transit
@onready var player: CharacterBody3D = $Player
@onready var hint_label: Label = $HUD/UIRoot/HintLabel
@onready var pause_layer: CanvasLayer = $PauseLayer
@onready var pause_panel: PanelContainer = $PauseLayer/UIRoot/Panel
@onready var settings_panel: Control = $PauseLayer/UIRoot/SettingsPanel
@onready var resume_button: Button = $PauseLayer/UIRoot/Panel/Box/ResumeButton
@onready var pause_settings_button: Button = $PauseLayer/UIRoot/Panel/Box/SettingsButton
@onready var to_menu_button: Button = $PauseLayer/UIRoot/Panel/Box/MenuButton

var _demo := false
var _demo_time := 0.0
var auto_transit := true
var _riding_bus: CityBus = null
var _prompt_cooldown := 0.0
var _door_open: Dictionary = {}


func _ready() -> void:
	sun.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
	_apply_quality()
	_build_transit()
	_spawn_player()
	_style_ui()

	resume_button.pressed.connect(_resume)
	pause_settings_button.pressed.connect(_open_settings)
	to_menu_button.pressed.connect(_to_menu)
	settings_panel.closed.connect(_on_settings_closed)
	pause_layer.visible = false

	_demo = OS.get_cmdline_user_args().has("--demo")
	if _demo:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hint_label.text = "自动演示：沿主街漫游"
	else:
		_fade_hint()


func _apply_quality() -> void:
	var q: int = Settings.quality
	city.grid_size = [4, 6, 7][q]
	city.max_height = [46.0, 62.0, 80.0][q]
	city.set_keep_clear(_stop_clear_zones())
	city.generate()
	sun.shadow_enabled = q >= 1
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if q >= 2 else Viewport.MSAA_DISABLED
	vp.msaa_2d = Viewport.MSAA_2X if q >= 2 else Viewport.MSAA_DISABLED


func _build_transit() -> void:
	transit.build(city.block_size + city.road_width, city.grid_size)


func _stop_clear_zones() -> Array:
	## 站台范围内不长楼：先按路网算出 4 个站台位置，交给城市生成器避让
	var pitch: float = city.block_size + city.road_width
	var preview := BusRoute.new()
	preview.build(pitch, city.grid_size)
	var zones: Array = []
	for info in preview.stops:
		zones.append({
			"center": info["platform"],
			"half": Vector2(5.9, 2.6),
		})
	preview.free()
	return zones


func _spawn_player() -> void:
	player.global_position = transit.spawn_position
	player.rotation = Vector3(0.0, transit.spawn_yaw, 0.0)


func _style_ui() -> void:
	UIStyle.style_body(hint_label, 18)
	for button in [resume_button, pause_settings_button, to_menu_button]:
		UIStyle.style_button(button)
	UIStyle.style_panel(pause_panel, 30)
	UIStyle.style_title($PauseLayer/UIRoot/Panel/Box/Title, 32)


func _fade_hint() -> void:
	var tween := create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(hint_label, "modulate:a", 0.0, 2.0)


func _interact() -> void:
	if get_tree().paused:
		return
	if _riding_bus != null:
		if _riding_bus.is_boardable():
			_exit_bus()
		return
	var bus: CityBus = transit.nearest_boardable_bus(player.global_position)
	if bus != null:
		_board_bus(bus)


func _board_bus(bus: CityBus) -> void:
	_riding_bus = bus
	bus.set_hull_collision(false)
	var entry: Vector3 = bus.global_transform * bus.cabin_entry_local()
	player.reparent(bus, true)
	player.global_position = entry
	# 玩家已成为车的子节点，朝向交给父节点继承，本地朝向归零（否则会叠加两次旋转，导致 W/S/A/D 全反）
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	# 车内只与公交自身碰撞：楼体、路面都不会再把人物挤出去
	player.collision_mask = BUS_LAYER
	player.set_control_enabled(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_update_prompt()


func _exit_bus() -> void:
	var bus := _riding_bus
	if bus == null:
		return
	var side: Vector3 = bus.global_transform.basis.x
	var exit_pos: Vector3 = bus.door_world_position() + side * 1.15 + Vector3(0.0, 0.30, 0.0)
	var yaw: float = atan2(-side.x, -side.z)
	player.reparent(self, true)
	player.global_position = exit_pos
	player.rotation = Vector3(0.0, yaw, 0.0)
	player.velocity = Vector3.ZERO
	player.collision_mask = WORLD_LAYER | BUS_LAYER
	player.set_control_enabled(true)
	bus.set_hull_collision(true)
	_door_open[bus] = true  # 这一站不再自动上车，免得刚下车又被吸回去
	_riding_bus = null
	_update_prompt()


func _auto_transit() -> void:
	## 车门一开，站在门口的人直接上车；车内走到门口就直接下车（不必等到站）
	if get_tree().paused or not auto_transit:
		return
	if _riding_bus != null:
		if player.global_position.distance_to(_riding_bus.door_world_position()) < AUTO_EXIT_RADIUS:
			_exit_bus()
		return
	# 每次靠站只自动上车一次；下车后不会被立刻吸回去
	for bus in transit.buses:
		if not bus.is_boardable():
			_door_open[bus] = false
			continue
		if _door_open.get(bus, false):
			continue
		if player.global_position.distance_to(bus.door_world_position()) < AUTO_BOARD_RADIUS:
			_door_open[bus] = true
			_board_bus(bus)
			return


func _update_prompt() -> void:
	if _riding_bus != null:
		if _riding_bus.is_boardable():
			hint_label.text = "已到 %s · 走到车门即可下车" % _riding_bus.current_stop_name()
		else:
			hint_label.text = "车内 · WASD 走动 · 走到车门下车 · 下一站 %s" % _riding_bus.current_stop_name()
		hint_label.modulate.a = 1.0
		return
	var bus: CityBus = transit.nearest_boardable_bus(player.global_position)
	if bus != null:
		hint_label.text = "公交车已靠站开门 · 走到车门自动上车"
		hint_label.modulate.a = 1.0
	else:
		hint_label.text = "WASD / 方向键 移动 · Shift 加速 · 空格 跳跃 · ESC 菜单"
		hint_label.modulate.a = 1.0


func _process(delta: float) -> void:
	if not _demo:
		_prompt_cooldown -= delta
		if _prompt_cooldown <= 0.0:
			_prompt_cooldown = 0.2
			_auto_transit()
			_update_prompt()
		return
	_demo_time += delta
	Input.action_press("move_up")
	var cam: Camera3D = player.get_node("Camera3D")
	cam.rotation.y = sin(_demo_time * 0.42) * 0.16
	cam.rotation.x = sin(_demo_time * 0.27) * 0.04
	if _demo_time > 7.0 and _demo_time < 10.5:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	if _demo_time > 12.0 and _demo_time < 12.35:
		Input.action_press("jump")
	else:
		Input.action_release("jump")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if settings_panel.visible:
			settings_panel.close()
		elif pause_layer.visible:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


func _pause() -> void:
	if pause_layer.visible:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	pause_layer.visible = true
	pause_panel.visible = true
	resume_button.grab_focus()


func _resume() -> void:
	settings_panel.visible = false
	get_tree().paused = false
	pause_layer.visible = false
	if not _demo:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _open_settings() -> void:
	pause_panel.visible = false
	settings_panel.open()


func _on_settings_closed() -> void:
	if pause_layer.visible:
		pause_panel.visible = true
		resume_button.grab_focus()


func _to_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file(MENU_SCENE)
