extends Node3D
class_name MetroTrain
## 地铁列车：3 节编组、双侧塞拉门、贯通车厢、站台级平齐地板、自动运行与开关门。

const CAR_LEN := 18.4
const CAR_GAP := 0.9
const CARS := 3
const TOTAL_LEN := CARS * CAR_LEN + (CARS - 1) * CAR_GAP
const HALF_W := 1.40          # 车厢半宽（墙外表面）
const WALL_T := 0.07
const CEIL := 3.20            # 地板到天花板
const DOOR_W := 1.30
const DOOR_H := 1.95
const DOOR_X := [-5.9, 0.0, 5.9]   # 每节车厢三道门（相对车厢中心）

const CRUISE := 16.5
const ACCEL := 1.5
const BRAKE := 1.4
const DWELL := 12.0

var stations_x: Array = []     # 升序站中心
var station_names: Array = []
var dir := 1
var line_x0 := -160.0
var line_x1 := 160.0
var x := 0.0
var base_y := 0.0
var speed := 0.0
var state := "run"             # run / dwell
var dwell_timer := 0.0
var stop_index := 0
var track_z := 0.0
var track_side := 1.0

var _body: Node3D
var _hull: StaticBody3D
var _cabin: StaticBody3D
var _door_panels: Array = []   # [{left, right}]
var _door_blockers: Array = [] # CollisionShape3D
var _door_blocker_sides: Array = []  # 与 _door_blockers 一一对应的侧别（+1 / -1）
var _door_open := 0.0
var _door_target := 0.0
var _wheel_spin := 0.0
var _wheels: Array = []
var _next_labels: Array = []
var _stop_label: Label3D
var _initialised := false


func setup(station_positions: Array, names: Array, start_x: float, direction: int,
		track_z_value: float, floor_y: float, side: float = 1.0) -> void:
	stations_x = station_positions.duplicate()
	station_names = names.duplicate()
	x = start_x
	dir = direction
	track_z = track_z_value
	track_side = side
	base_y = floor_y
	_build()
	_apply_transform()
	state = "run"
	speed = CRUISE * 0.5
	# 最近的前方站
	stop_index = _next_index_for(x)
	_initialised = true


func _next_index_for(pos: float) -> int:
	if dir > 0:
		for i in stations_x.size():
			if stations_x[i] > pos + 1.0:
				return i
		return stations_x.size() - 1
	for i in range(stations_x.size() - 1, -1, -1):
		if stations_x[i] < pos - 1.0:
			return i
	return 0


func _apply_transform() -> void:
	position = Vector3(x, base_y, track_z)
	rotation.y = 0.0 if dir > 0 else PI


func body_transform() -> Transform3D:
	return _body.global_transform if _body != null else global_transform


func cabin_local(world: Vector3) -> Vector3:
	if _body == null:
		return to_local(world)
	return _body.to_local(world)


func dwelling_at(px: float) -> bool:
	return state == "dwell" and absf(x - px) < 2.2


func is_boardable() -> bool:
	return state == "dwell" and _door_open > 0.55


func current_stop_name() -> String:
	var i := _current_stop_index()
	return station_names[i] if i >= 0 and i < station_names.size() else ""


func _current_stop_index() -> int:
	var best := -1
	var best_d := 12.0
	for i in stations_x.size():
		var d: float = absf(stations_x[i] - x)
		if d < best_d:
			best_d = d
			best = i
	return best


func next_stop_name() -> String:
	return station_names[stop_index] if stop_index >= 0 and stop_index < station_names.size() else ""


## 站台侧（朝向站台的那一侧，车身局部 z 的正负）
func platform_side_sign() -> float:
	# 站台在车体的哪一侧（车体局部 z 的正负）
	# 岛式站台在两条轨道之间：轨道在 +z 时站台在 -z 侧；但反向车整体绕 Y 转了 180°，
	# 局部 z 也跟着翻，所以还要乘上 dir，否则西行（dir=-1）会开成背对站台的那一侧。
	return -track_side * float(dir)


func door_world_positions() -> Array:
	var out := []
	if _body == null:
		return out
	var side := platform_side_sign()
	for car in CARS:
		var car_center := (float(car) - (CARS - 1) * 0.5) * (CAR_LEN + CAR_GAP)
		for dx in DOOR_X:
			out.append(_body.global_transform * Vector3(car_center + dx, 0.9, side * (HALF_W + 0.1)))
	return out


