extends Area2D

signal collected(pos: Vector2)

const RADIUS := 14.0

var _time := 0.0
var _taken := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(_time * 4.0) * 0.08
	draw_circle(Vector2.ZERO, RADIUS * pulse * 1.9, Color(1.0, 0.82, 0.3, 0.10))
	draw_arc(Vector2.ZERO, RADIUS + 7.0 + sin(_time * 3.0) * 2.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.35, 0.35), 2.0)
	draw_circle(Vector2.ZERO, RADIUS * pulse, Color(1.0, 0.78, 0.22))
	draw_circle(Vector2.ZERO, RADIUS * pulse * 0.55, Color(1.0, 0.93, 0.6))


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body is CharacterBody2D:
		return
	_taken = true
	collected.emit(global_position)
	set_deferred("monitoring", false)
	queue_free()
