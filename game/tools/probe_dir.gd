extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.5).timeout
	var metro = scene.get_node("Metro")
	var base: Vector3 = metro.stations[0].global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 66.0
	cam.current = true
	for face in [1.0, -1.0]:
		cam.global_position = base + Vector3(4.6, -8.30, face * 2.9)
		cam.look_at(base + Vector3(5.9, -6.85, face * 5.98))
		await RenderingServer.frame_post_draw
		var za: Vector2 = cam.unproject_position(base + Vector3(4.0, -6.85, face * 5.98))
		var zb: Vector2 = cam.unproject_position(base + Vector3(6.0, -6.85, face * 5.98))
		print("FACE %+.0f  world x=4 -> screen %.0f ; x=6 -> screen %.0f ; +x 在屏幕%s" % [
			face, za.x, zb.x, "右边" if zb.x > za.x else "左边"])
		print("   该侧对应列车：%s" % ("东行 dir=+1（往 +x）" if face > 0.0 else "西行 dir=-1（往 -x）"))
	quit()
