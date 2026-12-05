extends SceneTree
## 站在地铁站周边一圈的点上，看会不会掉下去（找没有地面 / 没有围挡的地方）
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro = scene.get_node("Metro")
	var base: Vector3 = metro.stations[1].global_position
	var pl: Node3D = scene.get_node("Player")
	var bad: Array = []
	for z in [-30.0, -24.0, -18.0, -12.0, -6.0, 0.0, 6.0, 14.0, 20.0, 26.0, 32.0, 38.0, 42.0]:
		for x in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
			pl.global_position = base + Vector3(x, 1.2, z)
			pl.set("velocity", Vector3.ZERO)
			await create_timer(0.45).timeout
			var y: float = pl.global_position.y - base.y
			if y < -1.5:
				bad.append("x=%.0f z=%.0f y=%.1f" % [x, z, y])
	print("GROUNDTEST 掉下去的点：%d 个" % bad.size())
	for b in bad:
		print("  ", b)
	quit()
