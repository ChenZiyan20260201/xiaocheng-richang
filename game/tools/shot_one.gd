extends SceneTree
## SHOT_VIEW="name:x,y,z:tx,ty,tz" 单张出图
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var spec: String = OS.get_environment("SHOT_VIEW")
	var parts: PackedStringArray = spec.split(":")
	var p1: PackedStringArray = parts[1].split(",")
	var p2: PackedStringArray = parts[2].split(",")
	var from := Vector3(float(p1[0]), float(p1[1]), float(p1[2]))
	var to := Vector3(float(p2[0]), float(p2[1]), float(p2[2]))
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	scene.get_node("City").set("cull_radius", 100000.0)  # 截图时关掉远景裁剪
	var metro: MetroSystem = scene.get_node("Metro")
	var base: Vector3 = metro.stations[0].global_position
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 68.0
	cam.near = 0.06
	cam.current = true
	cam.global_position = base + from
	cam.look_at(base + to)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, parts[0]])
	print("saved ", parts[0])
	quit()
