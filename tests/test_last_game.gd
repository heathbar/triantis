extends "res://tests/test_case.gd"
## The last game's end-of-run screen seen again from character select
## ({VIEW}: Global.last_run, WaveSummary.show_replay), and the high score
## screen's {B} back to the end-of-run screen (scripts/ui/wave_summary.gd,
## scripts/ui/high_score_screen.gd).

const TEST_PATH := "user://test_last_game_profiles.cfg"
const CHARACTER_SELECT_SCENE := preload("res://scenenodethings/character_select.tscn")
const WaveSummary := preload("res://scripts/ui/wave_summary.gd")
const HighScoreScreen := preload("res://scripts/ui/high_score_screen.gd")

var _saved_run := {}


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)
	for i in Global.profiles.session.size():
		Global.profiles.session[i] = {}
	_saved_run = Global.last_run
	Global.last_run = {}


func _exit_tree() -> void:
	Global.last_run = _saved_run
	if release_test_profiles(TEST_PATH):
		Global.profiles.player_one_menus = false
		Global.profiles.menu_gate = Callable()


func test_high_scores_b_goes_back_to_the_end_screen() -> void:
	var run := _run()
	var squads: Array[Dictionary] = []
	squads.assign(run["squads"])
	var summary := WaveSummary.new()
	summary.back_only = true  # a game over
	add_child(summary)
	summary.show_final("GAME OVER", Color.RED, "", 0, "Press {B} to return to character select",
		5.0, squads, run["high_scores"])
	var done := [false]
	summary.continued.connect(func() -> void: done[0] = true)
	summary._accepting = true  # (skip the wait)
	_press(0, JOY_BUTTON_B)
	var screen := _high_score_screen(self)
	check(screen != null, "B opens the high scores")
	check(not summary.visible, "in place of the end-of-run screen")
	check(_has_text(screen, "Press "), "with the run's prompt")
	check(_has_text(screen, "back"), "and {B} back")
	check_eq(summary._high_score_prompt, "Press {A} to return to character select",
		"whose {B} became {A} (B goes back there)")
	check(screen != null and screen._accepting and screen._prompt.modulate.a == 1.0,
		"taking input straight away, the prompt shown (no wait, no fade)")
	_press(0, JOY_BUTTON_B)
	check(summary.visible, "B there comes back to the end-of-run screen")
	check(not done[0], "without going on")
	check(not summary._accepting, "which waits a moment")
	await _wait(WaveSummary.REPLAY_INPUT_DELAY)
	check(summary._accepting, "then takes input again")
	_press(0, JOY_BUTTON_B)
	screen = _high_score_screen(self)
	check(screen != null, "B opens the high scores again")
	_press(0, JOY_BUTTON_A)
	check(done[0], "A there goes on")


func test_view_shows_the_last_game_on_character_select() -> void:
	var profiles := Global.profiles
	profiles.sign_in(0, 0, profiles.create_local_profile("Sam"))
	await get_tree().process_frame  # (the earlier tests' nodes go)
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	check(not select.hint_label.text.contains("View.svg"), "the first game: no {VIEW} in the hint")
	_press(0, JOY_BUTTON_BACK)
	check(select.last_game_screen == null, "and View does nothing")
	select.free()

	Global.last_run = _run()
	select = CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	check(select.hint_label.text.contains("View.svg"), "after a game, {VIEW} is in the hint")
	select.slots[0]["ready"] = true
	_press(0, JOY_BUTTON_BACK)
	var screen: CanvasLayer = select.last_game_screen
	check(screen != null, "View opens the last game's end-of-run screen")
	if screen == null:
		select.free()
		return
	check(_has_text(screen, "GAME OVER"), "the run's title")
	check(_has_text(screen, "350"), "its final score, counted already (300 + 10 x 5)")
	check(_has_text(screen, "high scores"), "{A} high scores")
	await _wait(WaveSummary.REPLAY_INPUT_DELAY)
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(screen._page, 1, "RB flips to the STATS page")
	_press(0, JOY_BUTTON_A)
	var high_scores := _high_score_screen(select)
	check(high_scores != null, "A opens its high scores")
	if high_scores != null:
		check(not _has_text(high_scores, "Press "), "with no going on from them")
		_press(0, JOY_BUTTON_A)
		check(not high_scores.is_queued_for_deletion(), "A does nothing there")
		_press(0, JOY_BUTTON_B)
		check(screen.visible, "B comes back to the end-of-run screen")
		check_eq(screen._page, 1, "on the page it was on")
	await _wait(WaveSummary.REPLAY_INPUT_DELAY)
	_press(0, JOY_BUTTON_B)
	check(select.last_game_screen == null, "B closes it")
	check(select.slots[0]["ready"], "and stops there (not un-readying player 1)")
	_press(0, JOY_BUTTON_BACK)
	check(select.last_game_screen != null, "View opens it again")
	await _wait(WaveSummary.REPLAY_INPUT_DELAY)
	_press(0, JOY_BUTTON_BACK)
	check(select.last_game_screen == null, "and View closes it too")
	check(select.slots[0]["ready"], "still ready")
	select.free()
	# Finish loading the game scene it started in the background, so quitting
	# mid-load doesn't spill errors.
	ResourceLoader.load_threaded_get(Global.game_scene())


