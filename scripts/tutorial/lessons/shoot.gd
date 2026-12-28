extends "res://scripts/tutorial/lesson.gd"
## Shooting: everyone knocks out a few enemies with their gun.

## The open field they come into (progress); the next lessons play there too.
const FIELD_FROM := 660.0
const FIELD_TO := 1880.0


func _init() -> void:
	title = "Shoot"
	picture = "shoot"
	text = ["Push {RS} the way you want to shoot: you keep firing while you hold it.",
		"Every class has its own gun, and none of them ever runs out of ammo."]
	task = "Shoot 3 enemies"
	keyboard = "aim with the mouse, hold the left button"
	goal = 3
	starts = 800.0


func note_for(player: Player) -> String:
	return player.gun_name()


func begin() -> void:
	var enemies := send_enemies(game.OURS, FIELD_FROM, FIELD_TO, 2 * game.all_players.size())
	enemies.every = 1.0 / game.all_players.size()
	enemies.target = _who_to_chase


## The nearest player who still has some to go: the others leave them to them.
func _who_to_chase(enemy: Enemy) -> Node2D:
	var best: Player = null
	for player: Player in game.all_players:
		if not player.is_dead() and not has_finished(player) and (best == null
				or enemy.global_position.distance_squared_to(player.global_position)
				< enemy.global_position.distance_squared_to(best.global_position)):
			best = player
	return best


func counts(player: Player, _enemy: Enemy) -> bool:
	return by_gun(player)
