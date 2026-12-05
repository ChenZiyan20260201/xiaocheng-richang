extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var st: MetroStation = scene.get_node("Metro").stations[0]
	print("== station local shapes near y=-5.45 ==")
	_walk(st)
	quit()

func _walk(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var p: Vector3 = c.global_position - (n.get_parent() as Node3D).global_position if false else c.global_position
			var sz: Vector3 = (c.shape as BoxShape3D).size
			print("%s shape @ (%.2f,%.2f,%.2f) size (%.2f,%.2f,%.2f) parent=%s" % [c.name, p.x, p.y, p.z, sz.x, sz.y, sz.z, c.get_parent().name])
		_walk(c)