func nearest_door_world(world_pos: Vector3) -> Vector3:
	var doors := door_world_positions()
	if doors.is_empty():
		return global_position
	var best: Vector3 = doors[0]
	var best_d := INF
	for d in doors:
		var dist := Vector2(d.x - world_pos.x, d.z - world_pos.z).length()
		if dist < best_d:
			best_d = dist
			best = d
	return best


func entry_local() -> Vector3:
	# 中间车厢靠站台一侧的车门内侧
	return Vector3(0.0, 0.08, platform_side_sign() * (HALF_W - 1.10))


func car_end_local() -> float:
	return TOTAL_LEN * 0.5


func _physics_process(delta: float) -> void:
	if not _initialised:
		return
	if state == "run":
		var target: float = stations_x[stop_index]
		var dist := (target - x) * float(dir)
		# 到站判定必须大于制动留量（0.15），否则刹停在 0.1m 处会永远进不了 dwell、门也不开
		if dist <= 0.22:
			x = target
			speed = 0.0
			state = "dwell"
			dwell_timer = DWELL
			_door_target = 1.0
			_announce()
		else:
			var vmax: float = sqrt(2.0 * BRAKE * maxf(dist - 0.15, 0.0))
			var target_speed: float = minf(CRUISE, vmax)
			# 临近站台时给一个蠕动速度，保证一定能压到停车点
			if dist < 1.5:
				target_speed = maxf(target_speed, 0.45)
			if speed < target_speed:
				speed = minf(speed + ACCEL * delta, target_speed)
			else:
				speed = maxf(speed - BRAKE * 1.6 * delta, target_speed)
			x += float(dir) * speed * delta
			if (target - x) * float(dir) < 0.02:
				x = target
	else:
		dwell_timer -= delta
		if dwell_timer < 2.2:
			_door_target = 0.0
		if dwell_timer <= 0.0:
			state = "run"
			speed = 0.0
			# 终点站折返
			if dir > 0 and stop_index >= stations_x.size() - 1:
				dir = -1
				stop_index = stations_x.size() - 2
			elif dir < 0 and stop_index <= 0:
				dir = 1
				stop_index = 1
			else:
				stop_index += dir
			_apply_transform()

	_door_open = move_toward(_door_open, _door_target, delta * 1.6)
	_animate_doors()
	_apply_transform()
	_wheel_spin += speed * delta / 0.43
	# 车轮网格已经绕 X 转了 90°（圆柱轴变成 Z 轴），滚动要绕 Z 轴叠加上去；
	# 直接写 rotation.x 会把那 90° 覆盖掉，轮子就变成横着左右乱转。
	var axle := Basis(Vector3(0.0, 0.0, 1.0), -_wheel_spin)
	var upright := Basis(Vector3(1.0, 0.0, 0.0), PI * 0.5)
	for w in _wheels:
		w.basis = axle * upright


func _announce() -> void:
	var here := current_stop_name()
	var nxt := next_stop_name()
	for lb in _next_labels:
		if lb != null:
			lb.text = "下一站  %s" % nxt if nxt != "" else "终点站  %s" % here
	if _stop_label != null:
		_stop_label.text = here


func _animate_doors() -> void:
	# 岛式站台：只开朝向站台的那一侧，另一侧（对着隧道墙）保持关闭
	var plat: float = platform_side_sign()
	for pair in _door_panels:
		var left: Node3D = pair["left"]
		var right: Node3D = pair["right"]
		var opened: float = _door_open if is_equal_approx(float(pair.get("side", 1.0)), plat) else 0.0
		var slide: float = opened * 0.66
		left.position.x = -0.34 - slide
		right.position.x = 0.34 + slide
	for i in _door_blockers.size():
		var blocker: Variant = _door_blockers[i]
		if not (blocker is CollisionShape3D):
			continue
		var is_plat: bool = is_equal_approx(float(_door_blocker_sides[i]) if i < _door_blocker_sides.size() else 1.0, plat)
		blocker.disabled = is_plat and _door_open > 0.45


func set_hull_collision(enabled: bool) -> void:
	if _hull == null:
		return
	for c in _hull.get_children():
		if c is CollisionShape3D and not c.is_in_group("metro_cabin"):
			c.disabled = not enabled


