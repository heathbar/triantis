extends "res://tests/test_case.gd"
## Challenges (scripts/challenges/): the list, what each profile keeps, guests
## keeping nothing, counters, Full Roster, HitContext nesting and the
## tracker's one-shot / one-swing / chain counting. Each test works on its own
## profiles file and puts the real one back afterwards.

const ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
const ChallengeService := preload("res://scripts/challenges/challenge_service.gd")
const HitContextScript := preload("res://scripts/challenges/hit_context.gd")
const WaveSummary := preload("res://scripts/ui/wave_summary.gd")
const TEST_PATH := "user://test_challenges.cfg"
const PLAYER_SCENE := "res://scenenodethings/player.tscn"
const RUNNER_SCENE := "res://scenenodethings/enemies/runner.tscn"
const BOMBER_SCENE := "res://scenenodethings/enemies/bomber.tscn"


## Stands in for a game: the tracker only needs its players and whether the
## run counts.
class FakeGame extends Node2D:
	var all_players: Array = []
	func _records_high_scores() -> bool:
		return true


## Stands in for a projectile (HitContext's `by` for a shot).
class FakeShot extends RefCounted:
	var from_equipment := false
	var trigger_pull := -1
	var bounces := 0
	var source_kind := ""


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)
	Global.challenges.reset_session()
	HitContextScript.clear()


func _exit_tree() -> void:
	release_test_profiles(TEST_PATH)
	Global.challenges.reset_session()
	HitContextScript.clear()


func test_list_ids_are_unique_and_complete() -> void:
	var seen := {}
	for entry: Dictionary in ChallengeList.all():
		var id: String = entry["id"]
		check(not seen.has(id), "challenge id %s used once" % id)
		seen[id] = true
		check(entry["section"] in ChallengeList.SECTIONS, "%s has a known section" % id)
		check(str(entry.get("name", "")) != "" and str(entry.get("text", "")) != "", "%s has a name and text" % id)
	for class_id: String in ChallengeList.DIPLOMA_CLASSES:
		check(seen.has(ChallengeList.diploma_id(class_id)), "a diploma for %s" % class_id)
		check(ChallengeService.class_color(class_id) != Color.WHITE, "%s is a real class" % class_id)
	for id in ["shish_kebab", "lawnmower", "band_aid_budget", "zoomies", "wet_tissue",
			"spare_tire", "read_the_manual", "full_roster"]:
		check(seen.has(id), "%s is on the list" % id)


func test_profiles_keep_what_they_earn() -> void:
	var service := Global.challenges
	var id := Global.profiles.create_local_profile("Sam")
	var sam := {"profile": id, "key": "guest:0", "name": "Sam", "color": Color.RED}
	check(service.unlock(sam, "shish_kebab"), "Sam earns Shish Kebab")
	check(not service.unlock(sam, "shish_kebab"), "only once")
	check(not service.unlock(sam, "no_such_thing"), "unknown ids earn nothing")
	service.reset_session()
	Global.profiles.load_profiles()
	check(service.has_earned(sam, "shish_kebab"), "still earned after reloading the file")
	check(service.earned_by(id).has("shish_kebab"), "kept in the profile")
	var guest := {"profile": "", "key": "guest:0", "name": "Sam", "color": Color.RED}
	check(not service.has_earned(guest, "shish_kebab"), "a guest in the same seat doesn't have it")


func test_guests_keep_nothing() -> void:
	var service := Global.challenges
	var guest := {"profile": "", "key": "guest:1", "name": "P2", "color": Color.BLUE}
	check(service.unlock(guest, "lawnmower"), "a guest still earns (and sees the popup)")
	check(not service.unlock(guest, "lawnmower"), "once a session")
	check(not service.has_earned({"profile": "", "key": "guest:2"}, "lawnmower"), "per seat")
	service.reset_session()
	check(not service.has_earned(guest, "lawnmower"), "gone with the session")


