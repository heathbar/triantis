extends "res://scripts/tutorial/lessons/next_door.gd"
## Fences: everyone shoots enemies in the lane next door through one.


func _init() -> void:
	title = "Fences"
	picture = "fences"
	text = ["In a Squads game every squad has a lane of its own, side by side, and the walls between them have fences.",
		"Shots fly through a fence, but nobody walks through it. You can help the squad next door!"]
	task = "Shoot 3 enemies through the fence"
	goal = 3
	starts = 3560.0
	beat_from = 3420.0
	beat_to = 3720.0
	enemies_from = 3340.0
	enemies_to = 4000.0


## (Whatever hits them does: they're all next door.)
func counts(_player: Player, _enemy: Enemy) -> bool:
	return true
