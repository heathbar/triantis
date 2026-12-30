extends "res://scripts/siege/siege_defense.gd"

const OUT_TIME := 0.5

var _pushed := 0.0


func _animate(delta: float) -> void:
	_pushed = maxf(_pushed - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var touching := _touching()
	if touching.is_empty():
		return
	_cooldown = stat("interval")
	_pushed = OUT_TIME
	for enemy in touching:
		_shove(enemy, global_position.direction_to(enemy.global_position) * effect(stat("shove")))
		enemy.take_damage(_damage(), _credit())


func _frame() -> int:
	var t := _pushed / OUT_TIME
	if t > 0.9:
		return 1
	return 3 if t > 0.5 else ceili(t * 4.0)
