extends SceneTree
## 三档画质预算探针：楼栋数 / 平均帧时间（含地铁与公交）

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.0).timeout
	var city: Node = scene.get_node("City")
	var cfg: String = str(ProjectSettings.get_setting("application/config/name"))
	print("project=", cfg)
	for q in 3:
		var qs: Node = root.get_node_or_null("Settings")
		if qs != null:
			qs.set("quality", q)
		scene.call("_apply_quality")
		await create_timer(0.6).timeout
		var t0: int = Time.get_ticks_usec()
		var n: int = 0
		for i in 60:
			await process_frame
			n += 1
		var dt: float = float(Time.get_ticks_usec() - t0) / float(n) / 1000.0
		print("quality=%d grid=%d avg_frame=%.1fms fps=%.0f" % [q, int(city.get("grid_size")), dt, 1000.0 / dt])
	quit()
