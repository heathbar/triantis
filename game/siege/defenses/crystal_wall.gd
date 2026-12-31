extends "res://game/siege/siege_defense.gd"

const SiegeShot := preload("res://game/siege/siege_shot.gd")
const SHOT_COLOR := Color(0.8, 0.55, 1.0)
const SCATTER := 0.25


func bounce_bullet(bullet: Node2D) -> bool:
	if is_dead():
		return false
	var shot := SiegeShot.new()
	shot.direction = -bullet.direction.rotated(randf_range(-SCATTER, SCATTER))
	shot.position = bullet.global_position + shot.direction * 6.0
	shot.damage = _damage()
	shot.speed = stat("speed")
	shot.lifetime = stat("reach") / shot.speed
	shot.size = Vector2(6, 3)
	shot.tint = SHOT_COLOR
	shot.shooter = _credit()
	shot.defense = self
	get_parent().add_child(shot)
	return true
