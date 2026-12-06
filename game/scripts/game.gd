extends Node3D
## 游戏主场景：应用画质设置、生成城市、放置玩家、处理暂停菜单。

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const REMOTE_PLAYER := preload("res://scripts/remote_player.gd")
const WORLD_LAYER := 1
const BUS_LAYER := 2
const AUTO_BOARD_RADIUS := 1.15
const AUTO_EXIT_RADIUS := 0.85   # 只有真正站到门口才算要下车，刚上车的位置不会被判下车
const FALL_LIMIT := -26.0         # 掉到路面以下这么多就判定掉出世界，拉回站台（地铁站在 -10 左右）
const METRO_BOARD_RADIUS := 1.15
const METRO_EXIT_RADIUS := 0.85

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
var _riding_train: MetroTrain = null
var metro: MetroSystem = null
var town: Neighborhood = null
var _train_door_done: Dictionary = {}
var _ride_prev := Transform3D()
var _prompt_cooldown := 0.0
var _door_open: Dictionary = {}
var touch_ui: CanvasLayer = null
var _touch := false
var _resumed := false
var _last_timer := 0.8

# --- 联机
var _avatars := {}          # peer id -> RemotePlayer
var _net_timer := 0.0
var _world_timer := 0.0
var _roster: Label = null
var _banner: Label = null
var _banner_time := 0.0
var _chat_log: Label = null
var _chat_bg: ColorRect = null
var _chat_input: LineEdit = null
var _chat_lines: Array = []
var _chat_open := false
var _avatar_names := {}


func _ready() -> void:
	# 带位移放在玩家自身物理步之后：先让玩家走，再按车身这一帧的位移把人搬过去
	process_physics_priority = 20
	sun.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
	_apply_quality()
	_build_transit()
	_build_metro()
	_build_town()
	_spawn_player()
	_style_ui()
	_setup_touch()
	_setup_net()
	# 进城时再对齐一次云端：后台刚改完数据也能在这一步生效
	if Account.is_logged_in():
		_sync_on_enter.call_deferred()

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
		if _resumed:
			var z: String = Profile.last_zone
			hint_label.text = ("接着上次 · %s" % z) if z != "" else "接着上次的位置"
		_fade_hint()


func _apply_quality() -> void:
	var q: int = Settings.quality
	city.grid_size = [16, 20, 24][q]
	city.max_height = [58.0, 74.0, 92.0][q]
	city.cull_radius = [240.0, 290.0, 340.0][q]
	city.set_keep_clear(_stop_clear_zones())
	city.set_ground_holes(_metro_ground_holes())
	city.generate()
	city.set_cull_focus(player)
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
	# 8 路的站台也不能长楼
	var comm := BusRoute.new()
	comm.build_custom(TransitSystem.COMMUNITY_CORNERS, TransitSystem.COMMUNITY_STOPS)
	for info in comm.stops:
		zones.append({"center": info["platform"], "half": Vector2(5.9, 2.6)})
	comm.free()
	preview.free()
	# 地铁站旁的两栋新楼（家 / 公司）也整片留白
	for fp in Neighborhood.FOOTPRINTS:
		zones.append(fp)
	# 地铁站：整块街区都不长楼，做成站前广场（出入口在街区正中，不再贴着马路）
	for sx in MetroSystem.STATION_X:
		zones.append({
			"center": Vector3(float(sx), 0.0, MetroSystem.LINE_Z + 16.6),
			"half": Vector2(19.2, 19.2),
		})
	return zones


func _metro_ground_holes() -> Array:
	## 街面上给地铁出入口挖的洞（视觉与碰撞一致）
	var holes: Array = []
	for sx in MetroSystem.STATION_X:
		holes.append({
			"center": Vector2(float(sx), MetroSystem.LINE_Z + 16.6),
			"half": Vector2(5.0, 6.2),
		})
	return holes


func _build_metro() -> void:
	metro = MetroSystem.new()
	metro.name = "Metro"
	add_child(metro)
	metro.build()


func _build_town() -> void:
	## 地铁站旁的两栋楼：小城公寓 3 号楼（家）+ 小城国际（33F 公司）
	town = Neighborhood.new()
	town.name = "Neighborhood"
	add_child(town)
	town.build(player)


