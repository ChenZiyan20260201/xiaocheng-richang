extends Node3D
class_name Neighborhood
## 地铁站旁的两个街区重做：六层住宅（玩家家，出生点）+ 33 层写字楼（33F 公司）。
## 负责：建模装配、交互点（电脑 / 电梯）、电梯换层、电脑界面。

## 家贴着「小城广场」站西侧，公司贴着「市图书馆」站东侧，两栋楼分处两个地铁站
const HOME_CENTER := Vector3(-308.0, 0.0, -84.0)
const OFFICE_CENTER := Vector3(84.0, 0.0, -84.0)
## 新盘：33F 住宅塔楼在街对面，售楼处就贴在公寓北墙外、正对 8 路站台
const TOWER_CENTER := Vector3(-308.0, 0.0, -28.0)
const SALES_CENTER := Vector3(-306.0, 0.0, -73.0)

## 给城市生成器的禁建区（半宽，XZ）
const FOOTPRINTS := [
	{"center": Vector3(-304.0, 0.0, -84.0), "half": Vector2(13.6, 9.0)},   # 家 + 门前空地
	{"center": Vector3(84.0, 0.0, -88.0), "half": Vector2(16.2, 16.2)},     # 公司 + 门前广场
	{"center": Vector3(-308.0, 0.0, -28.0), "half": Vector2(17.2, 14.2)},   # 云栖里 33F + 台基
	{"center": Vector3(-306.0, 0.0, -73.0), "half": Vector2(9.4, 6.4)},     # 售楼处 + 门前广场
]

var home: HomeHouse
var office: OfficeTower
var tower: HouseTower
var sales: SalesOffice
var pc_ui: PcUI
var floor_ui: FloorUI
var house_ui: HouseUI
var _player: CharacterBody3D
var _interacts: Array = []
var _busy := false
var _active_lift: Lift = null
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

	# 新盘：售楼处 + 33F 塔楼（塔楼转 180°，入户大堂正对售楼处和 8 路站台）
	sales = SalesOffice.new()
	sales.name = "SalesOffice"
	sales.position = SALES_CENTER
	add_child(sales)
	sales.build()

	tower = HouseTower.new()
	tower.name = "HouseTower"
	tower.position = TOWER_CENTER
	tower.rotation.y = PI
	add_child(tower)
	tower.build()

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

	house_ui = HouseUI.new()
	house_ui.name = "HouseUI"
	add_child(house_ui)
	house_ui.closed.connect(_on_ui_closed)
	house_ui.view_requested.connect(_on_view_house)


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
	# 售楼处的沙盘（卖房界面）
	_interacts.append({
		"pos": sales.to_global(sales.desk_local),
		"kind": "house",
		"where": "云栖里 · 售楼处",
		"hint": "E · 看房 / 问价（168,682 元/㎡）",
	})
	# 云栖里每层的两台电梯呼叫按钮
	for f in range(1, 34):
		for lift in tower.lifts:
			_interacts.append({
				"pos": lift.to_global(Vector3(lift.cx + 1.95, lift.floor_y(f) + 0.06, 1.10)),
				"kind": "lift_call",
				"floor": f,
				"lift": lift,
				"hint": "",
			})
	for lift in tower.lifts:
		_interacts.append({
			"node": lift.panel_marker,
			"kind": "lift_in",
			"lift": lift,
			"hint": "",
		})
	# 每层两台电梯各自的呼叫按钮
	for f in range(1, 34):
		for lift in office.lifts:
			_interacts.append({
				"pos": office.to_global(Vector3(lift.cx + 1.95, office.fy(f) + 0.06, OfficeTower.CAB_Z + 0.65)),
				"kind": "lift_call",
				"floor": f,
				"lift": lift,
				"hint": "",
			})
	# 轿厢里的楼层面板（位置跟着轿厢走）
	for lift in office.lifts:
		_interacts.append({
			"node": lift.panel_marker,
			"kind": "lift_in",
			"lift": lift,
			"hint": "",
		})


## 出生点：家里客厅
func spawn_transform() -> Transform3D:
	var p: Vector3 = home.to_global(home.spawn_local)
	return Transform3D(Basis(Vector3.UP, PI), p)


func nearest(pos: Vector3, radius := 2.4) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius * radius
	for it in _interacts:
		var p: Vector3
		if it.has("node"):
			var n: Node3D = it["node"]
			if n == null or not is_instance_valid(n):
				continue
			p = n.global_position
		else:
			p = it["pos"]
		var d: float = p.distance_squared_to(pos)
		if d >= best_d:
			continue
		best_d = d
		best = it
	if best.is_empty():
		return best
	# 电梯相关的提示要按实时状态写
	var out: Dictionary = best.duplicate()
	match String(out.get("kind", "")):
		"lift_call":
			var lift: Lift = out["lift"]
			out["hint"] = "E · 按 %s 号电梯（%s）" % [lift.tag, lift.status_text()]
		"lift_in":
			var lift2: Lift = out["lift"]
			out["hint"] = "E · 轿厢面板 · 选楼层（%s）" % lift2.status_text()
	return out


