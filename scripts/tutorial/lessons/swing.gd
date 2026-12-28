extends "res://scripts/tutorial/lessons/shoot.gd"
## Melee weapons: everyone knocks out a couple of enemies with theirs.


func _init() -> void:
	title = "Swing"
	picture = "swing"
	text = ["{RT} swings your melee weapon at enemies that get close. Hold it to keep swinging.",
		"You can't shoot while you swing."]
	task = "Knock out 2 enemies with {RT}"
	keyboard = "Space or the right mouse button"
	goal = 2
	starts = 800.0


func note_for(player: Player) -> String:
	return player.melee_name()


func counts(player: Player, _enemy: Enemy) -> bool:
	return by_melee(player)