func _spawn_player() -> void:
	# 出生点改到「家」：小城公寓 3 号楼 5F 客厅，面朝电视墙
	var slot: int = 0
	if Net.is_online():
		slot = int(Net.my_id()) - 1
	# 单机：接着上次收工时站的位置
	if town != null and not Net.is_online() and Profile.has_last:
		var lp: Vector3 = Profile.last_pos
		if lp.y > -8.0 and lp.length() > 1.0:
			player.global_position = lp + Vector3(0.0, 0.06, 0.0)
			player.rotation = Vector3(0.0, Profile.last_yaw, 0.0)
			player.velocity = Vector3.ZERO
			_resumed = true
			return
	if town != null:
		var sp: Transform3D = town.spawn_transform()
		player.global_position = sp.origin + Vector3(float(slot % 3) * 1.1, 0.0, float(int(slot / 3.0)) * 1.1)
		player.rotation = Vector3(0.0, sp.basis.get_euler().y, 0.0)
		player.velocity = Vector3.ZERO
		return
	# 兜底：站在市图书馆站站前广场上，正对地铁出入口
	var sx: float = MetroSystem.STATION_X[1] + float(slot % 3) * 1.7
	var sz: float = MetroSystem.LINE_Z + 32.6 + float(int(slot / 3.0)) * 1.7
	player.global_position = Vector3(sx, 0.20, sz)
	player.rotation = Vector3(0.0, 0.0, 0.0)


func _style_ui() -> void:
	UIStyle.style_body(hint_label, 18)
	for button in [resume_button, pause_settings_button, to_menu_button]:
		UIStyle.style_button(button)
	UIStyle.style_panel(pause_panel, 30)
	UIStyle.style_title($PauseLayer/UIRoot/Panel/Box/Title, 32)
	_build_pause_extras()


## 暂停面板里直接给一条灵敏度滑杆 + 云端保存状态
var _sens_slider: HSlider = null
var _sens_value: Label = null
var _cloud_pull_btn: Button
var _cloud_label: Label = null
var _saving_out := false


func _build_pause_extras() -> void:
	var box: VBoxContainer = $PauseLayer/UIRoot/Panel/Box
	var row := HBoxContainer.new()
	row.name = "SensRow"
	row.add_theme_constant_override("separation", 12)
	var cap := Label.new()
	cap.text = "视角灵敏度"
	UIStyle.style_body(cap, 17)
	cap.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(cap)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 5.0
	_sens_slider.max_value = 200.0
	_sens_slider.step = 1.0
	_sens_slider.value = Settings.mouse_sensitivity * 100.0
	_sens_slider.custom_minimum_size = Vector2(150.0, 26.0)
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_sens_slider)
	_sens_value = Label.new()
	_sens_value.text = "%.2f" % Settings.mouse_sensitivity
	UIStyle.style_body(_sens_value, 16)
	_sens_value.custom_minimum_size = Vector2(52.0, 0.0)
	_sens_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_sens_value)
	box.add_child(row)
	box.move_child(row, to_menu_button.get_index())

	_cloud_label = Label.new()
	_cloud_label.name = "CloudLabel"
	_cloud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cloud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_body(_cloud_label, 14)
	_cloud_label.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	box.add_child(_cloud_label)
	box.move_child(_cloud_label, to_menu_button.get_index())

	# 「从云端覆盖本机」：后台改完数据，进来点一下就换成本机的
	_cloud_pull_btn = Button.new()
	_cloud_pull_btn.text = "用云端存档覆盖本机"
	UIStyle.style_button(_cloud_pull_btn, 14)
	_cloud_pull_btn.pressed.connect(_on_pull_cloud_pressed)
	box.add_child(_cloud_pull_btn)
	box.move_child(_cloud_pull_btn, to_menu_button.get_index())

	_sens_slider.value_changed.connect(_on_pause_sensitivity)
	_refresh_cloud_label()


func _on_pause_sensitivity(value: float) -> void:
	Settings.set_mouse_sensitivity(value / 100.0)
	if _sens_value != null:
		_sens_value.text = "%.2f" % Settings.mouse_sensitivity


func _sync_on_enter() -> void:
	var res: Dictionary = await Profile.sync_cloud()
	if String(res.get("action", "")) == "pulled":
		_refresh_from_profile()


