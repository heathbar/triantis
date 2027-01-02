extends "res://game/siege/siege_defense.gd"

const Blast := preload("res://game/equipment/blast.gd")
const PUSH := 40.0
const FIZZ := 0.35


func set_rubble(on: bool) -> void:
	if on and not rubble:
		for enemy: Enemy in game.crowd.within(global_position, stat("radius")):
			_hurt(enemy, _damage(), global_position.direction_to(enemy.global_position) * PUSH)
		Blast.spawn(get_parent(), global_position, stat("radius"))
	super(on)


func _frame() -> int:
	return 1 + int(_age / 0.1) % (_frames() - 1) if hp < max_hp * FIZZ and not ghost else 0
