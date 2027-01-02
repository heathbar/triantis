extends "res://game/siege/siege_defense.gd"

const GLINT := 0.2

var _glint := 0.0


func take_enemy_hit(_amount: int, _at: Vector2) -> void:
	_glint = GLINT


func _animate(delta: float) -> void:
	_glint = maxf(_glint - delta, 0.0)


func _frame() -> int:
	return 1 if _glint > 0.0 else 0