func _on_pull_cloud_pressed() -> void:
	if not Account.is_logged_in():
		return
	_cloud_pull_btn.disabled = true
	var res: Dictionary = await Profile.force_pull_cloud()
	_cloud_pull_btn.disabled = false
	_refresh_cloud_label()
	if not bool(res.get("ok", false)):
		_cloud_pull_btn.text = String(res.get("error", "同步失败"))
	else:
		_cloud_pull_btn.text = "已换成云端存档"
		_refresh_from_profile()


## 从云端换过存档后，把界面上的钱和位置刷新一遍
func _refresh_from_profile() -> void:
	_refresh_cloud_label()
	if player != null and Profile.has_last:
		player.global_position = Profile.last_pos
		player.rotation.y = Profile.last_yaw


func _refresh_cloud_label() -> void:
	if _cloud_label == null:
		return
	if not Account.is_logged_in():
		_cloud_label.text = "未登录 · 进度只存在本机"
		return
	_cloud_label.text = Profile.cloud_text if Profile.cloud_text != "" else "云端存档 · 登录中"


func _fade_hint() -> void:
	var tween := create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(hint_label, "modulate:a", 0.0, 2.0)


func _setup_touch() -> void:
	_touch = player.is_touch_device() or OS.get_cmdline_user_args().has("--touch")
	if not _touch:
		return
	var layer := preload("res://scripts/touch_controls.gd").new()
	layer.name = "TouchControls"
	add_child(layer)
	layer.setup(player, self)
	layer.set_action_text("乘车")
	touch_ui = layer
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## 触屏按钮回调
func touch_interact() -> void:
	_interact()


func touch_menu() -> void:
	if settings_panel.visible:
		settings_panel.close()
	elif pause_layer.visible:
		_resume()
	else:
		_pause()


func _interact() -> void:
	if get_tree().paused:
		return
	if _riding_train != null:
		if _riding_train.is_boardable():
			_exit_train(_riding_train.nearest_door_world(player.global_position))
		return
	if _riding_bus != null:
		if _riding_bus.is_boardable():
			_exit_bus()
		return
	if town != null:
		if town.ui_open():
			return
		if town.try_interact():
			return
	var bus: CityBus = transit.nearest_boardable_bus(player.global_position)
	if bus != null:
		_board_bus(bus)
		return
	var board: Dictionary = metro.nearest_boarding(player.global_position, METRO_BOARD_RADIUS)
	if not board.is_empty():
		var tr: MetroTrain = board["train"]
		if not _train_door_done.get(tr, false):
			_train_door_done[tr] = true
			_board_train(tr)


func _board_bus(bus: CityBus) -> void:
	_riding_bus = bus
	# 车身外壳碰撞关掉，只留下车厢内饰（地板 / 座椅 / 墙）做碰撞
	bus.set_hull_collision(false)
	# 不把玩家 reparent 进车里：Godot 里换父节点会让角色体的物理变换失步，
	# 人会直接穿过车地板掉出世界。改成每帧按车身位移把玩家搬着走。
	player.global_position = bus.body_transform() * bus.cabin_entry_local()
	player.rotation.y = bus.rotation.y + PI  # 从前门上车站好，面朝车厢里（W 往里走）
	player.velocity = Vector3.ZERO
	_ride_prev = bus.body_transform()
	player.set_control_enabled(true)
	if not _touch:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_update_prompt()


func _exit_bus(at_world: Vector3 = Vector3.INF) -> void:
	var bus := _riding_bus
	if bus == null:
		return
	var door: Vector3 = bus.nearest_door_world(player.global_position) if at_world == Vector3.INF else at_world
	var side: Vector3 = bus.global_transform.basis.x
	# 从车门往外挪 1.15 m，落到地面高度（之前用 0.30 悬浮，体感像掉一层）
	var exit_pos: Vector3 = door + side * 1.15
	exit_pos.y = _ground_height_at(exit_pos)
	var yaw: float = atan2(-side.x, -side.z)
	player.global_position = exit_pos
	player.rotation = Vector3(0.0, yaw, 0.0)
	player.velocity = Vector3.ZERO
	player.collision_mask = WORLD_LAYER | BUS_LAYER
	player.set_control_enabled(true)
	bus.set_hull_collision(true)
	_door_open[bus] = true  # 这一站不再自动上车，免得刚下车又被吸回去
	_riding_bus = null
	_update_prompt()