## 玩家是否站在某台轿厢里（跟着轿厢动，不落账）
func lift_at(pos: Vector3) -> Lift:
	if office != null:
		for lift in office.lifts:
			if lift.contains(pos):
				return lift
	if tower != null:
		for lift in tower.lifts:
			if lift.contains(pos):
				return lift
	return null


## 站位提示：告诉你现在在哪栋楼的第几层（不在楼里返回空串）
func zone_info(pos: Vector3) -> String:
	var lh: Vector3 = home.to_local(pos)
	if absf(lh.x) < HomeHouse.W * 0.5 - 0.3 and absf(lh.z) < HomeHouse.D * 0.5 - 0.3 \
			and lh.y > -0.6 and lh.y < HomeHouse.Y0 + HomeHouse.FH * HomeHouse.FLOORS:
		var fh: int = clampi(int(floor((lh.y - HomeHouse.Y0) / HomeHouse.FH)) + 1, 1, HomeHouse.FLOORS)
		if fh == HomeHouse.HOME_FLOOR:
			return "小城公寓 3 号楼 · 5F · 家"
		return "小城公寓 3 号楼 · %dF" % fh
	var lh2: Vector3 = tower.to_local(pos)
	if absf(lh2.x) < HouseTower.W * 0.5 - 0.3 and absf(lh2.z) < HouseTower.D * 0.5 - 0.3 \
			and lh2.y > -0.6 and lh2.y < HouseTower.Y0 + HouseTower.FH * HouseTower.FLOORS:
		var ft: int = clampi(int(floor((lh2.y - HouseTower.Y0) / HouseTower.FH)) + 1, 1, HouseTower.FLOORS)
		if ft == 1:
			return "云栖里 · 1F 大堂"
		return "云栖里 · %dF · 走道" % ft
	var ls: Vector3 = sales.to_local(pos)
	if absf(ls.x) < SalesOffice.W * 0.5 - 0.2 and absf(ls.z) < SalesOffice.D * 0.5 - 0.2 \
			and ls.y > -0.6 and ls.y < SalesOffice.Y0 + SalesOffice.H:
		return "云栖里 · 售楼处"
	var lo: Vector3 = office.to_local(pos)
	if absf(lo.x) < OfficeTower.W * 0.5 - 0.3 and absf(lo.z) < OfficeTower.D * 0.5 - 0.3 \
			and lo.y > -0.6 and lo.y < OfficeTower.Y0 + OfficeTower.FH * OfficeTower.FLOORS:
		var fo: int = clampi(int(floor((lo.y - OfficeTower.Y0) / OfficeTower.FH)) + 1, 1, OfficeTower.FLOORS)
		if fo == OfficeTower.TOP_FLOOR:
			return "小城国际 33F · 小城科技"
		return "小城国际 · %dF" % fo
	return ""


func ui_open() -> bool:
	return (pc_ui != null and pc_ui.is_open()) or (floor_ui != null and floor_ui.is_open()) \
		or (house_ui != null and house_ui.is_open())


func close_ui() -> void:
	if pc_ui != null and pc_ui.is_open():
		pc_ui.close()
	elif house_ui != null and house_ui.is_open():
		house_ui.close()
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
		"house":
			_player.set_control_enabled(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			house_ui.open()
			return true
		"pc":
			_player.set_control_enabled(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			pc_ui.open(String(it["where"]))
			return true
		"lift_call":
			var lift: Lift = it["lift"]
			lift.call_to(int(it["floor"]))
			return true
		"lift_in":
			_player.set_control_enabled(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_active_lift = it["lift"]
			floor_ui.open(_active_lift.at_floor, _active_lift)
			return true
	return false


func _on_ui_closed() -> void:
	if ui_open():
		return
	if not _busy:
		_player.set_control_enabled(true)
		if not _is_touch():
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## 售楼处「上去看房」：直接把人送到那层走道（不花时间，也不算作弊——就当坐售楼处电梯上去）
func _on_view_house(floor: int) -> void:
	if tower == null:
		return
	var f: int = clampi(floor, 1, HouseTower.FLOORS)
	house_ui.close()
	_player.global_position = tower.to_global(tower.corridor_point(f))
	_player.velocity = Vector3.ZERO
	_player.set_control_enabled(true)
	if not _is_touch():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_floor_picked(floor: int) -> void:
	# 不再瞬移：让轿厢自己关门、走、到站开门
	if _active_lift != null:
		_active_lift.go(floor)
	_on_ui_closed()


func _is_touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


