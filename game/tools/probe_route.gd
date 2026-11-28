extends SceneTree
## 量测：公交线路是否压到楼体 / 越出路面；站台朝向是否与道路平行。

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout

	var transit: TransitSystem = scene.get_node("Transit")
	var city: Node3D = scene.get_node("City")
	var route: BusRoute = transit.route
	var pitch: float = city.block_size + city.road_width
	var road_half: float = city.road_width * 0.5

	# 收集楼体 AABB（水平投影）
	var boxes: Array = []
	for body in city.get_children():
		if body is StaticBody3D:
			for c in body.get_children():
				if c is CollisionShape3D and c.shape is BoxShape3D:
					var s: Vector3 = (c.shape as BoxShape3D).size
					var p: Vector3 = c.global_position
					boxes.append(Rect2(p.x - s.x * 0.5, p.z - s.z * 0.5, s.x, s.z))
	print("[probe] 楼体数量 %d  grid=%d  pitch=%.1f  环线长=%.1f" % [boxes.size(), city.grid_size, pitch, route.total_length])
	print("[probe] corners %s" % str(route.corners))

	var worst_building := 999.0
	var worst_point := Vector3.ZERO
	var worst_road := 0.0
	var worst_road_point := Vector3.ZERO
	var hits := 0
	var bus_half := 1.30
	for p in route.points:
		# 到最近路中心线的距离（路网为 ±pitch 的直线）
		var dx: float = absf(p.x - roundf(p.x / pitch) * pitch)
		var dz: float = absf(p.z - roundf(p.z / pitch) * pitch)
		var d_road: float = minf(dx, dz)
		if d_road > worst_road:
			worst_road = d_road
			worst_road_point = p
		# 到最近楼体
		var best := 999.0
		for r in boxes:
			var qx: float = clampf(p.x, r.position.x, r.position.x + r.size.x)
			var qz: float = clampf(p.z, r.position.y, r.position.y + r.size.y)
			var dd: float = Vector2(p.x - qx, p.z - qz).length()
			if dd < best:
				best = dd
				if dd <= 0.0:
					break
		if best < worst_building:
			worst_building = best
			worst_point = p
		if best < bus_half:
			hits += 1

	print("[probe] 路面半宽 %.1f  车道最大偏心 %.2f m @ %s" % [road_half, worst_road, str(worst_road_point)])
	print("[probe] 车身到最近楼体 %.2f m @ %s  穿透采样点 %d" % [worst_building, str(worst_point), hits])

	# 站台朝向：站台横向(局部 x) 应与道路方向平行
	for i in transit.stops.size():
		var st: BusStop = transit.stops[i]
		var sx: Vector3 = st.global_transform.basis.x
		var sz: Vector3 = st.global_transform.basis.z
		print("[probe] 站 %d 长轴 %s  朝路 %s  位置 %s" % [i, str(sx.snapped(Vector3.ONE * 0.01)), str(sz.snapped(Vector3.ONE * 0.01)), str(st.global_position.snapped(Vector3.ONE * 0.1))])

	quit()
