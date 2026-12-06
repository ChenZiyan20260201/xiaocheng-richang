extends SceneTree
## 云栖里平面自检：走道四周封闭、楼梯门能进、电梯门洞对得上

func _init(): call_deferred("_run")

func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(4.0).timeout
	var town: Node = null
	for c in scene.get_children():
		if c.get("tower") != null:
			town = c
	var tower = town.tower
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var f := 18
	var y: float = tower.fy(f)
	var o: Vector3 = tower.to_global(Vector3(0.0, y + 1.2, 5.6))
	for d in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
		var tgt: Vector3 = tower.to_global(Vector3(0.0, y + 1.2, 5.6) + d * 9.0)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(o, tgt)
		var hit: Dictionary = space.intersect_ray(q)
		print("dir ", d, " -> ", hit.get("position", "none"), " d=", o.distance_to(hit["position"]) if not hit.is_empty() else -1.0)
	# 楼梯门（18F 从走道进楼梯间）
	var so: Vector3 = tower.to_global(Vector3(-3.0, y + 1.2, -5.4))
	var sq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(so, tower.to_global(Vector3(-3.0, y + 1.2, -1.0)))
	print("stair door ray=", space.intersect_ray(sq))
	# 电梯门洞（走道 -> 轿厢井，轿厢此时在 1F）
	var lo: Vector3 = tower.to_global(Vector3(1.0, y + 1.2, 5.4))
	var lq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(lo, tower.to_global(Vector3(1.0, y + 1.2, 2.0)))
	print("lift opening ray=", space.intersect_ray(lq))
	# 从走道走到 2 户门口是否通
	print("unit door at 18F exists=", tower.unit_name(18, 0))
	print("ok")
	quit()
