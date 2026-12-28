extends "res://scripts/tutorial/lesson.gd"
## The tide: the last chapter, played as in a real run.


func _init() -> void:
	title = "The Tide"
	picture = "tide"
	text = ["In the Campaign your squad fights its way along a lane while the tide rolls in behind you.",
		"It hurts for as long as you touch it, and it swallows the enemies and resources it reaches. Keep moving forward."]
	task = "Get to the shop before the tide does"
	goal = 0
	starts = 5400.0


func run() -> void:
	await get_there()
	if not skipped:
		await game.show_card(self)
		running = true
		game.start_tide()
		game.tutorial_hud.show_task(self)
		while game.is_wave_running() and not skipped:
			await game.ticked
	running = false
	game.tutorial_hud.hide_task()
	game._end_segment()