func _board_train(tr: MetroTrain) -> void:
	_riding_train = tr
	player.global_position = tr.body_transform() * tr.entry_local()
	player.rotation.y = tr.rotation.y + PI
	player.velocity = Vector3.ZERO
	_ride_prev = tr.body_transform()
	player.set_control_enabled(true)
	if not _touch:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_update_prompt()


func _exit_train(at_world: Vector3 = Vector3.INF) -> void:
	var tr := _riding_train
	if tr == null:
		return
	var door: Vector3 = at_world
	if door == Vector3.INF:
		door = tr.nearest_door_world(player.global_position)
	var out_dir: Vector3 = tr.body_transform().basis.z * tr.platform_side_sign()
	var exit_pos: Vector3 = door + out_dir * 1.25
	exit_pos.y = _ground_height_at(exit_pos)
	player.global_position = exit_pos
	player.rotation = Vector3(0.0, atan2(-out_dir.x, -out_dir.z), 0.0)
	player.velocity = Vector3.ZERO
	player.collision_mask = WORLD_LAYER | BUS_LAYER
	player.set_control_enabled(true)
	_riding_train = null
	_update_prompt()


func _auto_train_exit() -> void:
	var tr := _riding_train
	var local: Vector3 = tr.cabin_local(player.global_position)
	var side: float = tr.platform_side_sign()
	var stepped_out: bool = local.z * side > MetroTrain.HALF_W + 0.02
	var fell_through: bool = local.y < -0.45
	var past_ends: bool = absf(local.x) > MetroTrain.TOTAL_LEN * 0.5 + 0.2
	if stepped_out or fell_through or past_ends:
		_exit_train(tr.nearest_door_world(player.global_position))
		return
	if not tr.is_boardable():
		return
	if _flat_distance(player.global_position, tr.nearest_door_world(player.global_position)) < METRO_EXIT_RADIUS:
		_exit_train(tr.nearest_door_world(player.global_position))


func _auto_transit() -> void:
	## 车门一开，站在门口的人直接上车；车内走到门口（或迈出车门）就直接下车（不必等到站）
	if get_tree().paused or not auto_transit:
		return
	if _riding_train != null:
		_auto_train_exit()
		return
	if _riding_bus != null:
		var bus := _riding_bus
		var local: Vector3 = bus.cabin_local(player.global_position)
		# 迈出门框（车身外表面）/ 从地板漏下去 / 跑出车厢前后端：都算下车
		var stepped_out: bool = local.x > CityBus.BODY_HW + 0.02
		var fell_through: bool = local.y < CityBus.FLOOR_Y - 0.45
		var past_ends: bool = local.z < CityBus.BODY_FRONT - 0.15 or local.z > CityBus.BODY_BACK + 0.15
		if stepped_out or fell_through or past_ends:
			_exit_bus(bus.nearest_door_world(player.global_position))
			return
		if _flat_distance(player.global_position, bus.nearest_door_world(player.global_position)) < AUTO_EXIT_RADIUS:
			if bus.is_boardable():
				_exit_bus(bus.nearest_door_world(player.global_position))
			return
		return
	# 每次靠站只自动上车一次；下车后不会被立刻吸回去
	for bus in transit.buses:
		if not bus.is_boardable():
			_door_open[bus] = false
			continue
		if _door_open.get(bus, false):
			continue
		if _flat_distance(player.global_position, bus.door_world_position()) < AUTO_BOARD_RADIUS:
			_door_open[bus] = true
			_board_bus(bus)
			return
	# 地铁：屏蔽门开着、人走到车门边就直接上车
	for tr in metro.trains:
		if not tr.is_boardable():
			_train_door_done[tr] = false
			continue
		if _train_door_done.get(tr, false):
			continue
		if _flat_distance(player.global_position, tr.nearest_door_world(player.global_position)) < METRO_BOARD_RADIUS:
			_train_door_done[tr] = true
			_board_train(tr)
			return


