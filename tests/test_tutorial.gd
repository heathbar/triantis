extends "res://tests/test_case.gd"
## The tutorial (scripts/tutorial/): played from start to end by made-up
## controllers (tutorial_player.gd), and its lane, cards, practice players,
## practice shop and line-up on their own.

const TutorialGame := preload("res://scripts/tutorial/tutorial_game.gd")
const TutorialShop := preload("res://scripts/tutorial/tutorial_shop.gd")
const LessonCard := preload("res://scripts/tutorial/lesson_card.gd")
const TutorialPlayer := preload("res://tests/tutorial_player.gd")
const BraidModifiers := preload("res://scripts/braid/braid_modifiers.gd")
const Projectile := preload("res://scripts/projectile.gd")
const FitToScreen := preload("res://scripts/ui/fit_to_screen.gd")

const TEST_PATH := "user://test_tutorial.cfg"
## The game runs this many times as fast as it's meant to (or as fast as it
## can), with the same physics steps.
const SPEED := 32
## Global.CHARACTERS indexes: long and short range.
const SNIPER := 2
const TANK := 8

## The test whose game is running (the runner frees a test only after the next
## one has begun).
static var _playing: Node

var _game: TutorialGame
var _bots: Array = []
var _real_players: Array[Dictionary] = []


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)
	for i in Global.profiles.session.size():
		Global.profiles.session[i] = {}


func _exit_tree() -> void:
	if _playing == self:
		_stop()
	release_test_profiles(TEST_PATH)


## A tutorial with a player for each of `characters` (Global.CHARACTERS
## indexes), on made-up controllers. `profiles`: a profile id each, or none.
func _start(characters: Array, profiles := []) -> void:
	_playing = self
	_real_players = Global.players
	var players: Array[Dictionary] = []
	for i in characters.size():
		players.append({"slot": i, "device": 90 + i, "character": characters[i], "skin": i,
			"name": "", "profile": profiles[i] if i < profiles.size() else "", "bot": false})
	Global.players = players
	Global.run_seed = 7
	_hurry()
	_game = (load(Global.TUTORIAL_SCENE) as PackedScene).instantiate()
	add_child(_game)
	for player in _game.all_players:
		_bots.append(TutorialPlayer.new(_game, player))


func _hurry() -> void:
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = 60 * SPEED
	Engine.max_physics_steps_per_frame = 1
	OS.low_processor_usage_mode_sleep_usec = 1  # (headless, it sleeps this long every frame)


func _stop() -> void:
	_playing = null
	for bot in _bots:
		bot.stop()
	_bots.clear()
	if is_instance_valid(_game):
		_game.free()
	get_tree().paused = false
	Global.players = _real_players
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)
	Engine.max_physics_steps_per_frame = ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame", 8)
	OS.low_processor_usage_mode_sleep_usec = ProjectSettings.get_setting(
		"application/run/low_processor_mode_sleep_usec", 6900)


## Waits for `what` to be true, `seconds` of play at most; with `playing` the
## made-up players play on meanwhile. False if it never was.
func _until(what: Callable, seconds: float, playing := true) -> bool:
	for i in int(seconds * 60.0):
		if what.call():
			return true
		if playing:
			for bot in _bots:
				bot.think()
		await get_tree().physics_frame
	return what.call()


func _card() -> LessonCard:
	for child in _game.get_children():
		if child is LessonCard and not child.is_queued_for_deletion():
			return child
	return null


func _all_freed(things: Array) -> bool:
	return things.all(func(thing: Variant) -> bool: return not is_instance_valid(thing))


## Where it's got to, for a message.
func _place() -> String:
	return "\"%s\"" % _game.lesson.title if _game.lesson else "the last card"


## Everyone's far enough along for the next lesson's card, which comes up.
func _walk_to(s: float) -> void:
	for player: Node2D in _game.all_players:
		player.global_position = _game.level.nearest_open(
			_game.level.lane_point(_game.OURS, s) + Vector2(0, 24.0 * player.player_index))