func _build() -> void:
	# 列车必须在玩家的物理步之前推进：玩家带位移用的是同一帧的车身位移，
	# 差一帧就会在 16.5 m/s 下每帧落后 0.27 m，人就被车尾墙一路顶着走（"站不住"）。
	process_physics_priority = -20
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	var body_mat := Geo.mat("metro_body", Color(0.87, 0.88, 0.89), 0.34, 0.28)
	var band_mat := Geo.mat("metro_band", Color(0.08, 0.48, 0.46), 0.34, 0.2)
	var dark_mat := Geo.mat("metro_dark", Color(0.09, 0.10, 0.12), 0.5, 0.2)
	var steel := Geo.mat("metro_steel", Color(0.70, 0.72, 0.75), 0.28, 0.85)
	var glass_mat := Geo.glass(Color(0.28, 0.40, 0.48), 0.22)
	var floor_mat := Geo.mat("metro_floor", Color(0.26, 0.27, 0.28), 0.85, 0.0, Color(0.30, 0.29, 0.27), 0.12)
	var panel_mat := Geo.mat("metro_panel", Color(0.88, 0.89, 0.88), 0.62)
	var seat_mat := Geo.mat("metro_seat", Color(0.14, 0.34, 0.48), 0.55, 0.0, Color(0.16, 0.30, 0.40), 0.10)
	var seat_edge := Geo.mat("metro_seat_edge", Color(0.09, 0.52, 0.50), 0.7)

	_hull = Geo.solid(_body, "Hull", 2)
	_cabin = Geo.solid(_body, "Cabin", 2)

	for i in CARS:
		var offset := (float(i) - (CARS - 1) * 0.5) * (CAR_LEN + CAR_GAP)
		_build_car(offset, body_mat, band_mat, dark_mat, steel, glass_mat, floor_mat,
			panel_mat, seat_mat, seat_edge)

	# 车厢之间：贯通风挡 + 地板补板（补板与车厢地板同高同宽，顶面都在 y=0，不留台阶与侧缝）
	for i in CARS - 1:
		var gap_x := (float(i) - (CARS - 1) * 0.5) * (CAR_LEN + CAR_GAP) + CAR_LEN * 0.5 + CAR_GAP * 0.5
		Geo.box(_body, Vector3(CAR_GAP, 0.10, HALF_W * 2.0), Vector3(gap_x, -0.05, 0.0), floor_mat)
		for bz in [-1.0, 1.0]:
			Geo.box(_body, Vector3(CAR_GAP + 0.2, 2.4, 0.10), Vector3(gap_x, 1.35, bz * 1.16),
				Geo.mat("metro_bellow", Color(0.16, 0.17, 0.19), 0.95))
		Geo.box(_body, Vector3(CAR_GAP + 0.2, 0.12, 2.52), Vector3(gap_x, 2.52, 0.0),
			Geo.mat("metro_bellow", Color(0.16, 0.17, 0.19), 0.95))

	# 整列车一条贯通的碰撞地板：车厢接缝处不会再有缝能漏人下去
	Geo.collide(_cabin, Vector3(TOTAL_LEN + 0.2, 0.10, HALF_W * 2.0), Vector3(0.0, -0.05, 0.0))
	_build_cab(body_mat, band_mat, dark_mat, steel, glass_mat)


