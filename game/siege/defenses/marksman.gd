extends "res://game/siege/defenses/shooter.gd"

const TRIES := 6


func _pick() -> Enemy:
	var seen: Array = game.crowd.within(global_position, stat("range"))
	seen.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.health > b.health)
	# At this range there's often a wall in between.
	for enemy: Enemy in seen.slice(0, TRIES):
		if _in_the_open(enemy):
			return enemy
	return null