func test_long_hint_shrinks_to_fit() -> void:
	await get_tree().process_frame
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	select._set_hint("Press {A} to join     {B} back (player 1)     {VIEW} last game")
	check_eq(select.hint_label.get_theme_font_size("normal_font_size"), select.HINT_FONT_SIZE,
		"a short hint keeps its size")
	# A Squads Campaign lobby's longest hint, with {VIEW}.
	select._set_hint("Campaign mode     {LB}{RB} class     {LT}{RT} skin     {Y} profile / sign out"
		+ "     {A} confirm     {B} back (player 1)     {X} change squad     {VIEW} last game")
	check(select.hint_label.get_theme_font_size("normal_font_size") < select.HINT_FONT_SIZE,
		"the longest one shrinks")
	check(select.hint_label.get_content_width() <= select.HINT_MAX_WIDTH, "to fit")
	select.free()
	ResourceLoader.load_threaded_get(Global.game_scene())


func test_replay_without_high_scores_only_goes_back() -> void:
	var summary := WaveSummary.new()
	add_child(summary)
	var run := _run(false)
	run["squads"].append({"squad": 1, "name": "Bravo", "color": Color.BLUE, "results": {}})
	summary.show_replay(run)
	check(not _has_text(summary, "high scores"), "no high scores to offer")
	check(_has_text(summary, "back"), "just {B} back")
	summary._show_page(3)
	check(_has_text(summary, "No results came from Bravo"), "a squad whose results never came says so")
	await _wait(WaveSummary.REPLAY_INPUT_DELAY)
	_press(0, JOY_BUTTON_A)
	check(not summary.is_queued_for_deletion(), "A does nothing")
	check(_high_score_screen(self) == null, "no high score screen")
	summary.free()


func test_late_results_reach_the_saved_run() -> void:
	var pages := [
		{"squad": 0, "name": "Alpha", "color": Color.RED, "results": {"players": []}},
		{"squad": 1, "name": "Bravo", "color": Color.BLUE, "results": {}},
	]
	var late := {"players": [{"label": "Kit", "slot": 0}], "stats": [], "damage": []}
	check_eq(WaveSummary.add_results_to(pages, 1, late), 1, "Bravo's page")
	check_eq(pages[1]["results"], late, "gets its results")
	check_eq(WaveSummary.add_results_to(pages, 1, late), -1, "only once")
	check_eq(WaveSummary.add_results_to(pages, 3, late), -1, "a squad with no page: nothing")
	var team := [{"squad": 0, "squads": [0, 2], "have": [0], "name": "Alpha", "color": Color.RED,
		"results": {"players": [{"label": "A", "slot": 0}]}}]
	check_eq(WaveSummary.add_results_to(team, 2, late), 0, "a game sharing the squad's lane")
	check_eq(team[0]["results"]["players"].size(), 2, "merged in")
	check_eq(team[0]["results"]["players"][1]["slot"], 2 * Global.MAX_PLAYERS, "its slots moved up")


## Global.last_run for a one-player game over (with a high score table
## unless `high_scores` is false).
func _run(high_scores := true) -> Dictionary:
	var results := {"players": [{"label": "Sam", "slot": 0, "color": Color.RED, "kills": 12,
		"deaths": 1, "resources": 10, "points_before": 300}], "stats": [], "damage": []}
	var run := {"title": "GAME OVER", "title_color": Color.RED, "subtitle": "Wave 3",
		"bonus": 0, "points_per_resource": 5.0,
		"squads": [{"squad": -1, "name": "", "color": Color.WHITE, "results": results}],
		"high_scores": {}}
	if high_scores:
		run["high_scores"] = {"subtitle": "Arena: Standard", "new_ids": ["a"], "table": [
			{"id": "a", "name": "Sam", "points": 350, "class": "soldier", "skin": 0,
				"color": Color.RED}]}
	return run


func _high_score_screen(parent: Node) -> CanvasLayer:
	for child in parent.get_children():
		if child.get_script() == HighScoreScreen and not child.is_queued_for_deletion():
			return child
	return null


## Whether any Label or RichTextLabel under `node` has `text` in it.
func _has_text(node: Node, text: String) -> bool:
	if (node is Label or node is RichTextLabel) and node.text.contains(text):
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds + 0.1).timeout


func _press(device: int, button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event)
