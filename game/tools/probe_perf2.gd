extends SceneTree
## 诊断：分别隐藏城市/地铁，看软渲染下的成本分布

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.2).timeout
	var city: Node3D = scene.get_node("City")
	var vis: Node = city.get_node_or_null("Visible") if city.get_node_or_null("Visible") != null else city
	print("city children=", city.get_child_count())
	await _measure("all", 0)
	city.visible = false
	await _measure("city_off", 0)
	city.visible = true
	var metro: Node = scene.get_node_or_null("Metro")
	if metro != null:
		metro.visible = false
	await _measure("metro_off", 0)
	quit()

func _measure(tag: String, _q: int) -> void:
	var t0: int = Time.get_ticks_usec()
	for i in 30:
		await process_frame
	var dt: float = float(Time.get_ticks_usec() - t0) / 30.0 / 1000.0
	print("%s avg=%.1fms" % [tag, dt])