func _ground_height_at(pos: Vector3) -> float:
	## 下车落点取地面（站台 / 路面）高度，避免悬在半空或卡进台面
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		pos + Vector3(0.0, 1.2, 0.0), pos + Vector3(0.0, -6.0, 0.0), WORLD_LAYER,
		[player.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return 0.14
	return float(hit["position"].y) + 0.06


func _respawn_player() -> void:
	## 兜底：万一掉出世界，拉回最近的站台
	var target: Vector3 = transit.spawn_position
	if player.global_position.y < -4.0 and metro != null:
		var st: MetroStation = metro.nearest_station(player.global_position)
		if st != null:
			player.global_position = st.global_transform * Vector3(0.0, MetroStation.PLATFORM_Y + 0.1, 0.0)
			player.velocity = Vector3.ZERO
			player.collision_mask = WORLD_LAYER | BUS_LAYER
			return
	if transit.stops.size() > 0:
		var best: Node3D = transit.stops[0]
		var best_d := INF
		for stop in transit.stops:
			var d: float = player.global_position.distance_to(stop.global_position)
			if d < best_d:
				best_d = d
				best = stop
		# 站台 + 站台朝向（basis.z）外 1.2 m，就是人行道内侧
		target = best.global_position + best.global_transform.basis.z * 1.2
		target.y = best.global_position.y + 0.05
	player.global_position = target + Vector3(0.0, 0.6, 0.0)
	player.velocity = Vector3.ZERO
	player.collision_mask = WORLD_LAYER | BUS_LAYER
	hint_label.text = "脚下打了个滑 · 已回到最近的站台"
	hint_label.modulate.a = 1.0


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _update_gates() -> void:
	## 走到闸机前自动开闸，离开后合上
	if metro == null or _riding_train != null:
		return
	for st in metro.stations:
		var local: Vector3 = st.to_local(player.global_position)
		var near: bool = absf(local.z - 7.4) < 2.6 and absf(local.x) < 6.4 \
			and local.y > MetroStation.CONCOURSE_Y - 0.6 and local.y < MetroStation.CONCOURSE_Y + 2.2
		st.open_gates(near)


func _update_prompt() -> void:
	if touch_ui != null:
		touch_ui.set_action_text("下车" if (_riding_bus != null or _riding_train != null) else "乘车")
	if _riding_train != null:
		var tr := _riding_train
		if tr.is_boardable():
			hint_label.text = "已到 %s · 走到车门即可下车" % tr.current_stop_name()
		else:
			hint_label.text = "地铁 1 号线 · 下一站 %s · 走到车门下车" % tr.next_stop_name()
		hint_label.modulate.a = 1.0
		return
	if _riding_bus != null:
		if _riding_bus.is_boardable():
			hint_label.text = "已到 %s · 走到车门即可下车" % _riding_bus.current_stop_name()
		else:
			hint_label.text = ("车内 · 摇杆走动 · 走到车门下车 · 下一站 %s" if _touch else "车内 · WASD 走动 · 走到车门下车 · 下一站 %s") % _riding_bus.current_stop_name()
		hint_label.modulate.a = 1.0
		return
	var zone: String = town.zone_info(player.global_position) if town != null else ""
	if town != null:
		var lift: Lift = town.lift_at(player.global_position)
		if lift != null:
			hint_label.text = "%s · E 选楼层 · 运行中扶好" % lift.status_text()
			hint_label.modulate.a = 1.0
			return
		if town.ui_open():
			hint_label.text = "电脑已开机 · 查余额 / 打字赚钱 · Esc 关机"
			hint_label.modulate.a = 1.0
			return
		var hit: Dictionary = town.nearest(player.global_position)
		if not hit.is_empty():
			hint_label.text = String(hit["hint"])
			hint_label.modulate.a = 1.0
			return
	var bus: CityBus = transit.nearest_boardable_bus(player.global_position)
	var st: MetroStation = metro.nearest_station(player.global_position) if metro != null else null
	if bus != null:
		hint_label.text = "公交车已靠站开门 · 走到车门自动上车"
		hint_label.modulate.a = 1.0
	elif st != null and player.global_position.y < -6.0 and player.global_position.y > -11.0:
		if st.screen_doors_open():
			hint_label.text = "%s站 · 屏蔽门已打开 · 走到车门上车" % st.station_name
		else:
			hint_label.text = "%s站 · 屏蔽门关闭 · 列车进站后自动开门" % st.station_name
		hint_label.modulate.a = 1.0
	elif zone != "":
		hint_label.text = "%s · 电梯厅按 E 呼叫，进轿厢再按 E 选楼层" % zone
		hint_label.modulate.a = 1.0
	else:
		hint_label.text = "摇杆移动 · 右侧拖动转视角 · 跳 / 跑 / 乘车" if _touch else "WASD / 方向键 移动 · Shift 加速 · 空格 跳跃 · ESC 菜单"
		hint_label.modulate.a = 1.0


func _physics_process(delta: float) -> void:
	_net_tick(delta)
	## 乘车时按车身这一帧的位移/转向带着玩家走（代替 reparent，物理不会失步）
	var rider: Node = _riding_train if _riding_train != null else _riding_bus
	if rider == null:
		_ride_prev = Transform3D()
		return
	var now: Transform3D = rider.body_transform()
	if _ride_prev == Transform3D():
		_ride_prev = now
		return
	player.global_transform = (now * _ride_prev.affine_inverse()) * player.global_transform
	_ride_prev = now


# ---------------------------------------------------------------- 联机
func _setup_net() -> void:
	_build_net_ui()
	if not Net.is_online():
		_update_roster()
		return
	Net.players_changed.connect(_sync_avatars)
	Net.state_received.connect(_on_remote_state)
	Net.world_received.connect(_on_world)
	Net.notice.connect(_on_net_notice)
	Net.chat_received.connect(_on_chat)
	_sync_avatars()


func _net_tick(delta: float) -> void:
	if not Net.is_online():
		return
	_net_timer -= delta
	if _net_timer <= 0.0:
		_net_timer = 0.05
		var v: float = Vector2(player.velocity.x, player.velocity.z).length()
		Net.send_state(player.global_position, player.rotation.y, v > 0.4)
	if Net.mode == "host":
		_world_timer -= delta
		if _world_timer <= 0.0:
			_world_timer = 1.5
			Net.push_world(_world_snapshot())


func _world_snapshot() -> Dictionary:
	var trains: Array = []
	if metro != null:
		for tr in metro.trains:
			trains.append([tr.x, tr.speed, tr.state, tr.dwell_timer, tr.stop_index, int(tr.dir)])
	var buses: Array = []
	for b in transit.buses:
		buses.append([b.arc_position, b.speed, b.state, b.dwell_timer, b.next_stop])
	return {"t": trains, "b": buses}


func _on_world(data: Dictionary) -> void:
	var trains: Array = data.get("t", [])
	if metro != null:
		for i in mini(trains.size(), metro.trains.size()):
			var tr: MetroTrain = metro.trains[i]
			var s: Array = trains[i]
			var dx: float = float(s[0]) - tr.x
			if absf(dx) > 0.8:
				tr.x = float(s[0])
			else:
				tr.x += dx * 0.4
			tr.speed = float(s[1])
			tr.state = String(s[2])
			tr.dwell_timer = maxf(float(s[3]), 0.0)
			tr.stop_index = int(s[4])
	var buses: Array = data.get("b", [])
	for i in mini(buses.size(), transit.buses.size()):
		var b: CityBus = transit.buses[i]
		var s2: Array = buses[i]
		var da: float = float(s2[0]) - b.arc_position
		if absf(da) > 2.0:
			b.arc_position = float(s2[0])
		else:
			b.arc_position += da * 0.4
		b.speed = float(s2[1])
		b.state = String(s2[2])
		b.dwell_timer = maxf(float(s2[3]), 0.0)
		b.next_stop = int(s2[4])


func _on_remote_state(id: int, pos: Vector3, yaw: float, moving: bool) -> void:
	if int(id) == Net.my_id():
		return
	var rp = _avatars.get(id)
	if rp == null:
		_sync_avatars()
		rp = _avatars.get(id)
	if rp != null:
		rp.apply_state(pos, yaw, moving)


func _sync_avatars() -> void:
	var mine: int = Net.my_id()
	# 进出房间的提示行
	for id in Net.players.keys():
		if int(id) == mine:
			continue
		if not _avatar_names.has(id):
			_avatar_names[id] = String(Net.players[id].get("name", "玩家"))
			_push_chat("· %s 加入了房间" % String(_avatar_names[id]))
	for id in _avatar_names.keys():
		if not Net.players.has(id):
			_push_chat("· %s 离开了房间" % String(_avatar_names[id]))
			_avatar_names.erase(id)
	if OS.has_environment("NETDEBUG"):
		print("[game] sync_avatars players=", Net.players, " avatars=", _avatars.keys())
	for id in Net.players.keys():
		if int(id) == mine:
			continue
		if not _avatars.has(id):
			var rp: Node3D = REMOTE_PLAYER.new()
			rp.name = "Remote%d" % int(id)
			add_child(rp)
			var info: Dictionary = Net.players[id]
			rp.setup(String(info.get("name", "玩家")), Color(info.get("color", Color.WHITE)))
			rp.apply_state(player.global_position + Vector3(1.2, 0.0, 1.2), 0.0, false, true)
			_avatars[id] = rp
	for id in _avatars.keys():
		if not Net.players.has(id):
			_avatars[id].queue_free()
			_avatars.erase(id)
		else:
			_avatars[id].set_name_text(String(Net.players[id].get("name", "玩家")))
	_update_roster()


func _build_net_ui() -> void:
	var root: Control = $HUD/UIRoot
	_roster = Label.new()
	_roster.name = "NetRoster"
	_roster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_roster.position = Vector2(18.0, 14.0)
	_roster.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	_roster.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	_roster.add_theme_constant_override("shadow_offset_y", 2)
	_roster.add_theme_font_size_override("font_size", 16)
	_roster.visible = Net.is_online()
	root.add_child(_roster)

	_banner = Label.new()
	_banner.name = "NetBanner"
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-260.0, 78.0)
	_banner.size = Vector2(520.0, 40.0)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 20)
	_banner.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_banner.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	_banner.add_theme_constant_override("shadow_offset_y", 2)
	_banner.modulate.a = 0.0
	root.add_child(_banner)

	# 左下角聊天记录（垫一层半透明底，防止压在亮地面上看不清）
	_chat_bg = ColorRect.new()
	_chat_bg.name = "NetChatBg"
	_chat_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_chat_bg.position = Vector2(8.0, -318.0)
	_chat_bg.size = Vector2(580.0, 166.0)
	_chat_bg.color = Color(0.03, 0.05, 0.08, 0.42)
	_chat_bg.visible = false
	root.add_child(_chat_bg)

	_chat_log = Label.new()
	_chat_log.name = "NetChat"
	_chat_log.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_chat_log.position = Vector2(20.0, -310.0)
	_chat_log.size = Vector2(556.0, 150.0)
	_chat_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_log.add_theme_font_size_override("font_size", 17)
	_chat_log.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_chat_log.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_chat_log.add_theme_constant_override("shadow_offset_y", 2)
	_chat_log.visible = Net.is_online()
	root.add_child(_chat_log)

	# 聊天输入框（按回车 / 点按钮才出现）
	_chat_input = LineEdit.new()
	_chat_input.name = "NetChatInput"
	_chat_input.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_chat_input.position = Vector2(-300.0, -140.0)
	_chat_input.size = Vector2(600.0, 46.0)
	_chat_input.placeholder_text = "回车发送 · Esc 取消"
	_chat_input.max_length = 120
	_chat_input.add_theme_font_size_override("font_size", 18)
	_chat_input.visible = false
	_chat_input.text_submitted.connect(_on_chat_submit)
	root.add_child(_chat_input)

	# 触屏 / 鼠标也能开聊天
	var chat_btn := Button.new()
	chat_btn.name = "NetChatButton"
	chat_btn.text = "聊天"
	chat_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	chat_btn.position = Vector2(-116.0, 12.0)
	chat_btn.size = Vector2(96.0, 40.0)
	chat_btn.add_theme_font_size_override("font_size", 17)
	chat_btn.visible = Net.is_online()
	chat_btn.pressed.connect(_open_chat)
	root.add_child(chat_btn)


