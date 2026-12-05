extends SceneTree

class Probe extends CharacterBody3D:
	var dir := Vector3.ZERO
	var frames := 0
	var limit := 90
	var speed := 3.4
	signal done(pos: Vector3)

	func _ready() -> void:
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.72
		cs.shape = cap
		cs.position.y = 0.86
		add_child(cs)
		collision_layer = 0
		collision_mask = 1 | 2
		floor_max_angle = deg_to_rad(50.0)

	func _physics_process(delta: float) -> void:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		velocity.y -= 20.0 * delta
		move_and_slide()
		frames += 1
		if frames >= limit:
			set_physics_process(false)
			done.emit(global_position)

var results: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _check(name: String, ok: bool, detail: String) -> void:
	results.append("%s %s  %s" % ["PASS" if ok else "FAIL", name, detail])

func _probe(base: Vector3, start: Vector3, dir: Vector3, limit: int = 90) -> Vector3:
	var p := Probe.new()
	p.position = base + start
	p.dir = dir
	p.limit = limit
	root.add_child(p)
	var pos: Vector3 = await p.done
	p.queue_free()
	return pos

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.5).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position

	var p1: Vector3 = await _probe(base, Vector3(13.4, -9.4, 3.0), Vector3(0, 0, 1), 60)
	_check("screen_door_closed", p1.z - base.z < 6.05 and p1.z - base.z > 4.8, "z=%.2f (门线 6.00)" % (p1.z - base.z))

	# MetroSystem 每帧会用 set_screen_doors(train != null) 覆盖手动开门，测试期间先停掉它的 _process
	metro.set_process(false)
	st.set_screen_doors(true)
	await create_timer(0.7).timeout
	var p2: Vector3 = await _probe(base, Vector3(13.4, -9.4, 3.0), Vector3(0, 0, 1), 60)
	# 门开后人能穿过门线（x=13.4 前方就是停站列车车厢，包体最终被车厢挡住，停在 ~5.9）
	var blk: bool = false
	for b in st._screen_blockers:
		if b is CollisionShape3D and not b.disabled:
			blk = true
	_check("screen_door_open", p2.z - base.z > 5.80 and not blk,
		"z=%.2f（门线 5.98，之后被车厢挡住）挡住门洞的碰撞体=%s" % [p2.z - base.z, "有" if blk else "无"])
	st.set_screen_doors(false)
	metro.set_process(true)

	var p3: Vector3 = await _probe(base, Vector3(2.6, -3.95, 0.6), Vector3(-1, 0, 0), 150)
	_check("escalator_descend", p3.y - base.y < -7.5, "y=%.2f (应降到 -9.6)" % (p3.y - base.y))

	var p4: Vector3 = await _probe(base, Vector3(1.6, -3.9, 0.6), Vector3(0, 0, -1), 60)
	_check("escalator_side", p4.z - base.z > -1.2, "z=%.2f (栏板 z=-0.1)" % (p4.z - base.z))

	var p5: Vector3 = await _probe(base, Vector3(-4.0, -5.4, -3.6), Vector3(0, 0, 1), 60)
	_check("stair_mid_rail", p5.z - base.z < -2.3, "z=%.2f (扶手 z=-2.5)" % (p5.z - base.z))

	for st2 in [[Vector3(4.62, 0.6, 17.0), Vector3(0.45, 0, 0), "side_L"],
			[Vector3(-4.62, 0.6, 17.0), Vector3(-0.45, 0, 0), "side_R"],
			[Vector3(0.0, 0.6, 22.45), Vector3(0, 0, 0.45), "north"],
			[Vector3(4.90, 0.6, 21.0), Vector3(0.45, 0, 0), "outer_edge"]]:
		var p6: Vector3 = await _probe(base, st2[0], st2[1], 90)
		_check("entrance_" + str(st2[2]), p6.y - base.y > -0.60, "y=%.2f" % (p6.y - base.y))
	# 从街面正常走进出入口（应一路下到站厅，不掉出地图）
	var p7: Vector3 = await _probe(base, Vector3(0.0, 0.8, 20.6), Vector3(0, 0, -1), 260)
	_check("entrance_descend", p7.y - base.y < -3.9 and p7.y - base.y > -4.6, "y=%.2f (站厅 -4.2)" % (p7.y - base.y))

	print("==== collide tests ====")
	for r in results:
		print(r)
	quit()
