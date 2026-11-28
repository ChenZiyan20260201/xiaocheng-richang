extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.8).timeout
	var transit: TransitSystem = scene.get_node("Transit")
	var route: BusRoute = transit.route
	var L := route.total_length
	var pitch := 56.0
	var worst := 0.0
	var worst_p := Vector3.ZERO
	var worst_seg := 0.0
	var seg := 0.0
	while seg < L:
		for lz: float in [-5.7, -2.9, 0.0, 2.9, 5.7]:
			var s2 := fposmod(seg + lz, L)
			var p := route.sample(s2)
			var d := route.tangent(s2)
			var right := Vector3(-d.z, 0.0, d.x)
			for lx: float in [-1.72, 1.72]:
				var q: Vector3 = p + right * lx
				var dx: float = absf(fposmod(q.x + pitch * 0.5, pitch) - pitch * 0.5)
				var dz: float = absf(fposmod(q.z + pitch * 0.5, pitch) - pitch * 0.5)
				var off: float = minf(dx, dz)
				if off > worst:
					worst = off
					worst_p = q
					worst_seg = seg
		seg += 0.25
	print("精确车身扫掠：离路中心线最大 %.2f m（路缘 8.00）@ seg %.1f %s" % [worst, worst_seg, worst_p])
	quit()
