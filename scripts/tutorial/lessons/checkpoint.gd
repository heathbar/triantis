extends "res://scripts/tutorial/lesson.gd"
## Checkpoints: onto the mat by the shop's door, and in.


func _init() -> void:
	title = "Checkpoints"
	picture = "checkpoint"
	text = ["Every chapter of the Campaign ends at a checkpoint, with a shop. Stand on the mat by its door to go in.",
		"With other squads in the game, everyone waits for everyone: the lights over the door turn green as each squad gets to its own mat."]
	task = "Step onto the mat by the shop's door"
	goal = 0
	starts = 2060.0


func run() -> void:
	await get_there()
	if not skipped:
		await game.show_card(self)
		running = true
		game.tutorial_hud.show_task(self)
	await game.into_shop(self)
	running = false
	game.tutorial_hud.hide_task()


func draw_over(canvas: CanvasItem) -> void:
	if running:
		draw_mat_pointer(canvas)