## The title screen's the scene now: checks that, and gets rid of it.
func _check_and_leave_title() -> void:
	var scene := get_tree().current_scene
	check_eq(scene.scene_file_path if scene else "", Global.TITLE_SCENE, "on the title screen")
	if scene:
		scene.free()
	Global.profiles.player_one_menus = false
	Global.profiles.menu_gate = Callable()


# --- All of it --------------------------------------------------------------------------

func test_two_players_play_it_through() -> void:
	var ids := [Global.profiles.create_local_profile("Ann"), Global.profiles.create_local_profile("Bob")]
	_start([TANK, SNIPER], ids)
	var seen := {}
	var last_card := func() -> bool:
		if _game.lesson:
			seen[_game.lesson.number] = true
		return _game.lesson == null and seen.size() == _game.lessons.size() and _card() != null
	if not await _until(last_card, 400.0):
		check(false, "stuck in %s" % _place())
		_stop()
		return
	check_eq(seen.size(), TutorialGame.LESSONS.size(), "every lesson came up")
	for l in _game.lessons:
		check(not is_instance_valid(l) or l.is_queued_for_deletion(), "a lesson that's over is gone")
	for player in _game.all_players:
		check(not player.is_dead(), "everyone's up at the end")
		check_eq(player.class_mod_picks.size(), 1, "one Class Mod each")
		check_eq(player.gun_level + player.melee_level, 1, "one Upgrade Kit each")
	for id: String in ids:
		check(not Global.challenges.earned_by(id).has("read_the_manual"), "not finished yet")
	# Off the last card, and back to the title screen.
	var home := func() -> bool: return get_tree().current_scene != null
	check(await _until(home, 20.0), "it ends")
	for id: String in ids:
		check(Global.challenges.earned_by(id).has("read_the_manual"), "Read the Manual for everyone")
		check_eq(Global.challenges.earned_by(id).size(), 1, "and no other challenge")
	_check_and_leave_title()
	_stop()


## In from the title screen's button, and out again with Leave Tutorial.
func test_from_the_title_screen_and_back() -> void:
	_playing = self
	_real_players = Global.players
	_hurry()
	Global.profiles.sign_in_guest(0, 90)
	Global.profiles.sign_in_guest(1, 91)
	Global.start_tutorial()
	var started := func() -> bool: return get_tree().current_scene != null
	check(await _until(started, 60.0, false), "it starts")
	var game := get_tree().current_scene as TutorialGame
	check(game != null, "the tutorial")
	if game:
		check_eq(game.all_players.size(), 2, "with everyone signed in")
		await _until(func() -> bool: return game.lesson != null, 5.0, false)
		check_eq(game.pause_menu._quit_action, Callable(Global, "go_to_title"), "Leave Tutorial: to the title")
		game.pause_menu._quit_action.call()
		var left := func() -> bool:
			var scene := get_tree().current_scene
			return scene != null and not scene is TutorialGame
		check(await _until(left, 60.0, false), "it's left")
	_check_and_leave_title()
	_stop()


## Skipping every lesson as soon as it's going gets to the end too.
func test_every_lesson_can_be_skipped() -> void:
	_start([TANK])
	_bots[0].shopping = [JOY_BUTTON_START, JOY_BUTTON_START]
	var skipped := {}
	var skip_on := func() -> bool:
		if _game.lesson and _game.lesson.running and _game.pause_menu.enabled:
			skipped[_game.lesson.number] = true
			_game.pause_menu.lesson_skipped.emit()
		return _game.lesson == null and skipped.size() > 0 and _card() != null
	check(await _until(skip_on, 200.0), "skipped to the end (stuck in %s)" % _place())
	# (The shop has nothing to skip in the game itself.)
	check_eq(skipped.size(), TutorialGame.LESSONS.size() - 1, "every other lesson skipped")
	_stop()


# --- The lane ----------------------------------------------------------------------------

