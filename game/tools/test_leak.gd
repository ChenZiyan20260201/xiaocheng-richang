extends SceneTree
## 站台抬头漏天检测：从站台视高向各个方向打射线，
## 只要射线在“车站平面轮廓内”越过顶板上表面（y > CEIL_Y+0.4 且 |x|<31.5、|z|<11.0）
## 却什么也没撞到，说明从站里能直接看到外面的天/城市 → 漏。

const EYE_OFFSET := 1.65
const CEIL_Y := -5.85
const BOX_HALF_X := 32.0
const BOX_HALF_Z := 11.4
const PLATFORM_Y := -9.6

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/game/game.tscn").instantiate()
	root.add_child(scene)
	await create_timer(1.8).timeout
	var metro: MetroSystem = scene.get_node("Metro")
	var st: MetroStation = metro.stations[0]
	var space: PhysicsDirectSpaceState3D = st.get_world_3d().direct_space_state
	var base: Vector3 = st.global_position
	var leaks := 0
	var rays := 0
	var samples := []
	for ix in range(-24, 25, 6):
		for iz in [-4.5, -1.5, 1.5, 4.5]:
			samples.append(base + Vector3(float(ix), PLATFORM_Y + EYE_OFFSET, float(iz)))
	for origin in samples:
		for yaw_i in range(0, 360, 15):
			for elev in [8.0, 18.0, 30.0, 45.0, 60.0, 78.0]:
				var yaw := deg_to_rad(float(yaw_i))
				var el := deg_to_rad(elev)
				var dir := Vector3(cos(el) * cos(yaw), sin(el), cos(el) * sin(yaw)).normalized()
				rays += 1
				var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 90.0)
				var hit: Dictionary = space.intersect_ray(q)
				# 真正的漏光 = 射线一路没撞到任何东西（直接射到天上/城里去了）
				if hit.is_empty():
					leaks += 1
					if leaks <= 8:
						print("  漏光射线 起点(%.1f,%.1f,%.1f) yaw=%d 仰角=%.0f" % [origin.x - base.x, origin.y - PLATFORM_Y, origin.z - base.z, yaw_i, elev])
	print("  射线 %d 条，越顶漏光 %d 条" % [rays, leaks])
	print("RESULT: " + ("PASS 无漏光" if leaks == 0 else "FAIL 仍有漏光"))
	quit()
