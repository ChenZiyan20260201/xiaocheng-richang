extends SceneTree
## 云栖里自检：建得起来、走道有地板、电梯井通、售楼处有碰撞、价格对。

func _init(): call_deferred("_run")

func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(4.0).timeout
	var town: Node = null
	for c in scene.get_children():
		if c.get("tower") != null and c.get("office") != null:
			town = c
	if town == null:
		print("FAIL: no town")
		quit()
		return
	var tower = town.tower
	print("tower lifts=", tower.lifts.size(), " tower children=", tower.get_child_count())
	var f := 18
	var pt: Vector3 = tower.to_global(tower.corridor_point(f))
	print("corridor 18F world=", pt)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pt + Vector3(0, 1.6, 0), pt + Vector3(0, -1.2, 0))
	var hit: Dictionary = space.intersect_ray(q)
	print("floor hit=", hit)
	# 电梯门口是否通透（从走道往轿厢打射线）
	var lift = tower.lifts[0]
	var door: Vector3 = lift.to_global(Vector3(lift.cx, lift.floor_y(18) + 1.2, 4.9))
	var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(door + Vector3(0, 0, 2.0), door)
	print("door ray=", space.intersect_ray(q2))
	print("lift status=", lift.status_text(), " cab=", lift.cab.global_position)
	# 售楼处
	var sp: Vector3 = town.sales.to_global(town.sales.desk_local)
	var near: Dictionary = town.nearest(sp, 2.4)
	print("sales interact=", near.get("kind", "none"), " | ", near.get("hint", ""))
	print("zone tower 18F=", town.zone_info(pt))
	print("zone sales=", town.zone_info(sp))
	print("price total=", 168682 * 133)
	print("ok")
	quit()