func test_the_lane_fits_the_lessons() -> void:
	_start([TANK])
	var level: Node2D = _game.level
	check_eq(level.segment_count(), 3, "three chapters")
	var before := 0.0
	for l in _game.lessons:
		check(l.starts >= before or l.starts < 2688.0, "\"%s\" starts further along" % l.title)
		before = l.starts
		if l.barrier_at <= 0.0:
			continue
		check(l.starts < l.barrier_at - 40.0, "\"%s\" fits before its barrier" % l.title)
		var near: Vector2 = level.nearest_open(level.lane_point(_game.OURS, l.barrier_at - 48.0))
		var far: Vector2 = level.nearest_open(level.lane_point(_game.OURS, l.barrier_at + 48.0))
		check(not level.grid.connected(near, far), "\"%s\"'s barrier is right across the lane" % l.title)
		level.open_barrier(l.barrier)
		check(level.grid.connected(near, far), "\"%s\"'s barrier opens" % l.title)
	check_eq(level.turrets.filter(func(t: Node) -> bool: return t.lane == _game.OURS).size(),
		_game.all_players.size(), "a turret each")
	check(not _game.our_pads().is_empty(), "airstrike pads on our side")
	for pad: Node2D in _game.our_pads():
		check(not pad.visible, "no pad shows before the lesson on it")
	_stop()


# --- Cards -------------------------------------------------------------------------------

func test_a_card_waits_for_everyone() -> void:
	_start([TANK, SNIPER])
	check(await _until(func() -> bool: return _card() != null, 5.0, false), "the first card comes up")
	check(get_tree().paused, "the game stops for it")
	var card := _card()
	# Too soon: it's hardly been read.
	_bots[0].tap(JOY_BUTTON_A)
	await _until(func() -> bool: return card._age > card.READ_TIME, 5.0, false)
	check(card._ready_players.is_empty(), "a press as it comes up doesn't count")
	_bots[0].button(JOY_BUTTON_A, false)
	_bots[0].tap(JOY_BUTTON_A)
	await _until(func() -> bool: return card._ready_players.size() == 1, 1.0, false)
	check(card._ready_players.has(_game.all_players[0]), "player 1's ready")
	await _until(func() -> bool: return false, 2.0, false)
	check(is_instance_valid(card) and not card._closing, "it waits for player 2")
	_bots[1].tap(JOY_BUTTON_A)
	check(await _until(func() -> bool: return _card() == null, 2.0, false), "then it closes")
	check(not get_tree().paused, "and the game goes on")
	check(_game.lesson.running, "with the lesson")
	_stop()


## What to do now is written between P1's and P2's hearts, not over them, with
## four players and the most dots there are.
func test_the_task_keeps_clear_of_the_hearts() -> void:
	_start([TANK, 4, 7, 6])
	_game.process_mode = Node.PROCESS_MODE_DISABLED  # (only its HUD's needed)
	for i in 2:
		await get_tree().process_frame
	var hearts: Array[Rect2] = []
	for panel: Control in _game.hud.find_children("*", "PanelContainer", true, false):
		if panel.is_visible_in_tree():
			hearts.append(panel.get_global_rect())
	check_eq(hearts.size(), 4, "a panel each")
	for l in _game.lessons:
		_game.lesson = l
		_game.tutorial_hud.show_task(l)
		for i in 2:
			await get_tree().process_frame
		# (With some room for more points and hearts than they start with.)
		var task: Rect2 = _game.tutorial_hud._panel.get_global_rect().grow_individual(80, 0, 80, 0)
		check(not hearts.any(func(r: Rect2) -> bool: return r.intersects(task)),
			"\"%s\" is clear of them (it's %d wide)" % [l.title, task.size.x - 160.0])
		check_near(task.get_center().x, _game.get_viewport().get_visible_rect().get_center().x,
			"\"%s\" is in the middle" % l.title, 1.0)
		_game.tutorial_hud.hide_task()
	_stop()