func _build_car(offset: float, body_mat: Material, band_mat: Material, dark_mat: Material,
		steel: Material, glass_mat: Material, floor_mat: Material, panel_mat: Material,
		seat_mat: Material, seat_edge: Material) -> void:
	var car := Node3D.new()
	car.name = "Car"
	car.position.x = offset
	_body.add_child(car)

	var half_l := CAR_LEN * 0.5

	# 地板 + 天花板
	Geo.box(car, Vector3(CAR_LEN, 0.10, HALF_W * 2.0), Vector3(0.0, -0.05, 0.0), floor_mat)
	Geo.collide(_cabin, Vector3(CAR_LEN, 0.10, HALF_W * 2.0), Vector3(offset, -0.05, 0.0))
	Geo.box(car, Vector3(CAR_LEN - 0.2, 0.08, HALF_W * 2.0 - 0.2), Vector3(0.0, CEIL, 0.0),
		Geo.mat("metro_ceil", Color(0.90, 0.90, 0.89), 0.55, 0.0, Color(0.72, 0.70, 0.66), 0.30))
	Geo.collide(_cabin, Vector3(CAR_LEN - 0.2, 0.08, HALF_W * 2.0 - 0.2), Vector3(offset, CEIL, 0.0))

	# 车顶灯带
	for lx in [-6.0, 0.0, 6.0]:
		Geo.box(car, Vector3(4.0, 0.05, 0.9), Vector3(lx, CEIL - 0.05, 0.0),
			Geo.mat("metro_ceilpanel", Color(1.0, 0.99, 0.96), 0.4, 0.0, Color(1.0, 0.97, 0.90), 1.6))
		Geo.box(car, Vector3(4.2, 0.07, 1.05), Vector3(lx, CEIL - 0.10, 0.0),
			Geo.mat("metro_ceilframe", Color(0.72, 0.74, 0.76), 0.6))

	# 车身外壳：只做表皮（下方裙板 / 上方窗上带 / 车顶），不能做成实心块
	for side in [-1.0, 1.0]:
		Geo.box(car, Vector3(CAR_LEN, 0.92, 0.07), Vector3(0.0, 0.46, side * (HALF_W + 0.015)), body_mat)
		Geo.box(car, Vector3(CAR_LEN, 0.95, 0.07), Vector3(0.0, 2.72, side * (HALF_W + 0.015)), body_mat)
	Geo.box(car, Vector3(CAR_LEN, 0.10, HALF_W * 2.06), Vector3(0.0, CEIL + 0.14, 0.0),
		Geo.mat("metro_roof", Color(0.78, 0.79, 0.80), 0.75, 0.1))
	Geo.box(car, Vector3(CAR_LEN, 0.16, HALF_W * 2.06), Vector3(0.0, -0.10, 0.0),
		Geo.mat("metro_under", Color(0.30, 0.31, 0.32), 0.85))
	# 腰线（只贴车身两侧外皮）
	for side in [-1.0, 1.0]:
		Geo.box(car, Vector3(CAR_LEN - 0.05, 0.20, 0.04), Vector3(0.0, 0.88, side * (HALF_W + 0.02)), band_mat)

	# 两侧：门洞之间补窗带与内墙
	for side in [-1.0, 1.0]:
		var z_wall: float = side * HALF_W
		# 窗带玻璃（分段，避开门口）
		var segs := [[-half_l + 0.15, DOOR_X[0] - DOOR_W * 0.5],
			[DOOR_X[0] + DOOR_W * 0.5, DOOR_X[1] - DOOR_W * 0.5],
			[DOOR_X[1] + DOOR_W * 0.5, DOOR_X[2] - DOOR_W * 0.5],
			[DOOR_X[2] + DOOR_W * 0.5, half_l - 0.15]]
		for seg in segs:
			var a: float = seg[0]
			var b: float = seg[1]
			var w: float = b - a
			if w <= 0.05:
				continue
			var cx: float = (a + b) * 0.5
			# 车窗：外侧深色玻璃 + 内侧浅色玻璃，形成明显窗带
			Geo.box(car, Vector3(w - 0.10, 1.24, 0.02), Vector3(cx, 1.62, z_wall + side * 0.055),
				Geo.glass(Color(0.42, 0.52, 0.58), 0.34))
			Geo.box(car, Vector3(w - 0.10, 1.24, 0.02), Vector3(cx, 1.62, z_wall + side * 0.02), glass_mat)
			# 窗框
			for ez in [a + 0.04, b - 0.04]:
				Geo.box(car, Vector3(0.06, 1.30, 0.09), Vector3(ez, 1.62, z_wall + side * 0.03),
					Geo.mat("metro_glass_frame", Color(0.12, 0.13, 0.14), 0.4, 0.3))
			# 内侧窗下墙板 / 窗上墙板
			Geo.box(car, Vector3(w, 0.86, 0.05), Vector3(cx, 1.02, z_wall - side * 0.07), panel_mat)
			Geo.box(car, Vector3(w, 0.42, 0.05), Vector3(cx, 2.48, z_wall - side * 0.07), panel_mat)
			# 碰撞（侧墙）
			Geo.collide(_cabin, Vector3(w, 2.6, 0.10), Vector3(offset + cx, 1.35, z_wall))

		# 门框立柱
		for dx in DOOR_X:
			Geo.box(car, Vector3(0.12, DOOR_H + 0.28, 0.10), Vector3(dx - DOOR_W * 0.5 - 0.05, (DOOR_H + 0.28) * 0.5, z_wall), dark_mat)
			Geo.box(car, Vector3(0.12, DOOR_H + 0.28, 0.10), Vector3(dx + DOOR_W * 0.5 + 0.05, (DOOR_H + 0.28) * 0.5, z_wall), dark_mat)
			# 门楣
			Geo.box(car, Vector3(DOOR_W + 0.24, 0.26, 0.10), Vector3(dx, DOOR_H + 0.16, z_wall), dark_mat)

		# 车门（两扇，向两侧滑开）
		for dx in DOOR_X:
			var pivot := Node3D.new()
			pivot.position = Vector3(dx, 0.0, z_wall + side * 0.075)
			car.add_child(pivot)
			var left := Node3D.new()
			var right := Node3D.new()
			pivot.add_child(left)
			pivot.add_child(right)
			for panel in [[left, -0.34], [right, 0.34]]:
				var node: Node3D = panel[0]
				node.position.x = float(panel[1])
				Geo.box(node, Vector3(DOOR_W * 0.5 - 0.01, DOOR_H, 0.05), Vector3(0.0, DOOR_H * 0.5, 0.0), body_mat)
				Geo.box(node, Vector3(DOOR_W * 0.5 - 0.14, 0.74, 0.02), Vector3(0.0, 1.44, 0.035),
				Geo.glass(Color(0.42, 0.52, 0.58), 0.34))
				Geo.box(node, Vector3(DOOR_W * 0.5 - 0.06, 0.06, 0.06), Vector3(0.0, 0.96, 0.0), band_mat)
			Geo.box(car, Vector3(DOOR_W, 0.02, 0.34), Vector3(dx, 0.012, z_wall), steel)
			Geo.box(car, Vector3(DOOR_W - 0.10, 0.03, 0.06), Vector3(dx, 0.02, z_wall - side * 0.30), seat_edge)
			_door_panels.append({"left": left, "right": right, "side": side})
			# 关门挡板（车厢内侧，开门时禁用）
			var blocker := Geo.collide(_cabin, Vector3(DOOR_W - 0.02, DOOR_H, 0.12),
				Vector3(offset + dx, DOOR_H * 0.5, z_wall))
			_door_blockers.append(blocker)
			_door_blocker_sides.append(side)

		# 座椅（门与门之间放长凳）
		var bays := [[-half_l + 0.4, DOOR_X[0] - DOOR_W * 0.5 - 0.15],
			[DOOR_X[0] + DOOR_W * 0.5 + 0.15, DOOR_X[1] - DOOR_W * 0.5 - 0.15],
			[DOOR_X[1] + DOOR_W * 0.5 + 0.15, DOOR_X[2] - DOOR_W * 0.5 - 0.15],
			[DOOR_X[2] + DOOR_W * 0.5 + 0.15, half_l - 0.4]]
		for bay in bays:
			var a: float = bay[0]
			var b: float = bay[1]
			var w: float = b - a
			if w < 0.6:
				continue
			var cx: float = (a + b) * 0.5
			var near_end: bool = absf(cx) > 6.0
			var seat_main: Material = seat_mat if not near_end else Geo.mat("metro_seat_prio", Color(0.62, 0.34, 0.16), 0.6)
			Geo.box(car, Vector3(w, 0.09, 0.46), Vector3(cx, 0.44, z_wall - side * 0.31), seat_main)
			Geo.box(car, Vector3(w, 0.44, 0.07), Vector3(cx, 0.71, z_wall - side * 0.11), seat_main)
			Geo.box(car, Vector3(w, 0.03, 0.47), Vector3(cx, 0.49, z_wall - side * 0.31), seat_edge)
			Geo.box(car, Vector3(w, 0.38, 0.30), Vector3(cx, 0.19, z_wall - side * 0.28),
				Geo.mat("metro_seat_base", Color(0.55, 0.56, 0.57), 0.6))
			Geo.box(car, Vector3(w, 0.10, 0.02), Vector3(cx, 0.90, z_wall - side * 0.14), seat_edge)
			# 座椅扶手
			Geo.cylinder(car, 0.022, 0.62, Vector3(a + 0.06, 0.75, z_wall - side * 0.52), steel, Vector3.ZERO, 8)
			Geo.cylinder(car, 0.022, 0.62, Vector3(b - 0.06, 0.75, z_wall - side * 0.52), steel, Vector3.ZERO, 8)

		# 立柱与拉杆
		for dx in DOOR_X:
			for pz in [-0.62, 0.62]:
				Geo.cylinder(car, 0.030, CEIL, Vector3(dx, CEIL * 0.5, pz), steel, Vector3.ZERO, 10)
		Geo.cylinder(car, 0.026, CAR_LEN - 1.2, Vector3(0.0, 2.42, 0.58), steel, Vector3(0, 0, 90), 10)
		Geo.cylinder(car, 0.026, CAR_LEN - 1.2, Vector3(0.0, 2.42, -0.58), steel, Vector3(0, 0, 90), 10)
		for i in 8:
			var rx: float = -7.0 + float(i) * 2.0
			for sgn in [-1.0, 1.0]:
				Geo.box(car, Vector3(0.03, 0.18, 0.03), Vector3(rx, 2.32, sgn * 0.58), steel)
				Geo.box(car, Vector3(0.19, 0.03, 0.03), Vector3(rx, 2.22, sgn * 0.58), steel)

		# 车门上方的到站屏（两侧）
		for sgn in [-1.0, 1.0]:
			for dx in DOOR_X:
				var panel := Geo.box(car, Vector3(DOOR_W + 0.3, 0.26, 0.03),
					Vector3(dx, DOOR_H + 0.42, sgn * (HALF_W - 0.10)),
					Geo.mat("metro_screen", Color(0.05, 0.07, 0.08), 0.35, 0.0, Color(0.12, 0.16, 0.18), 0.5))
				panel.name = "DoorScreen"
	# 到站文字只放一块（放在中间门上方，朝两侧各一块会重复，省点性能）
	for sgn in [-1.0, 1.0]:
		var lb := Geo.label(car, "下一站  —", 0.0032, Color(1.0, 0.78, 0.30),
			Vector3(0.0, DOOR_H + 0.42, sgn * (HALF_W - 0.06)),
			Vector3(0.0, 0.0 if sgn > 0 else 180.0, 0.0))
		_next_labels.append(lb)

	# 车顶空调
	Geo.box(car, Vector3(4.2, 0.30, 1.5), Vector3(-5.0, CEIL + 0.24, 0.0), Geo.mat("metro_ac", Color(0.72, 0.74, 0.76), 0.5, 0.4))
	Geo.box(car, Vector3(4.2, 0.30, 1.5), Vector3(5.0, CEIL + 0.24, 0.0), Geo.mat("metro_ac", Color(0.72, 0.74, 0.76), 0.5, 0.4))

	# 转向架与车轮
	for bx in [-CAR_LEN * 0.30, CAR_LEN * 0.30]:
		Geo.box(car, Vector3(2.6, 0.34, 2.10), Vector3(bx, -0.18, 0.0), Geo.mat("metro_bogie", Color(0.11, 0.12, 0.13), 0.8))
		for wz in [-0.98, 0.98]:
			for wx in [-0.9, 0.9]:
				var wheel := Geo.cylinder(car, 0.43, 0.14, Vector3(bx + wx, -0.18, wz),
					Geo.mat("metro_wheel", Color(0.13, 0.13, 0.14), 0.7, 0.3), Vector3(90, 0, 0), 14)
				_wheels.append(wheel)


