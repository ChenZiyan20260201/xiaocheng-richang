extends CharacterBody2D

const SPEED := 320.0
const RADIUS := 22.0

var _facing := Vector2.RIGHT
var _bob := 0.0


func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir.length() > 0.15:
		_facing = dir.normalized()
	velocity = dir * SPEED
	move_and_slide()

	# 限制在屏幕内
	var rect := get_viewport_rect().size
	global_position = global_position.clamp(Vector2(RADIUS, RADIUS), rect - Vector2(RADIUS, RADIUS))

	_bob += delta
	queue_redraw()


func _draw() -> void:
	var squash := 1.0 + sin(_bob * 8.0) * 0.04 * (velocity.length() / SPEED)
	draw_circle(Vector2.ZERO, RADIUS * 1.6, Color(0.30, 0.85, 0.75, 0.12))
	draw_circle(Vector2.ZERO, RADIUS * squash, Color(0.32, 0.85, 0.76))
	draw_circle(Vector2.ZERO, RADIUS * squash * 0.62, Color(0.55, 0.96, 0.90))
	# 朝向小三角
	var tip := _facing * (RADIUS + 8.0)
	var side := _facing.orthogonal() * 6.0
	draw_colored_polygon(
		PackedVector2Array([tip, side, -side]),
		Color(1.0, 0.95, 0.7)
	)