func test_counters_save_and_earn_at_their_goal() -> void:
	var service := Global.challenges
	var id := Global.profiles.create_local_profile("Medic Max")
	var max_who := {"profile": id, "key": "guest:0", "name": "Max", "color": Color.GREEN}
	var goal := int(ChallengeList.find("band_aid_budget")["goal"])
	service.add_progress(max_who, "band_aid_budget", goal - 3)
	check_eq(service.progress(max_who, "band_aid_budget"), goal - 3, "counts up")
	service.flush()
	service.reset_session()
	check_eq(service.profile_progress(id, "band_aid_budget"), goal - 3, "flush saved the counter")
	check(not service.has_earned(max_who, "band_aid_budget"), "not earned yet")
	service.add_progress(max_who, "band_aid_budget", 10)
	check(service.has_earned(max_who, "band_aid_budget"), "earned at the goal")
	check_eq(service.progress(max_who, "band_aid_budget"), goal, "capped at the goal")


func test_popup_is_one_short_line() -> void:
	var toast: CanvasLayer = Global.challenges.toast
	var entry := ChallengeList.find("untouchable")
	while toast.is_busy():
		await get_tree().process_frame  # (the earlier tests' popups)
	toast.show_challenge("Sam", Color.RED, entry)
	var texts := _texts(toast)
	check_eq(" ".join(texts), "Sam earned Untouchable", "who and what, not what it was for")
	check(toast._panel.get_combined_minimum_size().y < 100.0, "one line tall")
	check(toast.RISE_TIME + toast.SHOW_TIME + toast.FADE_TIME < 2.5, "gone in a couple of seconds")


## The CHALLENGES tab of the summary before the shop: what each player earned
## since the last one, in full.
func test_summary_lists_what_each_player_earned() -> void:
	var setup := _game(["soldier", "tank"])
	var players: Array = setup[0].all_players
	var tracker: ChallengeTracker = setup[1]
	tracker.award(players[0], "shish_kebab")
	tracker.award(players[1], "zoomies")
	tracker.award(players[1], "regicide")
	tracker.award(players[1], "regicide")  # (already earned)
	var earned := tracker.take_earned()
	var ids := func(player: Node) -> Array: return earned[player].map(func(e: Dictionary) -> String: return e["id"])
	check_eq(ids.call(players[0]), ["shish_kebab"], "the first player's")
	check_eq(ids.call(players[1]), ["zoomies", "regicide"], "the second player's, in order, once each")
	check(tracker.take_earned().is_empty(), "only once: the next summary starts afresh")

	var rows: Array[Dictionary] = []
	for player: Node in players:
		rows.append({"player": player, "kills": 1, "points": 2, "resources": 3, "health": 4})
	var summary := WaveSummary.new()
	summary.earned = earned
	add_child(summary)
	summary.show_summary("CHECKPOINT 1 / 3", Color.GREEN, "", rows, 0, "Press {B}")
	var pages: Array = summary._summary_pages
	check(_texts(summary._tabs[1]) == PackedStringArray(["CHALLENGES (3)"]), "the tab says how many")
	var texts := _texts(pages[1])
	for id in ["shish_kebab", "zoomies", "regicide"]:
		check(ChallengeList.find(id)["name"] in texts, "%s is listed" % id)
		check(ChallengeList.find(id)["text"] in texts, "%s: with what it was for" % id)
	check("sign in with a profile" in ", ".join(texts), "guests are told how to keep them")
	check_eq(pages.map(func(p: Control) -> float: return p.modulate.a), [1.0, 0.0], "the summary is first")
	summary._can_flip = true  # (skip the wait)
	for want: Array in [[0.0, 1.0], [1.0, 0.0]]:
		var press := InputEventJoypadButton.new()
		press.device = 3
		press.button_index = JOY_BUTTON_RIGHT_SHOULDER
		press.pressed = true
		summary._input(press)
		check_eq(pages.map(func(p: Control) -> float: return p.modulate.a), want, "RB flips between the tabs")
		press = press.duplicate()
		press.pressed = false
		summary._input(press)
	summary.free()

	# As much as anyone could earn still fits on the screen.
	summary = WaveSummary.new()
	for player: Node in players:
		summary.earned[player] = ChallengeList.all()
	add_child(summary)
	summary.show_summary("CHECKPOINT 1 / 3", Color.GREEN, "Chapter 1 crossed", rows, 0, "Press {B}")
	var box: Vector2 = summary.get_child(1).get_child(0).get_combined_minimum_size()
	check(box.x <= 2880.0 and box.y <= Global.BASE_RESOLUTION.y, "every challenge at once fits: %s" % box)
	summary.free()


