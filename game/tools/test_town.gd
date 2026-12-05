extends SceneTree
## v2.2.0 验收探针：出生点 / 楼梯连通 / 楼梯间门洞 / 电梯厅 / 电脑交互点

var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_run.call_deferred()


func _down(x: float, z: float, from_y: float, drop := 6.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, from_y - drop, z), 1)
	var hit := _space.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -999.0


func _blocks(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.10
	q.shape = sh
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), p)
	return not _space.intersect_shape(q, 2).is_empty()


## 从 1F 走到顶：北端平台 → A 跑 → 中间平台 → B 跑；按解析高度逐点核对台阶面
func _walk_stairs(origin: Vector3, w: float, fh: float, floors: int, tag: String) -> void:
	var half: float = w * 0.5
	var ax: float = origin.x + half + 0.04 + (w - 0.08) * 0.25
	var bx: float = origin.x + 0.04 + (w - 0.08) * 0.25
	var z_a0: float = origin.z + 1.2
	var z_mid0: float = origin.z + 3.6
	var tread: float = 2.4 / 9.0
	var rise: float = fh * 0.5 / 9.0
	var bad := 0
	for f in range(1, floors + 1):
		var y0: float = origin.y + float(f - 1) * fh
		var samples: Array = []   # [x, z, 期望高度]
		var z: float = origin.z + 0.15
		while z <= z_a0 - 0.06:
			samples.append([origin.x + half, z, y0])
			z += 0.2
		z = z_a0 + 0.05
		while z <= z_mid0 - 0.05:
			var i: int = int(floor((z - z_a0) / tread))
			samples.append([ax, z, y0 + float(mini(i + 1, 9)) * rise])
			z += 0.2
		z = z_mid0 + 0.05
		while z <= z_mid0 + 1.15:
			samples.append([origin.x + half, z, y0 + fh * 0.5])
			z += 0.2
		z = z_mid0 - 0.05
		while z >= z_a0 + 0.05:
			var j: int = int(floor((z_mid0 - z) / tread))
			samples.append([bx, z, y0 + fh * 0.5 + float(mini(j + 1, 9)) * rise])
			z -= 0.2
		for s in samples:
			var expect: float = s[2]
			var hy: float = _down(s[0], s[1], expect + 0.45, 1.0)
			if absf(hy - expect) > 0.13:
				bad += 1
				if bad <= 6:
					print("  %s %dF 高度不符：期望 %.2f 实测 %.2f @(%.2f, %.2f)" % [tag, f, expect, hy, s[0], s[1]])
	print("STAIR %-8s 1F→%dF：%s" % [tag, floors + 1, "每一格都踩得实 ✓" if bad == 0 else "%d 处异常 ✗" % bad])


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	_space = (scene as Node3D).get_world_3d().direct_space_state
	var player: CharacterBody3D = scene.get_node("Player")
	var town = scene.get_node("Neighborhood")

	var p: Vector3 = player.global_position
	print("SPAWN 位置 (%.2f, %.2f, %.2f) 落地=%s" % [p.x, p.y, p.z, player.is_on_floor()])
	print("SPAWN 站在 %s" % town.zone_info(p))
	print("SPAWN 脚下地面 y=%.2f" % _down(p.x, p.z, p.y + 0.2, 2.0))

	# 楼梯
	var hp: Vector3 = town.home.global_position
	var op: Vector3 = town.office.global_position
	_walk_stairs(Vector3(-7.9, 0.12, -6.3) + hp, 3.6, 3.0, 5, "住宅")
	_walk_stairs(Vector3(1.8, 0.12, -1.6) + op, 5.4, 3.4, 32, "写字楼")

	# 楼梯间门洞：住宅 1F~6F 门口要通，楼梯间南墙要挡
	for f in range(1, 7):
		var ly: float = 0.12 + float(f - 1) * 3.0 + 0.9
		var door := Vector3(-4.3, ly, -5.7) + hp
		var wall := Vector3(-4.3, ly, -3.0) + hp
		var south := Vector3(-6.0, ly, -0.19) + hp
		print("HOME %dF 楼梯门 %s · 邻墙 %s · 南墙 %s" % [
			f, "通 ✓" if not _blocks(door) else "堵 ✗",
			"挡 ✓" if _blocks(wall) else "通（应挡）✗",
			"挡 ✓" if _blocks(south) else "通（应挡）✗"])

	# 电梯厅：1~33F 都要有地板、都要能按到电梯
	var miss := 0
	for f in range(1, 34):
		var ep: Vector3 = town.office.to_global(town.office.elev_points[f - 1])
		var fy: float = _down(ep.x, ep.z, ep.y + 0.6, 1.2)
		if absf(fy - (ep.y - 0.06)) > 0.25:
			miss += 1
		var hit: Dictionary = town.nearest(ep, 2.4)
		if hit.is_empty() or String(hit.get("kind", "")) != "elev" or int(hit.get("floor", -1)) != f:
			miss += 1
	print("ELEV 1~33F 电梯厅地板 + 呼叫点：%s" % ("全 OK ✓" if miss == 0 else "%d 处异常 ✗" % miss))

	# 电脑交互
	var home_pc: Vector3 = town.home.to_global(town.home.pc_local)
	var h1: Dictionary = town.nearest(home_pc + Vector3(-0.85, 0.0, 0.0), 2.4)
	print("PC 家里电脑 %s（%s）" % ["可交互 ✓" if not String(h1.get("kind", "")) == "" else "找不到 ✗",
		String(h1.get("where", "-"))])
	var pc_bad := 0
	for i in town.office.pc_points.size():
		var wp: Vector3 = town.office.to_global(town.office.pc_points[i])
		var hi: Dictionary = town.nearest(wp, 2.4)
		if String(hi.get("kind", "")) != "pc":
			pc_bad += 1
	print("PC 公司工位电脑 %d 台：%s" % [town.office.pc_points.size(),
		"全部可交互 ✓" if pc_bad == 0 else "%d 台找不到 ✗" % pc_bad])

	# 33F 老板办公室：地板 + 玻璃门能进
	var boss_y: float = 0.12 + 32.0 * 3.4
	print("OFFICE 33F 楼面 y=%.2f 实测 y=%.2f" % [boss_y, _down(op.x, op.z, boss_y + 2.0, 3.0)])
	quit()
