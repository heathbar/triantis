extends "res://scripts/siege/siege_defense.gd"


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var touching := _touching()
	if touching.is_empty():
		return
	_cooldown = stat("interval")
	for enemy in touching:
		enemy.take_damage(_damage(), _credit())
		if item.has("dot") and not enemy.is_dead():
			var dot: Dictionary = item["dot"]
			game.class_mod_fx.poison(enemy, strength(dot["dps"]), dot["secs"], 0.0, _credit(), false, dot["kind"], 0.0,
				dot["stacks"])
