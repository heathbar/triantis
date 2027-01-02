extends "res://game/siege/siege_defense.gd"

const SHOW_TIME := 0.8
const HEAL_COLOR := Color(0.5, 1.0, 0.6)

var _healed: Node2D
var _show := 0.0


func _animate(delta: float) -> void:
	_show = maxf(_show - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var worst: Node = null
	for player in _players_in_range():
		if player.health < player.max_health and (worst == null or player.health < worst.health):
			worst = player
	if worst == null:
		return
	_cooldown = stat("interval") / effect(1.0)
	_show = SHOW_TIME
	_healed = worst
	worst.heal(1, _credit())


func _frame() -> int:
	return 1 if _show > 0.0 or _cooldown == 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _show <= 0.0 or not is_instance_valid(_healed):
		return
	var t := 1.0 - _show / SHOW_TIME
	for i in 3:
		var at := (to_local(_healed.global_position) + Vector2(i * 8 - 8, -16.0 - 14.0 * t - 4.0 * (i % 2))).round()
		canvas.draw_rect(Rect2(at - Vector2(3, 1), Vector2(6, 2)), Color(HEAL_COLOR, 1.0 - t))
		canvas.draw_rect(Rect2(at - Vector2(1, 3), Vector2(2, 6)), Color(HEAL_COLOR, 1.0 - t))
