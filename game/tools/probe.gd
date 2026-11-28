extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.8).timeout
	var transit: TransitSystem = scene.get_node("Transit")
	var route: BusRoute = transit.route

	# 采集建筑 AABB
	var boxes: Array[AABB] = []
	for b in get_nodes_in_group("buildings"):
		for c in b.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var sz: Vector3 = (c.shape as BoxShape3D).size * b.scale
				var center: Vector3 = b.global_position + c.global_position
				boxes.append(AABB(center - sz * 0.5, sz))

	var worst := 999.0
	var worst_p := Vector3.ZERO
	var seg := 0.0
	while seg < route.total_length:
		var p := route.sample(seg)
		var d := route.tangent(seg)
		var right := Vector3(-d.z, 0.0, d.x)
		for lz: float in [-5.7, -2.85, 0.0, 2.85, 5.7]:
			for lx: float in [-1.72, 0.0, 1.72]:
				var q := p + d * lz + right * lx
				q.y = 1.0
				for bb in boxes:
					var c0: Vector3 = bb.get_center()
					var h: Vector3 = bb.size * 0.5
					var dd := Vector3(maxf(absf(q.x - c0.x) - h.x, 0.0), 0.0,
						maxf(absf(q.z - c0.z) - h.z, 0.0))
					var dist: float = dd.length()
					if dist < worst:
						worst = dist
						worst_p = q
		seg += 0.5
	print("车身外廓到建筑最近距离 %.2f m @ %s" % [worst, worst_p])

	# 车身到站台（站台面 x 长 10.4、深 3.6）最近距离
	for s in transit.stops:
		var st: BusStop = s
		var yaw := st.global_transform.basis.z
		var side := st.global_transform.basis.x
		var wmin := 999.0
		seg = 0.0
		while seg < route.total_length:
			var p := route.sample(seg)
			var d := route.tangent(seg)
			var right := Vector3(-d.z, 0.0, d.x)
			for lz: float in [-5.7, 5.7]:
				for lx: float in [-1.72, 1.72]:
					var q := p + d * lz + right * lx
					var rel := q - st.global_position
					var ax := absf(rel.dot(side))
					var az := absf(rel.dot(yaw))
					var dx: float = maxf(ax - 5.2, 0.0)
					var dz: float = maxf(az - 1.8, 0.0)
					wmin = minf(wmin, sqrt(dx * dx + dz * dz))
			seg += 0.5
		print("车身到 %s 站台最近 %.2f m" % [st.stop_name, wmin])
	quit()
