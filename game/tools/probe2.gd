extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.8).timeout
	var transit: TransitSystem = scene.get_node("Transit")
	var route: BusRoute = transit.route
	var pitch := 56.0
	var worst := 0.0
	var worst_p := Vector3.ZERO
	var seg := 0.0
	while seg < route.total_length:
		var p := route.sample(seg)
		var d := route.tangent(seg)
		var right := Vector3(-d.z, 0.0, d.x)
		for lz: float in [-5.7, 0.0, 5.7]:
			for lx: float in [-1.72, 1.72]:
				var q: Vector3 = p + d * lz + right * lx
				var dx: float = absf(fposmod(q.x + pitch * 0.5, pitch) - pitch * 0.5)
				var dz: float = absf(fposmod(q.z + pitch * 0.5, pitch) - pitch * 0.5)
				var off: float = minf(dx, dz)
				if off > worst:
					worst = off
					worst_p = q
		seg += 0.25
	print("车身外廓离路中心线最大 %.2f m（路缘 8.00，超出 %.2f）@ %s" % [worst, worst - 8.0, worst_p])
	quit()
