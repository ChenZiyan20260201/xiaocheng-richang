extends SceneTree
## v2.2.x 验收：楼板有没有洞 / 有没有出入口 / 门能不能走出去
var scene: Node
var space: PhysicsDirectSpaceState3D

func _initialize() -> void: _run.call_deferred()

func _hit_down(x: float, y: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.4, z), Vector3(x, y - 4.0, z))
	q.collision_mask = 1 | 2
	var r: Dictionary = space.intersect_ray(q)
	return r.position.y if r else -999.0

func _grid(who: String, to_global: Callable, x0: float, x1: float, z0: float, z1: float,
		yof: Callable, floors: Array, step := 0.8) -> void:
	var bad: Array = []
	var home_core_x: float = -4.3
	var off_core_x: float = 1.8
	for f in floors:
		var y: float = yof.call(f)
		var x: float = x0
		while x <= x1:
			var z: float = z0
			while z <= z1:
				var g: Vector3 = to_global.call(Vector3(x, 0, z))
				var hit: float = _hit_down(g.x, y + 0.4, g.z)
				if hit < y - 0.55:
					var in_core: bool = x < home_core_x if who == "住宅" else (x >= off_core_x and x <= 7.2)
					bad.append("(%dF %.1f,%.1f 落点%.2f%s)" % [f, x, z, hit, " 梯井内" if in_core else " ⚠梯井外"])
				z += step
			x += step
	print("%s 楼板漏洞：%s" % [who, "无 ✓" if bad.is_empty() else str(bad.size()) + " 处 → " + str(bad.slice(0, 6))])

func _walk(player: CharacterBody3D, world_dir: Vector3, secs: float) -> void:
	var l: Vector3 = player.global_transform.basis.inverse() * world_dir
	player.touch_move = Vector2(l.x, l.z).normalized()
	await create_timer(secs).timeout
	player.touch_move = Vector2.ZERO

func _run() -> void:
	scene = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	space = scene.get_world_3d().direct_space_state
	var town = scene.get_node("Neighborhood")
	var home = town.home
	var office = town.office
	var player: CharacterBody3D = scene.get_node("Player")

	_grid("住宅", home.to_global, -7.7, 7.7, -6.1, 6.1, home._y, [2, 3, 4, 5, 6])
	_grid("写字楼", office.to_global, -12.4, 12.4, -9.6, 9.6, office.fy, [1, 2, 15, 33], 1.6)

	# 住宅 1F：从门厅往东走出门
	player.global_position = home.to_global(Vector3(4.0, home._y(1) + 0.3, 0.6))
	await physics_frame
	await physics_frame
	await _walk(player, Vector3(1, 0, 0), 1.8)
	var out_x: float = home.to_local(player.global_position).x
	print("住宅 1F 走出大门：x=%.2f（门在 x=8.00）%s，y=%.2f" % [out_x, "✓ 已经到室外" if out_x > 8.6 else "✗ 被挡住",
		player.global_position.y])

	# 写字楼 1F：从大堂往 -z 走出入口
	player.global_position = office.to_global(Vector3(0.0, office.fy(1) + 0.3, -5.0))
	await physics_frame
	await physics_frame
	await _walk(player, Vector3(0, 0, -1), 2.4)
	var ol: Vector3 = office.to_local(player.global_position)
	print("写字楼 1F 走出大门：z=%.2f（门在 z=-10.00）%s，y=%.2f" % [ol.z,
		"✓ 已经到室外" if ol.z < -10.8 else "✗ 被挡住", player.global_position.y])
	quit()