## The cards and the practice shop aren't too tall for the screen, even with
## the most there can be on them: they'd be shrunk to fit, and their pixel
## letters blur. (Four boards are too wide for it, but so are the real shop's.)
func test_cards_and_the_shop_fit_the_screen() -> void:
	_start([4, TANK, 7, 6])  # (the Breacher's shield takes the most explaining)
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	_game.all_players[0].device = Global.KEYBOARD  # (a line more on each card)
	var room := Global.BASE_RESOLUTION.y * FitToScreen.ROOM
	for l in _game.lessons:
		var card := LessonCard.new()
		_game.add_child(card)
		card.open(l, _game.lessons.size(), _game.all_players)
		for i in 3:
			await get_tree().process_frame
		var panel := card._box.get_parent() as Control
		check(panel.get_combined_minimum_size().y <= room, "\"%s\" is %d tall, and there's %d" % [
			l.title, panel.get_combined_minimum_size().y, room])
		card.free()
	var shop := TutorialShop.new()
	_game.add_child(shop)
	shop.open(_game.all_players, 1, 3, 1)
	for i in 3:
		await get_tree().process_frame
	var all := shop._center.get_child(0) as Control
	check(all.get_combined_minimum_size().y <= room, "the shop is %d tall, and there's %d" % [
		all.get_combined_minimum_size().y, room])
	_stop()


# --- Nobody loses -------------------------------------------------------------------------

func test_whoever_is_knocked_out_gets_back_up() -> void:
	_start([TANK, SNIPER])
	for player in _game.all_players:
		player.take_hit(player.max_health)
	check(_game.all_players.all(func(p: Node) -> bool: return p.is_dead()), "everyone's down")
	var up := func() -> bool:
		return _game.all_players.all(func(p: Node) -> bool: return not p.is_dead() and p.health == p.max_health)
	check(await _until(up, _game.DOWN_TIME + 4.0), "and back up, with every heart")
	check(_game.is_wave_running(), "the game never ended")
	_stop()


## The modifiers picked for the last Campaign run aren't played here.
func test_the_campaigns_modifiers_stay_out() -> void:
	var picked := Global.campaign_modifiers
	Global.campaign_modifiers = _game_modifiers()
	_start([TANK])
	check_eq(_game.mods, [], "none of them on")
	var player: Node = _game.all_players[0]
	check_eq(int(player.attributes["lives"]), int(Global.loadout_for_character(TANK)["attributes"]["lives"]),
		"the class's own hearts")
	check_near(player.score_multiplier, 1.0, "points as they are")
	check_eq(Global.campaign_modifiers, _game_modifiers(), "still picked for the next run")
	Global.campaign_modifiers = picked
	_stop()


## Every modifier's id but Glass Heart's (it and Lionheart would even out).
func _game_modifiers() -> Array:
	return BraidModifiers.LIST.map(func(m: Dictionary) -> String: return m["id"]).filter(
		func(id: String) -> bool: return id != "glass_heart")


# --- Practice players ----------------------------------------------------------------------

func test_practice_players_are_nobodys() -> void:
	_start([TANK])
	var extra: Node2D = _game.add_extra(SNIPER, _game.level.lane_point(_game.OURS, 200.0), "Sniper")
	check(not extra.is_in_group("players") and not extra.is_in_group("all_players"),
		"not in the players' groups")
	check(not extra in _game.all_players, "nor one of ours")
	check(extra in _game.revivable_players(), "but we can revive them")
	extra.safe = false
	extra.take_hit(extra.max_health)
	check(extra.is_dead(), "down")
	_game.revive_player(extra, "P1", _game.all_players[0])
	check(not extra.is_dead(), "up")
	check(not extra.is_in_group("players"), "still not in the players' groups")
	# Their shots go when they do, so none hits anything with nobody behind it.
	var shots := []
	for shooter: Node in [extra, _game.all_players[0]]:
		var shot := Projectile.new()
		shot.shooter = shooter
		shot.position = _game.level.lane_point(_game.OURS, 300.0)  # (in the open)
		shot.speed = 0.0
		shot.lifetime = 60.0
		_game.add_child(shot)
		shots.append(shot)
	# Nor is the X on them left lying there, if they're down.
	extra.take_hit(extra.max_health)
	var marker: Node2D = extra._death_marker
	check(is_instance_valid(marker), "down again, with an X on them")
	_game.remove_extra(extra)
	check(not extra in _game.extras, "gone")
	check(await _until(_all_freed.bind([extra]), 5.0, false), "and freed")
	check(not is_instance_valid(marker), "their X with them")
	check(not is_instance_valid(shots[0]), "their shot with them")
	check(is_instance_valid(shots[1]), "but not ours")
	_stop()


