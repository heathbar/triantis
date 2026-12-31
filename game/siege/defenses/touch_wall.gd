extends "res://game/siege/siege_defense.gd"


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var touching := _touching()
	if touching.is_empty():
		return
	_cooldown = stat("interval")
	for enemy in touching:
		_hurt(enemy, _damage())
		if item.has("dot") and not enemy.is_dead():
			_dose(enemy, item["dot"], item["dot"]["kind"])
