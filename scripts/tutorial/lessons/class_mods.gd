extends "res://scripts/tutorial/lesson.gd"
## Bosses and Class Mods: into the second chapter's shop, where everyone
## picks a Class Mod, to keep for the last chapter.


func _init() -> void:
	title = "Bosses and Class Mods"
	text = ["A boss waits at the end of every act of the Campaign, and every 5th wave in the Arena.",
		"Beat it and you pick a Class Mod: it changes how your gun or melee weapon works for the rest of the run. Pick the same branch again and it gets better, up to stage 3.",
		"We'll skip the boss for now. {X} shows a card's three stages."]
	task = "Pick a Class Mod, then READY UP"
	keyboard = "arrows and Enter, X shows the stages"
	goal = 0
	starts = 5000.0


func run() -> void:
	await get_there()
	if not skipped:
		running = true
		var on_card := task
		task = "Step onto the mat by the shop's door"
		game.tutorial_hud.show_task(self)
		task = on_card
	await game.into_shop(self)
	running = false
	game.tutorial_hud.hide_task()
	if not skipped:
		await game.show_card(self, false)
		await game._pick_class_mods(game.run_seed, "CLASS MOD")
	game.next_chapter()


func draw_over(canvas: CanvasItem) -> void:
	if running:
		draw_mat_pointer(canvas)
