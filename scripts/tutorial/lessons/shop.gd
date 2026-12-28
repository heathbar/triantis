extends "res://scripts/tutorial/lesson.gd"
## The shop, at the end of the first chapter: a real one, but everyone has a
## list of things to try in it (scripts/tutorial/tutorial_shop.gd).

const TutorialShop := preload("res://scripts/tutorial/tutorial_shop.gd")


func _init() -> void:
	title = "The Shop"
	text = ["{UP}{DOWN} choose, {A} buys. Items change your stats or swap your equipment; Upgrade Kits make your gun and melee weapon better.",
		"Enemies get tougher all the time, so keep upgrading: a fully upgraded weapon goes up a tier, from Scrap to Solid, Legit, Legendary and Mythic.",
		"{Y} re-rolls the items for new ones, {X} banks one to keep it for the next shop, and {LB}{RB} open your STATS."]
	task = "Try the things on your list, then READY UP"
	keyboard = "arrows, Enter to buy, R re-rolls, X banks, Q and E switch tabs"
	goal = 0
	starts = 2060.0


func run() -> void:
	var shop := TutorialShop.new()
	game.add_child(shop)
	# (Priced as the Campaign's first shop.)
	shop.open(game.all_players, 1, game.level.segment_count(), 1)
	await game.show_card(self, false)
	await shop.all_ready
	game.next_chapter()
