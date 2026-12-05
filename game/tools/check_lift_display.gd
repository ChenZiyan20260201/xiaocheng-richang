extends SceneTree
## 验证：轿厢里/厅里的楼层显示；运行中打开选层面板人不会掉下去。
## 跑法：SHOT_OUT=$PWD/shots/v241 xvfb-run -a godot --path . --resolution 1440x900 -s tools/check_lift_display.gd
func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.2).timeout
	var town = scene.get_node("Neighborhood")
	var office = town.office
	var player: CharacterBody3D = scene.get_node("Player")
	var lift: Lift = office.lifts[0]

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62.0
	cam.near = 0.05
	cam.current = true

	# 站进轿厢，选 33F
	player.global_position = office.to_global(Vector3(lift.cx, office.fy(1) + 0.10, 1.7))
	await create_timer(0.5).timeout
	scene._interact()
	await create_timer(0.3).timeout
	town.floor_ui._on_pick(33)
	await create_timer(2.4).timeout

	var floor_before: int = lift.car_floor()
	var player_y0: float = player.global_position.y
	var cab_y0: float = lift.cab.position.y

	# 运行中打开楼层选择面板，等 3 秒
	town.floor_ui.open(lift.car_floor(), lift)
	await create_timer(3.0).timeout
	var player_y1: float = player.global_position.y
	var cab_y1: float = lift.cab.position.y
	var gap: float = player_y1 - cab_y1
	print("MOVE cab %.2f -> %.2f (%.2f) | player %.2f -> %.2f (%.2f) | gap %.2f | floor %d -> %d" % [
		cab_y0, cab_y1, cab_y1 - cab_y0, player_y0, player_y1, player_y1 - player_y0, gap,
		floor_before, lift.car_floor()])
	print("DISPLAY inside='%s' hall='%s'" % [
		lift._cab_floor_label.text, (lift._hall_labels[0] as Label3D).text])

	town.floor_ui.close()
	await create_timer(0.2).timeout

	# 轿厢里回看后壁的楼层屏
	cam.global_position = office.to_global(Vector3(lift.cx, lift.cab.position.y + 1.55, 2.30))
	cam.look_at(office.to_global(Vector3(lift.cx, lift.cab.position.y + 1.95, 0.3)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if out != "":
		root.get_texture().get_image().save_png("%s/cab_display.png" % out)

	town.floor_ui.close()
	await create_timer(0.3).timeout

	# 厅外看门楣那块显示条：镜头停在中途某一层
	var mid := 17
	var mid_y: float = office.fy(mid) + 1.62
	cam.global_position = office.to_global(Vector3(lift.cx + 0.2, mid_y, 6.6))
	cam.look_at(office.to_global(Vector3(lift.cx, office.fy(mid) + 2.62, 2.6)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if out != "":
		root.get_texture().get_image().save_png("%s/hall_display.png" % out)

	print("ok")
	quit()