## The end-of-run screen's CHALLENGES tab: the whole run's, the latest first,
## for every squad, and again from character select.
func test_final_screen_lists_the_whole_runs_challenges() -> void:
	var setup := _game(["soldier", "tank"])
	var players: Array = setup[0].all_players
	var tracker: ChallengeTracker = setup[1]
	tracker.award(players[0], "shish_kebab")
	tracker.take_earned()  # (a summary between rounds showed that one)
	tracker.award(players[0], "zoomies")
	var ids := func(player: Node) -> Array:
		return tracker.earned_this_run(player).map(func(e: Dictionary) -> String: return e["id"])
	check_eq(ids.call(players[0]), ["shish_kebab", "zoomies"], "the summaries don't use them up")
	check_eq(ids.call(players[1]), [], "none for the other player")

	var entries := tracker.earned_this_run(players[0])
	entries.reverse()
	var results := {"players": [], "stats": [], "damage": [], "challenges": [
		WaveSummary.challenge_row(players[0], entries), WaveSummary.challenge_row(players[1], [])]}
	check_eq(bytes_to_var(var_to_bytes(results)), results, "plain data, so it can be sent")
	var squads: Array[Dictionary] = [
		{"squad": 0, "name": "Alpha", "color": Color.RED, "results": results},
		{"squad": 1, "name": "Bravo", "color": Color.BLUE, "results": {"players": [], "stats": []}},
		{"squad": 2, "name": "Cat", "color": Color.GREEN, "results": {}}]
	var summary := WaveSummary.new()
	add_child(summary)
	summary.show_final("GAME OVER", Color.RED, "", 0, "Press {B}", 5.0, squads)
	check_eq(summary._pages[3], [0, WaveSummary.Page.CHALLENGES], "our squad's fourth tab")
	summary._show_page(3)
	var texts := _texts(summary._table_holder)
	for id in ["shish_kebab", "zoomies"]:
		check(ChallengeList.find(id)["name"] in texts, "%s is listed" % id)
		check(ChallengeList.find(id)["text"] in texts, "%s: with what it was for" % id)
	check(texts.find(ChallengeList.find("zoomies")["name"]) < texts.find(ChallengeList.find("shish_kebab")["name"]),
		"the latest first")
	check("None" in texts, "the player without any")
	check("sign in with a profile" in ", ".join(texts), "our guests are told how to keep them")
	summary._show_page(7)
	check("No challenges from this game" in _texts(summary._table_holder), "a squad on an older build")
	summary.add_results(2, {"players": [], "stats": [], "damage": [],
		"challenges": [WaveSummary.challenge_row(players[1], [])]})
	summary._show_page(11)
	check("No challenges earned this run" in _texts(summary._table_holder), "a squad without any")
	summary.free()

	# A Campaign squad of several games: its games' lists together, each player
	# on a line.
	var merged := {}
	for squad in 4:
		merged = WaveSummary.merge_results(merged, results, squad)
	check_eq(merged["challenges"].size(), 8, "every game's players")
	summary = WaveSummary.new()
	add_child(summary)
	summary.show_final("GAME OVER", Color.RED, "", 0, "Press {B}", 5.0,
		[{"squad": 0, "squads": [0, 1, 2, 3], "name": "Alpha", "color": Color.RED, "results": merged}] as Array[Dictionary])
	summary._show_page(3)
	texts = _texts(summary._table_holder)
	check("%s, %s" % [ChallengeList.find("zoomies")["name"], ChallengeList.find("shish_kebab")["name"]] in texts,
		"names only, on one line")
	summary.free()


