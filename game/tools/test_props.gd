extends SceneTree
## 检查广场椅子 / 树 / 围栏有没有碰撞体
func _initialize() -> void:
	_run.call_deferred()


func _probe(space: PhysicsDirectSpaceState3D, base: Vector3, off: Vector3, label: String) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	q.shape = sh
	q.transform = Transform3D(Basis(), base + off)
	var hits: Array = space.intersect_shape(q, 4)
	print("PROP %-16s %s" % [label, "有碰撞 ✓" if not hits.is_empty() else "没有碰撞 ✗"])


func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro = scene.get_node("Metro")
	var base: Vector3 = metro.stations[1].global_position
	var space: PhysicsDirectSpaceState3D = (scene as Node3D).get_world_3d().direct_space_state
	_probe(space, base, Vector3(8.6, 0.30, 18.4), "广场椅坐板")
	_probe(space, base, Vector3(8.6, 0.80, 18.62), "广场椅靠背")
	_probe(space, base, Vector3(10.2, 0.40, 12.6), "树池")
	_probe(space, base, Vector3(10.2, 1.60, 12.6), "树干")
	_probe(space, base, Vector3(-16.2, 1.60, 32.8), "角落树干")
	_probe(space, base, Vector3(-10.0, 0.55, 36.2), "站后围栏")
	_probe(space, base, Vector3(19.6, 0.55, 30.0), "侧边围栏")
	_probe(space, base, Vector3(0.0, 0.55, 36.2), "围栏缺口（应无）")
	quit()