## A lesson can end in the very frame the next enemy's due: none comes, as
## nobody would clear it away again.
func test_no_enemy_comes_once_the_lesson_is_over() -> void:
	_start([TANK])
	var lesson: Node = _game.lessons[1]
	_game.add_child(lesson)
	var enemies: Node = lesson.send_enemies(_game.OURS, 0.0, 640.0, 4)
	var at: Vector2 = _game.level.lane_point(_game.OURS, 320.0)
	enemies.place(at)
	check_eq(get_tree().get_nodes_in_group("enemies").size(), 1, "one's here")
	enemies._coming.append({"at": at, "left": 0.0})
	# (The game's step, which ends a lesson, comes before that of everything in it.)
	_game.ticked.connect(enemies.stop, CONNECT_ONE_SHOT)
	check(await _until(_all_freed.bind([enemies]), 0.5, false), "the lesson's over")
	check_eq(get_tree().get_nodes_in_group("enemies").size(), 0, "and nobody's left")
	_stop()


## Enemies next door get round the block between them and their target (they
## once got stuck behind it, out of everyone's reach).
func test_enemies_next_door_find_their_way() -> void:
	_start([TANK])
	await _until(func() -> bool: return _card() != null, 5.0, false)
	get_tree().paused = false  # (never mind the card)
	_walk_to(3560.0)
	var lane := _game.NEXT_DOOR
	var block := Rect2(Vector2(3748, 400), Vector2(48, 32))
	check(not _game.level.grid.is_free_at(block.get_center()), "there's a block next door")
	var neighbour: Node2D = _game.add_extra(SNIPER, _game.level.point_at(lane, 3710.0, 56.0), "")
	var enemy: Enemy = _game._add_enemy(preload("res://scenenodethings/enemy.tscn"),
		_game.level.point_at(lane, 3840.0, 56.0), 1.0, 1.35, false)
	enemy.target_picker = func(_e: Enemy) -> Node2D: return neighbour
	var there := func() -> bool:
		return enemy.global_position.distance_to(neighbour.global_position) < 24.0
	check(await _until(there, 12.0, false), "it got round (it's at %s)" % enemy.global_position)
	_stop()


## An enemy counts for everyone who hit it, not only whoever finished it.
func test_an_enemy_counts_for_everyone_who_hit_it() -> void:
	_start([TANK, SNIPER])
	var lesson: Node = _game.lessons[8]
	check_eq(lesson.title, "Fences", "the lesson on fences")
	_game.lesson = lesson
	_game.add_child(lesson)
	_game.tutorial_hud.show_task(lesson)
	lesson.running = true
	var enemies: Node = lesson.send_enemies(_game.NEXT_DOOR, 3340.0, 4000.0, 1)
	enemies.place(_game.level.point_at(_game.NEXT_DOOR, 3500.0, 100.0))
	var enemy: Enemy = enemies._enemies[0]
	enemy.take_damage(1, _game.all_players[0])
	check_eq(lesson.done(_game.all_players[0]), 0, "nothing for a hit alone")
	enemy.take_damage(enemy.health, _game.all_players[1])
	check_eq(lesson.done(_game.all_players[0]), 1, "one for whoever hit it first")
	check_eq(lesson.done(_game.all_players[1]), 1, "and one for whoever got it")
	_stop()


# --- The practice shop ---------------------------------------------------------------------

