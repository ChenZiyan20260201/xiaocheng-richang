extends SceneTree
## 车厢连接处内部出图
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro = scene.get_node("Metro")
	var tr = metro.trains[0]
	tr.state = "dwell"
	tr.speed = 0.0
	tr.dwell_timer = 999.0
	tr._apply_transform()
	await physics_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 72.0
	cam.current = true
	cam.global_transform = tr.body_transform() * Transform3D(Basis(), Vector3(6.6, 1.55, 0.0))
	cam.look_at(tr.body_transform() * Vector3(9.7, 0.55, 0.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/train_joint.png")
	print("saved train_joint")
	quit()
