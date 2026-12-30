extends "res://scripts/siege/defenses/shooter.gd"

const TRIES := 6


func _pick() -> Enemy:
	var seen: Array = game.crowd.within(global_position, stat("range"))
	seen.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.health > b.health)
	for enemy: Enemy in seen.slice(0, TRIES):
		if _in_the_open(enemy):
			return enemy
	return null


# At this range there's often a wall in between.
func _in_the_open(enemy: Enemy) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, enemy.global_position, PhysicsLayers.WALLS)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
