extends SceneTree
## 梯口围栏碰撞探针（沿用地铁 1 号站坐标系）
func _initialize() -> void:
	_run.call_deferred()


func _probe(space: PhysicsDirectSpaceState3D, base: Vector3, off: Vector3, label: String) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	q.shape = sh
	q.transform = Transform3D(Basis(), base + off)
	var hits: Array = space.intersect_shape(q, 4)
	print("MOUTH %-18s %s" % [label, "有碰撞 ✓" if not hits.is_empty() else "没有碰撞 ✗"])


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro = scene.get_node("Metro")
	var base: Vector3 = metro.stations[1].global_position
	var space: PhysicsDirectSpaceState3D = (scene as Node3D).get_world_3d().direct_space_state
	_probe(space, base, Vector3(0.0, 0.60, 10.12), "后部围栏中段")
	_probe(space, base, Vector3(-4.30, 0.60, 10.12), "后部围栏左端")
	_probe(space, base, Vector3(4.30, 0.60, 10.12), "后部围栏右端")
	_probe(space, base, Vector3(-4.68, 0.60, 16.0), "左侧栏板")
	_probe(space, base, Vector3(4.68, 0.60, 16.0), "右侧栏板")
	_probe(space, base, Vector3(-5.60, 0.60, 10.12), "后部围栏外侧（应无）")
	_probe(space, base, Vector3(0.0, 0.60, 22.9), "梯口下梯处（应无）")
	quit()
