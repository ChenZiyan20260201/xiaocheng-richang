extends Node3D
class_name BusRoute
## 环城公交线路：沿城市路网生成一条闭合运行线，附带 4 个站点的站位与朝向。

const LANE := 4.2          # 车道中心距路口中心线
const CURB := 10.0         # 站台中心距路面中心线（路缘外 0.8m）
const SAMPLES_PER_METER := 0.5

const STOP_SPOTS := [
	{"segment": 0, "t": 0.34, "name": "小城广场", "code": "XC01"},
	{"segment": 1, "t": 0.34, "name": "南门市场", "code": "XC02"},
	{"segment": 2, "t": 0.34, "name": "咖啡馆街", "code": "XC03"},
	{"segment": 3, "t": 0.34, "name": "旧书店", "code": "XC04"},
]

var points: PackedVector3Array = PackedVector3Array()
var arcs: PackedFloat32Array = PackedFloat32Array()
var total_length := 0.0
var corners: Array[Vector3] = []
var stops: Array[Dictionary] = []


func build(pitch: float, grid_size: int = 7) -> void:
	points = PackedVector3Array()
	arcs = PackedFloat32Array()
	stops.clear()
	corners.clear()
	total_length = 0.0

	# 环线走在真实路面上：街区中心在 (k-(n-1)/2)*pitch，道路中心在街区中心外侧半个 pitch
	var ring := ((float(grid_size) - 1.0) * 0.5 - 0.5) * pitch
	ring = maxf(ring, pitch)
	build_custom([
		Vector3(-ring, 0.0, -ring),
		Vector3(ring, 0.0, -ring),
		Vector3(ring, 0.0, ring),
		Vector3(-ring, 0.0, ring),
	], STOP_SPOTS)


## 按给定折点铺一条闭合线路（8 路这种社区线用），spots 里每项 {name, code, segment, t}
func build_custom(corner_list: Array, spots: Array) -> void:
	corners.clear()
	points = PackedVector3Array()
	arcs = PackedFloat32Array()
	stops.clear()
	total_length = 0.0
	for c in corner_list:
		corners.append(c)

	var count := corners.size()
	for i in count:
		var a := corners[i]
		var b := corners[(i + 1) % count]
		var dir := (b - a).normalized()
		var right := Vector3(-dir.z, 0.0, dir.x)
		var start := a + right * LANE
		var end := b + right * LANE

		if i > 0:
			var prev := corners[i - 1]
			var prev_dir := (a - prev).normalized()
			var prev_right := Vector3(-prev_dir.z, 0.0, prev_dir.x)
			var prev_end := a + prev_right * LANE
			for k in range(1, 25):
				var t := k / 24.0
				points.append(prev_end.lerp(a, t).lerp(a.lerp(start, t), t))
		elif points.is_empty():
			points.append(start)

		var steps := maxi(int(start.distance_to(end) * SAMPLES_PER_METER), 4)
		for k in range(1, steps + 1):
			points.append(start.lerp(end, float(k) / steps))

	# 收尾：回到起点，闭合线路
	points.append(points[0])

	# Chaikin 平滑：抹掉直线与圆弧接缝处的折角，车转弯不再一顿一顿
	points = _chaikin_closed(points)

	arcs.resize(points.size())
	arcs[0] = 0.0
	for i in range(1, points.size()):
		arcs[i] = arcs[i - 1] + points[i - 1].distance_to(points[i])
	total_length = arcs[arcs.size() - 1]

	for spot in spots:
		var segment: int = spot["segment"]
		var t: float = spot["t"]
		var a := corners[segment]
		var b := corners[(segment + 1) % count]
		var dir := (b - a).normalized()
		var right := Vector3(-dir.z, 0.0, dir.x)
		var length := a.distance_to(b)
		var platform := a + dir * (length * t) + right * CURB
		var lane_point := a + dir * (length * t) + right * LANE
		stops.append({
			"name": spot["name"],
			"code": spot["code"],
			"platform": platform,
			"lane": lane_point,
			"facing": -right,
			"arc": arc_of_point(lane_point),
		})


func _chaikin_closed(src: PackedVector3Array) -> PackedVector3Array:
	var n := src.size() - 1  # 末点与首点重合
	if n < 3:
		return src
	var out := PackedVector3Array()
	for i in n:
		var a := src[i]
		var b := src[(i + 1) % n]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	out.append(out[0])
	return out


func arc_of_point(target: Vector3) -> float:
	var best := 0.0
	var best_dist := INF
	for i in points.size():
		var d := points[i].distance_squared_to(target)
		if d < best_dist:
			best_dist = d
			best = arcs[i]
	return best


func sample(arc_position: float) -> Vector3:
	var s := fposmod(arc_position, maxf(total_length, 0.001))
	var idx := _index_for(s)
	var next := mini(idx + 1, points.size() - 1)
	var span := arcs[next] - arcs[idx]
	var t := 0.0 if span <= 0.0001 else (s - arcs[idx]) / span
	return points[idx].lerp(points[next], clampf(t, 0.0, 1.0))


func tangent(arc_position: float) -> Vector3:
	var s := fposmod(arc_position, maxf(total_length, 0.001))
	var idx := _index_for(s)
	var next := mini(idx + 2, points.size() - 1)
	var dir := points[next] - points[idx]
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD


func _index_for(s: float) -> int:
	var low := 0
	var high := arcs.size() - 1
	while low < high - 1:
		var mid := (low + high) / 2
		if arcs[mid] <= s:
			low = mid
		else:
			high = mid
	return low


func stop_gap(arc_position: float, stop_index: int) -> float:
	var target: float = stops[stop_index]["arc"]
	return fposmod(target - arc_position, maxf(total_length, 0.001))