func _build_cab(body_mat: Material, band_mat: Material, dark_mat: Material, steel: Material,
		glass_mat: Material) -> void:
	for end in [-1.0, 1.0]:
		var cx: float = end * (TOTAL_LEN * 0.5 + 0.12)
		# 车头面板
		Geo.box(_body, Vector3(0.24, 2.95, HALF_W * 2.0 - 0.06), Vector3(cx, 1.62, 0.0), body_mat)
		Geo.box(_body, Vector3(0.10, 0.95, 1.9), Vector3(cx + end * 0.12, 2.28, 0.0), glass_mat)
		Geo.box(_body, Vector3(0.14, 0.16, HALF_W * 2.0 - 0.2), Vector3(cx + end * 0.10, 1.02, 0.0), band_mat)
		# 前照灯 / 尾灯
		for lz in [-0.82, 0.82]:
			Geo.cylinder(_body, 0.13, 0.10, Vector3(cx + end * 0.14, 0.86, lz),
				Geo.mat("metro_head", Color(1.0, 0.97, 0.88), 0.2, 0.0, Color(1.0, 0.95, 0.82), 3.0),
				Vector3(0, 0, 90), 12)
		# 目的地牌
		var dest := Geo.label(_body, "1 号线 · 河畔公园", 0.005, Color(1.0, 0.78, 0.30),
			Vector3(cx + end * 0.20, 2.86, 0.0), Vector3(0.0, 90.0 if end > 0 else -90.0, 0.0))
		dest.outline_size = 4
		if end > 0:
			_stop_label = dest
		# 车钩
		Geo.box(_body, Vector3(0.5, 0.3, 0.4), Vector3(cx + end * 0.3, 0.55, 0.0), steel)
		# 端墙碰撞（车厢两端封住）
		Geo.collide(_cabin, Vector3(0.16, 2.9, HALF_W * 2.0), Vector3(end * (TOTAL_LEN * 0.5 - 0.08), 1.5, 0.0))