func _update_roster() -> void:
	if _roster == null:
		return
	_roster.visible = Net.is_online()
	if not Net.is_online():
		_roster.text = ""
		return
	var mine: int = Net.my_id()
	var lines: Array = []
	var role: String = "房主" if Net.mode == "host" else "玩家"
	lines.append("联机中 · %s · %d 人" % [role, Net.players.size()])
	for id in Net.players.keys():
		var info: Dictionary = Net.players[id]
		var tag: String = "（你）" if int(id) == mine else ""
		lines.append("● %s%s" % [String(info.get("name", "玩家")), tag])
	if Net.mode == "host":
		lines.append("给我朋友：%s:%d" % [Net.local_ip(), Net.PORT])
	_roster.text = "\n".join(lines)


func _open_chat() -> void:
	if _chat_input == null or not Net.is_online() or _chat_open:
		return
	_chat_open = true
	_chat_input.visible = true
	_chat_input.text = ""
	_chat_input.grab_focus()
	player.set_control_enabled(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_chat() -> void:
	if _chat_input == null:
		return
	_chat_open = false
	_chat_input.visible = false
	_chat_input.release_focus()
	player.set_control_enabled(true)
	if not _touch:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_chat_submit(text: String) -> void:
	var clean: String = text.strip_edges()
	if clean != "":
		Net.send_chat(clean)
	_close_chat()


func _on_chat(id: int, text: String) -> void:
	var who := "玩家"
	if Net.players.has(id):
		who = String(Net.players[id].get("name", "玩家"))
	_push_chat("%s：%s" % [who, text])


func _push_chat(line: String) -> void:
	if _chat_log == null:
		return
	_chat_lines.append(line)
	while _chat_lines.size() > 7:
		_chat_lines.pop_front()
	_chat_log.text = "\n".join(_chat_lines)
	_chat_log.modulate.a = 1.0
	if _chat_bg != null:
		_chat_bg.visible = true


func _on_net_notice(text: String) -> void:
	if _banner == null:
		return
	_banner.text = text
	_banner.modulate.a = 1.0
	_banner_time = 4.0
	_update_roster()


func _process_net(delta: float) -> void:
	if _banner == null:
		return
	if _banner_time > 0.0:
		_banner_time -= delta
		if _banner_time <= 0.0:
			var tw := create_tween()
			tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


func _process(delta: float) -> void:
	_process_net(delta)
	if not _demo:
		if _riding_bus == null and player.global_position.y < FALL_LIMIT:
			_respawn_player()
		_prompt_cooldown -= delta
		if _prompt_cooldown <= 0.0:
			_prompt_cooldown = 0.2
			_auto_transit()
			_update_prompt()
			_update_gates()
		_last_timer -= delta
		if _last_timer <= 0.0:
			_last_timer = 0.8
			_track_last()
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
	# 电脑 / 电梯面板打开时，只吃 Esc，其它按键不进游戏
	if town != null and town.ui_open():
		if event.is_action_pressed("ui_cancel"):
			town.close_ui()
		get_viewport().set_input_as_handled()
		return
	# 联机聊天：回车 / T 开输入框，Esc 关掉
	if Net.is_online() and event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if _chat_open and key == KEY_ESCAPE:
			_close_chat()
			get_viewport().set_input_as_handled()
			return
		if not _chat_open and (key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_T):
			_open_chat()
			get_viewport().set_input_as_handled()
			return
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


## 记住当前站位：站得稳、不在车/轿厢里才记，免得下次出生在半空
func _track_last() -> void:
	if town == null or _demo:
		return
	if _riding_bus != null or _riding_train != null:
		return
	if town.lift_at(player.global_position) != null:
		return
	if not player.is_on_floor():
		return
	var p: Vector3 = player.global_position
	if p.y < -8.0:
		return
	Profile.note_last(p, player.rotation.y, town.zone_info(p))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_instance_valid(Profile) and town != null and not _demo:
			_track_last()
			Profile.save_profile()


func _pause() -> void:
	if pause_layer.visible:
		return
	_track_last()
	Profile.save_profile()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	pause_layer.visible = true
	pause_panel.visible = true
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(Settings.mouse_sensitivity * 100.0)
	if _sens_value != null:
		_sens_value.text = "%.2f" % Settings.mouse_sensitivity
	_refresh_cloud_label()
	resume_button.grab_focus()


func _resume() -> void:
	settings_panel.visible = false
	get_tree().paused = false
	pause_layer.visible = false
	if not _demo and not _touch:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _open_settings() -> void:
	pause_panel.visible = false
	settings_panel.open()


func _on_settings_closed() -> void:
	if pause_layer.visible:
		pause_panel.visible = true
		resume_button.grab_focus()


func _to_menu() -> void:
	if _saving_out:
		return
	_saving_out = true
	_track_last()
	Profile.save_profile()
	var title: Label = $PauseLayer/UIRoot/Panel/Box/Title
	for b in [resume_button, pause_settings_button, to_menu_button]:
		b.disabled = true
	if Account.is_logged_in():
		title.text = "正在保存到云端…"
		_refresh_cloud_label()
		var res: Dictionary = await Profile.push_cloud()
		_refresh_cloud_label()
		if not bool(res.get("ok", false)):
			title.text = "云端没存上，已存本机"
			await get_tree().create_timer(0.9).timeout
	else:
		title.text = "已保存到本机"
		await get_tree().create_timer(0.4).timeout
	Net.leave()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file(MENU_SCENE)
