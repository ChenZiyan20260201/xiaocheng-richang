extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var coins: Node2D = $Coins
@onready var score_label: Label = $UI/ScoreLabel
@onready var hint_label: Label = $UI/HintLabel

var score := 0
var _total := 0
var _demo := false


func _ready() -> void:
	_total = coins.get_child_count()
	_update_score_label()
	for coin in coins.get_children():
		coin.collected.connect(_on_coin_collected)
	# 自动演示模式：godot -- --demo
	_demo = OS.get_cmdline_user_args().has("--demo")


func _on_coin_collected(_pos: Vector2) -> void:
	score += 1
	_update_score_label()


func _update_score_label() -> void:
	if score >= _total and _total > 0:
		score_label.text = "全部收集完成！"
		hint_label.text = "按方向键 / WASD 移动"
	else:
		score_label.text = "金币 %d / %d" % [score, _total]


func _process(_delta: float) -> void:
	if not _demo:
		return
	var targets := coins.get_children()
	if targets.is_empty():
		_release_all()
		return
	var target: Node2D = targets[0]
	var best := INF
	for c in targets:
		var d: float = player.global_position.distance_to(c.global_position)
		if d < best:
			best = d
			target = c
	var offset: Vector2 = target.global_position - player.global_position
	_set_action(&"move_right", offset.x > 14.0)
	_set_action(&"move_left", offset.x < -14.0)
	_set_action(&"move_down", offset.y > 14.0)
	_set_action(&"move_up", offset.y < -14.0)


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in [&"move_right", &"move_left", &"move_up", &"move_down"]:
		Input.action_release(a)
