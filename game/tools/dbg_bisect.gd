extends SceneTree
## 分组隐藏 + 像素差分，定位某个画面区域由哪些网格绘制

var _cam: Camera3D
var _meshes: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _grab() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(2.0).timeout
	var metro: Node = scene.get_node("Metro")
	var st: Node3D = metro.stations[0]
	var base: Vector3 = st.global_position
	_meshes = _all_mesh(st)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.fov = 70.0
	_cam.near = 0.06
	_cam.current = true
	_cam.global_position = base + Vector3(1.0, -1.2, 6.0)
	_cam.look_at(base + Vector3(-4.0, -7.5, 0.0), Vector3.UP)
	var ref: Image = await _grab()
	ref.save_png("/tmp/shots2/bis_ref.png")
	var groups := 30
	var per: int = int(ceil(float(_meshes.size()) / float(groups)))
	var results: Array = []
	for g in groups:
		var i0: int = g * per
		var i1: int = mini(_meshes.size(), i0 + per)
		for i in range(i0, i1):
			(_meshes[i] as MeshInstance3D).visible = false
		var img: Image = await _grab()
		for i in range(i0, i1):
			(_meshes[i] as MeshInstance3D).visible = true
		var d: float = _diff(ref, img, 500, 250, 1250, 600)
		results.append({"g": g, "d": d, "i0": i0, "i1": i1})
	results.sort_custom(func(a, b): return a["d"] > b["d"])
	for k in 6:
		var r: Dictionary = results[k]
		print("group=%d diff=%.0f idx=%d..%d" % [r["g"], r["d"], r["i0"], r["i1"]])
	quit()

func _diff(a: Image, b: Image, x0: int, y0: int, x1: int, y1: int) -> float:
	var s := 0.0
	var y := y0
	while y < y1:
		var x := x0
		while x < x1:
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			s += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			x += 3
		y += 3
	return s

func _all_mesh(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_mesh(c))
	return out