## Every Label's text under `node`, top to bottom (those showing).
func _texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		if label.visible and label.text != "":
			out.append(label.text)
	return out


func test_every_diploma_earns_full_roster() -> void:
	var service := Global.challenges
	var id := Global.profiles.create_local_profile("Ace")
	var ace := {"profile": id, "key": "guest:0", "name": "Ace", "color": Color.WHITE}
	var classes := ChallengeList.DIPLOMA_CLASSES
	for i in classes.size() - 1:
		service.unlock(ace, ChallengeList.diploma_id(classes[i]))
	check(not service.has_earned(ace, "full_roster"), "not with one diploma missing")
	service.unlock(ace, ChallengeList.diploma_id(classes[-1]))
	check(service.has_earned(ace, "full_roster"), "the last diploma earns Full Roster")


func test_hit_context_nests_and_chains_share_a_root() -> void:
	check_eq(HitContextScript.kind(), &"", "nothing dealt")
	var shot := FakeShot.new()
	var first := RefCounted.new()
	var second := RefCounted.new()
	HitContextScript.push(&"shot", shot)
	check_eq(HitContextScript.kind(), &"shot", "a shot")
	HitContextScript.push(&"blast", first)
	check_eq(HitContextScript.root_id(), first.get_instance_id(), "the first blast is its own root")
	HitContextScript.push(&"blast", second)
	check_eq(HitContextScript.root_id(), first.get_instance_id(), "a chained blast keeps the first's root")
	check(HitContextScript.by() == second, "by is the innermost dealer")
	HitContextScript.pop()
	HitContextScript.pop()
	check(HitContextScript.by() == shot, "back to the shot")
	HitContextScript.pop()
	check_eq(HitContextScript.kind(), &"", "all done")


