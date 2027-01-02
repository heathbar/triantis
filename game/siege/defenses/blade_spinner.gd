extends "res://game/siege/siege_defense.gd"

const IDLE_FRAME := 0.14
const FAST_FRAME := 0.025

var _turn := 0.0
var _busy := 0.0


func can_echo() -> bool:
	return false


func _animate(delta: float) -> void:
	_busy = maxf(_busy - delta, 0.0)
	_turn += delta / (FAST_FRAME if _busy > 0.0 else IDLE_FRAME)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = stat("interval")
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		_busy = 0.6
		_hurt(enemy, _damage())


func _frame() -> int:
	return int(_turn) % _frames()
