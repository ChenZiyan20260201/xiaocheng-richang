extends Node3D
class_name TransitSystem
## 公交系统：生成环线、站台与车辆，并给游戏提供出生点与最近可上车判断。

const BUS_COUNT := 4

var route: BusRoute
var stops: Array[BusStop] = []
var buses: Array[CityBus] = []
var spawn_position := Vector3.ZERO
var spawn_yaw := 0.0

var _live_timer := 0.0


func build(pitch: float, grid_size: int = 7) -> void:
	for child in get_children():
		child.queue_free()
	stops.clear()
	buses.clear()

	route = BusRoute.new()
	route.name = "BusRoute"
	add_child(route)
	route.build(pitch, grid_size)

	var names: Array[String] = []
	for info in route.stops:
		names.append(info["name"])

	for i in route.stops.size():
		var info: Dictionary = route.stops[i]
		var stop := BusStop.new()
		stop.name = "BusStop%d" % i
		stop.position = info["platform"]
		var facing: Vector3 = info["facing"]
		stop.rotation.y = atan2(facing.x, facing.z)
		add_child(stop)
		stop.setup(info["name"], info["code"], names, i)
		stops.append(stop)

	var spacing: float = route.total_length / float(BUS_COUNT)
	for i in BUS_COUNT:
		var bus := CityBus.new()
		bus.name = "Bus%d" % i
		add_child(bus)
		bus.setup(route, spacing * float(i) + 8.0)
		bus.add_to_group("buses")
		buses.append(bus)

	# 出生点：0 号站台靠路缘处，面朝站牌方向（车在左手边）
	var platform: Vector3 = route.stops[0]["platform"]
	var facing: Vector3 = route.stops[0]["facing"]
	var stop_yaw: float = atan2(facing.x, facing.z)
	var along := Vector3(cos(stop_yaw), 0.0, -sin(stop_yaw))
	spawn_position = platform + facing * 1.2 - along * 2.2
	spawn_position.y = 0.12
	spawn_yaw = atan2(-along.x, -along.z) - 0.42


func _process(delta: float) -> void:
	if route == null or stops.is_empty():
		return
	_live_timer -= delta
	if _live_timer > 0.0:
		return
	_live_timer = 0.25
	_refresh_live_boards()


func _refresh_live_boards() -> void:
	var total := maxf(route.total_length, 0.001)
	for i in stops.size():
		var stop := stops[i]
		if stop == null:
			continue
		var stop_arc: float = route.stops[i]["arc"]
		var best_gap := INF
		var second_gap := INF
		var here := false
		for bus in buses:
			var gap := fposmod(stop_arc - bus.arc_position, total)
			if bus.state == "dwell" and minf(gap, total - gap) < 5.0:
				here = true
			if gap < best_gap:
				second_gap = best_gap
				best_gap = gap
			elif gap < second_gap:
				second_gap = gap
		if here:
			stop.set_live_info("车辆已进站 · 车门开启", true)
		elif best_gap < INF:
			var secs := int(round(best_gap / CityBus.CRUISE_SPEED))
			var nxt := int(round(second_gap / CityBus.CRUISE_SPEED))
			stop.set_live_info("下一班 %d 秒 · %d 米 ｜ 后续 %d 秒" % [secs, int(round(best_gap)), nxt])


func nearest_boardable_bus(from: Vector3, max_distance: float = 6.5) -> CityBus:
	var best: CityBus = null
	var best_dist := max_distance
	for bus in buses:
		if not bus.is_boardable():
			continue
		var d := from.distance_to(bus.door_world_position())
		if d < best_dist:
			best_dist = d
			best = bus
	return best


func nearest_stop(from: Vector3, max_distance: float = 12.0) -> BusStop:
	var best: BusStop = null
	var best_dist := max_distance
	for stop in stops:
		var d := from.distance_to(stop.global_position)
		if d < best_dist:
			best_dist = d
			best = stop
	return best


func stop_names() -> Array[String]:
	var names: Array[String] = []
	for info in route.stops:
		names.append(info["name"])
	return names
