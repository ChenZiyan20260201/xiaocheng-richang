extends SceneTree
## 门楣牌两面取景 + 反转方向验证
func render_frame() -> void:
	await create_timer(0.2).timeout


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	scene.get_node("City").set("cull_radius", 100000.0)
	var metro = scene.get_node("Metro")
	var base: Vector3 = metro.stations[0].global_position
	for tr in metro.trains:
		print("TRAIN %s dir=%d track_side=%s x=%.1f" % [tr.name, int(tr.dir), str(tr.track_side), float(tr.x)])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 66.0
	cam.near = 0.05
	cam.current = true
	var views := [
		["header_plus", Vector3(4.6, -8.30, 2.9), Vector3(5.9, -6.85, 5.98)],
		["header_minus", Vector3(4.6, -8.30, -2.9), Vector3(5.9, -6.85, -5.98)],
	]
	for v in views:
		cam.global_position = base + (v[1] as Vector3)
		cam.look_at(base + (v[2] as Vector3))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
		print("saved ", v[0])
	# 手动把两侧方向反过来，验证「←/→ + 终点站」都会翻
	metro.trains[0].dir = -1   # 让 +z 轨道那列车反向，牌面应该翻成「往 小城广场 ② →」
	await render_frame()
	cam.global_position = base + Vector3(4.6, -8.30, 2.9)
	cam.look_at(base + Vector3(5.9, -6.85, 5.98))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/header_plus_flip.png" % out)
	print("saved header_plus_flip")
	quit()
