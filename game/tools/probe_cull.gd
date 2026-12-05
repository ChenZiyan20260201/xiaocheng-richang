extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var city: Node = scene.get_node("City")
	var total: int = 0
	var vis: int = 0
	for c in city.get_children():
		if c is StaticBody3D:
			total += 1
			if c.visible:
				vis += 1
	print("total_bodies=%d visible=%d radius=%.0f" % [total, vis, float(city.get("cull_radius"))])
	quit()
