extends SceneTree
func _init(): call_deferred("_run")
func _run():
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var office = scene.get_node("Neighborhood").office
	for l in office.lifts:
		var lift: Lift = l
		print("LIFT %s labels=%d cab_lbl=%s pos=%s" % [lift.tag, lift._hall_labels.size(),
			lift._cab_floor_label.text if lift._cab_floor_label else "null",
			str(lift._cab_floor_label.global_position) if lift._cab_floor_label else "-"])
		for i in [0, 16]:
			var lb: Label3D = lift._hall_labels[i]
			print("  hall[%d] text=%s gpos=%s visible=%s" % [i, lb.text, str(lb.global_position), str(lb.visible)])
	quit()