func test_one_shot_and_one_swing_kills() -> void:
	var setup := _game(["soldier"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var player: Node = game.all_players[0]
	var who := ChallengeService.who_for_player(player)
	# Four kills by one trigger pull (separate pellets count together).
	for i in 4:
		var pellet := FakeShot.new()
		pellet.trigger_pull = 7
		_kill(tracker, player, &"shot", pellet, _enemy(game, RUNNER_SCENE))
		if i == 2:
			check(not Global.challenges.has_earned(who, "shish_kebab"), "not at three")
	check(Global.challenges.has_earned(who, "shish_kebab"), "four with one shot")
	# Four kills by four different swings don't count; one swing does.
	for i in 4:
		_kill(tracker, player, &"swing", Node.new(), _enemy(game, RUNNER_SCENE), true)
	check(not Global.challenges.has_earned(who, "lawnmower"), "separate swings don't count")
	var swing := Node.new()
	for i in 4:
		_kill(tracker, player, &"swing", swing, _enemy(game, RUNNER_SCENE), true)
	check(Global.challenges.has_earned(who, "lawnmower"), "four with one swing")
	swing.free()
	await _clear(game)


func test_shop_spending_kills_and_knockback() -> void:
	var setup := _game(["soldier"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var player: Node = game.all_players[0]
	var who := ChallengeService.who_for_player(player)
	player.resources = 5000
	player.spend_resources(900)
	check_eq(Global.challenges.progress(who, "brand_loyalty"), 900, "shop spending counts up")
	check(not Global.challenges.has_earned(who, "retail_therapy"), "not at 900")
	player.spend_resources(300)
	check(Global.challenges.has_earned(who, "retail_therapy"), "1,000 in one shop visit")
	player.spend_resources(1000, false)
	check_eq(Global.challenges.progress(who, "brand_loyalty"), 1200, "cashing in at the end isn't shopping")
	tracker.round_started(false)
	check_eq(int(tracker._st[player]["shop_spent"]), 0, "a new round starts a new shop visit")
	player.resources = 1
	player.spend_resources(50)
	check_eq(Global.challenges.progress(who, "brand_loyalty"), 1201, "only what was actually paid")
	for i in 7:
		player.record_kill(1)
	tracker._check_lasting()
	tracker._check_lasting()
	check_eq(Global.challenges.progress(who, "pest_control"), 7, "kills counted once each")
	player.set_attribute("knockback", 100)
	tracker._check_lasting()
	check(Global.challenges.has_earned(who, "repulsive"), "+100 knockback")
	await _clear(game)


func test_minigun_air_mail_and_tide() -> void:
	var setup := _game(["gunner"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var player: Node = game.all_players[0]
	var who := ChallengeService.who_for_player(player)
	player.equip_gun("scrap_minigun")
	# 59 frames of shots, then a gap: no; then 60 in a row: yes.
	for i in 59:
		_fire(tracker, player)
	tracker._clock += 0.5
	_fire(tracker, player)
	check(not Global.challenges.has_earned(who, "bullet_hose"), "59 in a second isn't enough")
	for i in 60:
		_fire(tracker, player)
	check(Global.challenges.has_earned(who, "bullet_hose"), "60 in a second")
	tracker.airstrike_called(player, Rect2(100, 0, 240, 300))
	tracker.remote_kill(player, Vector2(500, 50))
	check(not Global.challenges.has_earned(who, "air_mail"), "a kill outside the strike")
	tracker._clock += 1.5
	tracker.remote_kill(player, Vector2(200, 50))
	check(Global.challenges.has_earned(who, "air_mail"), "a kill inside it")
	tracker.tide_down(player)
	check(Global.challenges.has_earned(who, "left_behind"), "the tide")
	await _clear(game)


func test_flashover_counts_a_vents_catch() -> void:
	var setup := _game(["tank", "soldier"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var tank: Node = game.all_players[0]
	var soldier: Node = game.all_players[1]
	var who := ChallengeService.who_for_player(tank)
	var caught: Array[Node] = []
	for i in 9:
		caught.append(_enemy(game, RUNNER_SCENE))
	var stranger := _enemy(game, RUNNER_SCENE)
	tracker.vented(tank, caught)
	for i in 6:
		_kill(tracker, tank, &"", null, caught[i])
	_kill(tracker, tank, &"swing", RefCounted.new(), stranger, true)
	_kill(tracker, soldier, &"shot", FakeShot.new(), caught[6])
	_kill(tracker, tank, &"", null, caught[0])  # (counted once)
	check(not Global.challenges.has_earned(who, "flashover"),
		"6 of the catch, one it didn't catch, one a team-mate killed: not yet")
	tracker._clock += 2.0
	_kill(tracker, tank, &"swing", RefCounted.new(), caught[7], true)
	check(not Global.challenges.has_earned(who, "flashover"), "7")
	_kill(tracker, tank, &"", null, caught[8])
	check(Global.challenges.has_earned(who, "flashover"), "8 of one vent's catch within 4 s")
	await _clear(game)


func test_flashover_needs_the_kills_in_time() -> void:
	var setup := _game(["tank"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var tank: Node = game.all_players[0]
	var caught: Array[Node] = []
	for i in 8:
		caught.append(_enemy(game, RUNNER_SCENE))
	tracker.vented(tank, caught)
	for i in 7:
		_kill(tracker, tank, &"", null, caught[i])
	tracker._clock += ChallengeTracker.FLASHOVER_WINDOW + 0.1
	_kill(tracker, tank, &"", null, caught[7])
	check(not Global.challenges.has_earned(ChallengeService.who_for_player(tank), "flashover"),
		"the 8th came too late")
	await _clear(game)


func _fire(tracker: Node, player: Node) -> void:
	tracker._clock += 1.0 / 60.0
	player.trigger_pulls += 1
	var shot: Node = load("res://scripts/projectile.gd").new()
	shot.trigger_pull = player.trigger_pulls
	player.shot_fired.emit(shot)
	shot.free()


func test_bomber_chain_and_bots_earn_nothing() -> void:
	var setup := _game(["soldier", "soldier"])
	var game: FakeGame = setup[0]
	var tracker: ChallengeTracker = setup[1]
	var player: Node = game.all_players[0]
	var bot_player: Node = game.all_players[1]
	bot_player.bot = Node.new()
	var who := ChallengeService.who_for_player(player)
	var root := RefCounted.new()
	HitContextScript.push(&"shot", FakeShot.new())
	HitContextScript.push(&"blast", root)
	for i in 3:
		var link := RefCounted.new()
		HitContextScript.push(&"blast", link)
		tracker.enemy_killed(player, _enemy(game, BOMBER_SCENE))
		HitContextScript.pop()
	HitContextScript.clear()
	check(Global.challenges.has_earned(who, "chain_reaction"), "three bombers set off by one blast")
	tracker.award(bot_player, "lawnmower")
	check(not Global.challenges.has_earned(ChallengeService.who_for_player(bot_player), "lawnmower"),
		"bots never earn")
	bot_player.bot.free()
	bot_player.bot = null
	await _clear(game)


func test_challenges_page_lists_everything() -> void:
	var profiles := Global.profiles
	for i in profiles.session.size():
		profiles.session[i] = {}
	var id := profiles.create_local_profile("Pat")
	profiles.sign_in(0, 0, id)
	profiles.sign_in_guest(1, 1, "Kim")
	var pat := Global.challenges.who_for_slot(0)
	Global.challenges.unlock(pat, "shish_kebab")
	Global.challenges.add_progress(pat, "band_aid_budget", 10)
	var page: Control = load("res://scripts/ui/challenges_menu.gd").new()
	var closed := [false]
	page.closed.connect(func() -> void: closed[0] = true)
	add_child(page)
	await get_tree().process_frame
	var sections := 0
	var entries := 0
	for line: Dictionary in page._lines:
		if line.has("section"):
			sections += 1
		else:
			entries += 1
	check_eq(entries, ChallengeList.all().size(), "every challenge listed")
	check_eq(sections, ChallengeList.SECTIONS.size(), "each section headed once")
	check(page._sub.text.begins_with("1 of "), "Pat has one: %s" % page._sub.text)
	page._scroll(1000)
	check_eq(page._first, page._lines.size() - page.MAX_ROWS, "scrolls to the end")
	page._switch(1)
	check(page._sub.text.begins_with("0 of "), "Kim's page: %s" % page._sub.text)
	page._press("back")
	check(closed[0], "back closes the page")
	page.queue_free()  # (the title screen frees it once it's panned away)
	await get_tree().process_frame


## A fake game with players of `classes` and a tracker watching them.
func _game(classes: Array) -> Array:
	var game := FakeGame.new()
	add_child(game)
	for i in classes.size():
		var player: Node = load(PLAYER_SCENE).instantiate()
		player.player_index = i
		player.class_id = classes[i]
		player.position = Vector2(-200 - 20 * i, 0)
		game.add_child(player)
		game.all_players.append(player)
	var tracker := ChallengeTracker.new()
	game.add_child(tracker)
	tracker.setup(game)
	return [game, tracker]


func _enemy(game: Node, scene: String) -> Node:
	var enemy: Node = load(scene).instantiate()
	enemy.position = Vector2(200, 0)
	game.add_child(enemy)
	return enemy


## Tells the tracker `player` killed `enemy` with a hit of `kind` by `dealer`.
func _kill(tracker: Node, player: Node, kind: StringName, dealer: Object, enemy: Node,
		melee := false) -> void:
	var outer: Node = Enemy.melee_striker
	if melee:
		Enemy.melee_striker = player
	HitContextScript.push(kind, dealer)
	tracker.enemy_killed(player, enemy)
	HitContextScript.pop()
	Enemy.melee_striker = outer


func _clear(game: Node) -> void:
	await get_tree().process_frame
	game.free()
