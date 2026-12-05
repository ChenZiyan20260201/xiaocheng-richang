extends Node3D
class_name Neighborhood
## 地铁站旁的两个街区重做：六层住宅（玩家家，出生点）+ 33 层写字楼（33F 公司）。
## 负责：建模装配、交互点（电脑 / 电梯）、电梯换层、电脑界面。

## 家贴着「小城广场」站西侧，公司贴着「市图书馆」站东侧，两栋楼分处两个地铁站
const HOME_CENTER := Vector3(-308.0, 0.0, -84.0)
const OFFICE_CENTER := Vector3(84.0, 0.0, -84.0)

## 给城市生成器的禁建区（半宽，XZ）
const FOOTPRINTS := [
	{"center": Vector3(-304.0, 0.0, -84.0), "half": Vector2(13.6, 9.0)},   # 家 + 门前空地
	{"center": Vector3(84.0, 0.0, -88.0), "half": Vector2(16.2, 16.2)},     # 公司 + 门前广场
]

var home: HomeHouse
var office: OfficeTower
var pc_ui: PcUI
var floor_ui: FloorUI
var _player: CharacterBody3D
var _interacts: Array = []
var _fade: ColorRect
var _busy := false
var _nearest: Dictionary = {}


func build(player: CharacterBody3D) -> void:
	_player = player

	home = HomeHouse.new()
	home.name = "Home"
	home.position = HOME_CENTER
	add_child(home)
	home.build()

	office = OfficeTower.new()
	office.name = "Office"
	office.position = OFFICE_CENTER
	add_child(office)
	office.build()

	_build_fade()
	_build_interacts()

	pc_ui = PcUI.new()
	pc_ui.name = "PcUI"
	add_child(pc_ui)
	pc_ui.closed.connect(_on_ui_closed)

	floor_ui = FloorUI.new()
	floor_ui.name = "FloorUI"
	add_child(floor_ui)
	floor_ui.picked.connect(_on_floor_picked)
	floor_ui.closed.connect(_on_ui_closed)


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = 4
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.03, 0.04, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func _build_interacts() -> void:
	_interacts.clear()
	# 家里的电脑（5F 卧室书桌）
	_interacts.append({
		"pos": home.to_global(home.pc_local),
		"kind": "pc",
		"where": "家 · 卧室电脑",
		"hint": "E · 用家里的电脑（查余额 / 打字赚钱）",
	})
	# 公司里每一台工位电脑 + 老板办公室电脑（只要有屏幕的桌子都能用）
	for i in office.pc_points.size():
		var where: String = office.pc_labels[i] if i < office.pc_labels.size() else "公司 · 电脑"
		_interacts.append({
			"pos": office.to_global(office.pc_points[i]),
			"kind": "pc",
			"where": where,
			"hint": "E · 用这台电脑（查余额 / 打字赚钱）",
		})
	# 33 层的电梯呼叫点
	for f in range(1, 34):
		_interacts.append({
			"pos": office.to_global(office.elev_points[f - 1]),
			"kind": "elev",
			"floor": f,
			"hint": "E · 按电梯（选楼层）",
		})


## 出生点：家里客厅
func spawn_transform() -> Transform3D:
	var p: Vector3 = home.to_global(home.spawn_local)
	return Transform3D(Basis(Vector3.UP, PI), p)


func nearest(pos: Vector3, radius := 2.4) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius * radius
	for it in _interacts:
		var d: float = (it["pos"] as Vector3).distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = it
	return best


## 站位提示：告诉你现在在哪栋楼的第几层（不在楼里返回空串）
func zone_info(pos: Vector3) -> String:
	var lh: Vector3 = home.to_local(pos)
	if absf(lh.x) < HomeHouse.W * 0.5 - 0.3 and absf(lh.z) < HomeHouse.D * 0.5 - 0.3 \
			and lh.y > -0.6 and lh.y < HomeHouse.Y0 + HomeHouse.FH * HomeHouse.FLOORS:
		var fh: int = clampi(int(floor((lh.y - HomeHouse.Y0) / HomeHouse.FH)) + 1, 1, HomeHouse.FLOORS)
		if fh == HomeHouse.HOME_FLOOR:
			return "小城公寓 3 号楼 · 5F · 家"
		return "小城公寓 3 号楼 · %dF" % fh
	var lo: Vector3 = office.to_local(pos)
	if absf(lo.x) < OfficeTower.W * 0.5 - 0.3 and absf(lo.z) < OfficeTower.D * 0.5 - 0.3 \
			and lo.y > -0.6 and lo.y < OfficeTower.Y0 + OfficeTower.FH * OfficeTower.FLOORS:
		var fo: int = clampi(int(floor((lo.y - OfficeTower.Y0) / OfficeTower.FH)) + 1, 1, OfficeTower.FLOORS)
		if fo == OfficeTower.TOP_FLOOR:
			return "小城国际 33F · 小城科技"
		return "小城国际 · %dF" % fo
	return ""


func ui_open() -> bool:
	return (pc_ui != null and pc_ui.is_open()) or (floor_ui != null and floor_ui.is_open())


func close_ui() -> void:
	if pc_ui != null and pc_ui.is_open():
		pc_ui.close()
	elif floor_ui != null and floor_ui.is_open():
		floor_ui.close()


## 交互：返回 true 表示这一下被建筑内设施吃掉了（不要再判上车/下车）
func try_interact() -> bool:
	if _busy:
		return true
	var it: Dictionary = nearest(_player.global_position)
	if it.is_empty():
		return false
	match String(it["kind"]):
		"pc":
			_player.set_control_enabled(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			pc_ui.open(String(it["where"]))
			return true
		"elev":
			_player.set_control_enabled(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			floor_ui.open(int(it["floor"]))
			return true
	return false


func _on_ui_closed() -> void:
	if ui_open():
		return
	if not _busy:
		_player.set_control_enabled(true)
		if not _is_touch():
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_floor_picked(floor: int) -> void:
	ride_to(floor)


## 电梯换层：黑场 → 搬到目标层电梯厅 → 亮回来
func ride_to(floor: int) -> void:
	if _busy:
		return
	_busy = true
	_player.set_control_enabled(false)
	await _fade_to(1.0, 0.26)
	var target: Vector3 = office.to_global(office.elev_points[clampi(floor, 1, 33) - 1])
	_player.global_position = target + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.18).timeout
	await _fade_to(0.0, 0.30)
	_busy = false
	_on_ui_closed()


func _is_touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func _fade_to(alpha: float, sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, sec)
	await tw.finished
