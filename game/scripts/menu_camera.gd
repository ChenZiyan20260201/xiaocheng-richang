extends Camera3D
## 主菜单背景镜头：绕城市中心缓慢环绕。

@export var radius := 178.0
@export var height := 56.0
@export var speed := 0.05
@export var look_height := 34.0

var _time := 0.7


func _process(delta: float) -> void:
	_time += delta * speed
	global_position = Vector3(cos(_time) * radius, height, sin(_time) * radius)
	look_at(Vector3(0.0, look_height, 0.0), Vector3.UP)