func test_the_shop_has_a_list_to_try() -> void:
	_start([TANK, SNIPER])
	get_tree().paused = true
	var shop := TutorialShop.new()
	_game.add_child(shop)
	shop.open(_game.all_players, 1, 3, 1)
	for bot in _bots:
		bot._plug_in(shop)
	var seat: Variant = shop._seats[0]
	var player: Node = seat.player
	check(player.resources >= shop.POCKET_MONEY, "everyone has something to spend")
	check_eq(shop._lists[seat].size(), shop.LIST.size(), "a list each")
	# READY UP with it all still to do: asks first.
	shop._handle(seat, "start")
	check(not seat.ready, "not ready yet")
	check_eq(seat.names[shop._ready_row(seat)].text, "SKIP THE REST?", "it asks")
	shop._handle(seat, "up")
	check_eq(seat.names[shop._ready_row(seat)].text, "READY UP", "moving off it takes that back")
	shop._process(5.0)
	check(shop._time_left >= shop.SHOP_TIME, "no hurry while everyone's trying things")
	# The list, one after the other.
	var ticked := func() -> Array:
		return shop._lists[seat].keys().filter(func(id: String) -> bool: return shop._lists[seat][id].ticked)
	seat.cursor = 0
	shop._handle(seat, "bank")
	check_eq(ticked.call(), ["bank"], "banked an item")
	shop._handle(seat, "reroll")
	check_eq(ticked.call(), ["reroll", "bank"], "re-rolled")
	shop._handle(seat, "next_tab")
	check_eq(ticked.call(), ["reroll", "bank", "stats"], "looked at the stats")
	shop._handle(seat, "prev_tab")
	seat.cursor = shop._tune_row(seat)
	shop._handle(seat, "accept")
	check_eq(ticked.call().size(), shop.LIST.size(), "bought a kit: there was enough for all of it")
	shop._handle(seat, "start")
	check(seat.ready, "ready at once with the list done")
	shop._process(5.0)
	check(shop._time_left < shop.SHOP_TIME, "someone's ready: the countdown runs")
	# Pressed twice, READY UP skips what's left.
	var other: Variant = shop._seats[1]
	var done := [false]
	shop.all_ready.connect(func() -> void: done[0] = true)
	shop._handle(other, "start")
	check(not other.ready, "player 2 is asked too")
	shop._handle(other, "start")
	check(other.ready, "and skips the rest")
	check(done[0], "on to the next chapter")
	_stop()


# --- Who plays ------------------------------------------------------------------------------

func test_everyone_signed_in_plays() -> void:
	var profiles := Global.profiles
	var real_lineup := Global.last_lineup.duplicate(true)
	Global.last_lineup.clear()
	var ann := profiles.create_local_profile("Ann")
	var bob := profiles.create_local_profile("Bob")
	for id: String in [ann, bob]:
		profiles.set_values(id, {"last_class": "tank", "last_skin": 4})
	profiles.sign_in(0, 90, ann)
	profiles.sign_in(1, 91, bob)
	profiles.sign_in_guest(2, 92)
	profiles.sign_in_guest(3, 93)
	profiles.session[3]["connected"] = false
	var players := Global.tutorial_players()
	check_eq(players.size(), 3, "everyone whose controller's plugged in")
	check_eq(players.map(func(p: Dictionary) -> int: return p["device"]), [90, 91, 92], "each on their own")
	check_eq(players[0]["character"], TANK, "as the class they last played")
	check_eq(players[0]["skin"], 4, "in the skin they last wore")
	check_eq(players[0]["name"], "Ann", "under their name")
	var characters := players.map(func(p: Dictionary) -> int: return p["character"])
	for c: int in characters:
		check_eq(characters.count(c), 1, "no two of the same class")
	# A guest's last class is only known from this session's last game.
	Global.last_lineup.assign([{"slot": 2, "profile": "", "character": SNIPER, "skin": 1, "bot": false}])
	check_eq(Global.tutorial_players()[2]["character"], SNIPER, "a guest, as in the last game")
	# Player 1 plays even with no controller plugged in (they're on the menu).
	profiles.session[0]["connected"] = false
	check_eq(Global.tutorial_players()[0]["name"], "Ann", "player 1 whatever")
	Global.last_lineup.assign(real_lineup)
