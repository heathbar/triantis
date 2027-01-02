extends "res://tests/kit_case.gd"

const ModShot := preload("res://game/class_mods/mod_shot.gd")

func test_every_class_has_three() -> void:
	for class_id: String in ChallengeList.DIPLOMA_CLASSES:
		var kits := Kits.of_class(class_id)
		check_eq(kits.size(), 3, "%s: three kits" % class_id)
		check(ChallengeList.find(kits[0]["challenge"]).get("class") == class_id,
			"%s: the first has a challenge" % class_id)
		check(CharacterClasses.raised_caps(class_id).size() == 1, "%s: one stat goes higher" % class_id)
		for kit: Dictionary in kits:
			var id: String = kit["id"]
			if kit.has("gun"):
				check(not Guns.find(kit["gun"]).is_empty(), "%s: a real gun" % id)
			if kit.has("melee"):
				check(not Melee.find(kit["melee"]).is_empty(), "%s: a real melee weapon" % id)
			if kit.has("equipment"):
				check(not Equipment.find(kit["equipment"]).is_empty(), "%s: real equipment" % id)
			for item: String in kit.get("tuning", {}):
				check(not Equipment.find(item).is_empty(), "%s: changes real equipment" % id)
			for branch: String in kit.get("mods", {}):
				var tree: Dictionary = ClassMod.TREES[class_id]
				check((tree["gun"] + tree["melee"]).any(func(b: Dictionary) -> bool: return b["id"] == branch),
					"%s: %s is one of its Class Mods" % [id, branch])


func test_a_kit_changes_the_loadout() -> void:
	var sniper := Global.character_of_class("sniper")
	check_eq(Global.loadout_for_character(sniper)["gun"], "scrap_sniper_rifle", "standard: the Sniper Rifle")
	var kit := Global.loadout_for_character(sniper, "marksman")
	check_eq(kit["gun"], "scrap_marksman_rifle", "Marksman's own rifle")
	check_eq(kit["melee"], "scrap_knife", "and nothing else")
	check_eq(kit["equipment"], "drone", "changes")


func test_kit_equipment_is_only_in_its_own_shop() -> void:
	var setup := _game(["engineer", "engineer"], ["two_for_one", ""])
	var players: Array = setup[0].all_players
	var item := Equipment.find("mini_turret")
	check(Equipment.available_to(item, players[0]), "the kit's player can buy it back")
	check(not Equipment.available_to(item, players[1]), "nobody else is offered it")
	await _clear(setup[0])


func test_fireball_grows_with_ranged_damage() -> void:
	var setup := _game(["mage"], ["fireball"])
	var player: Node = setup[0].all_players[0]
	setup[0].class_mod_fx.watch(player)
	for want: Array in [[0, 28.0, 18], [50, 39.6, 36], [100, 56.0, 72]]:
		player.set_attribute("ranged_damage", want[0])
		var shot := ModShot.new()
		shot.damage = player.damage
		setup[0].class_mod_fx.prepare_shot(shot, player)
		check_near(shot.pop_radius(), want[1], "blast size at %d Ranged Dmg" % want[0], 0.1)
		check_eq(shot.pop_damage(), want[2], "blast damage at %d" % want[0])
		shot.free()
	player.equip_gun("scrap_arcane_staff")
	var orb := ModShot.new()
	setup[0].class_mod_fx.prepare_shot(orb, player)
	check_near(orb.pop_radius(), 20.0, "the standard staff's pop doesn't grow")
	orb.free()
	await _clear(setup[0])


func test_class_mods_change_only_with_the_kits_item() -> void:
	var setup := _game(["engineer"], ["two_for_one"])
	var player: Node = setup[0].all_players[0]
	player.class_mod_picks = {"overclock": 1}
	check_near(ClassMod.mechanics(player)["overclock"]["per_swing"], 0.25, "a quarter second a swing")
	player.equipment_id = "turret"
	check_near(ClassMod.mechanics(player)["overclock"]["per_swing"], 0.5, "back to half with a full Turret")
	await _clear(setup[0])


func test_a_diploma_from_before_kits_counts() -> void:
	var sam := Global.profiles.create_local_profile("Sam")
	Global.profiles.set_value(sam, "challenges", {"diploma_mage": 1})
	var who := {"profile": sam, "key": ""}
	check_eq(Global.unlocks.owned(who), {"mage": ["cap", "kit1"]}, "the first two steps")
	Global.profiles.set_value(sam, "challenges", {"diploma_mage": 1, "diploma_tank": 2})
	check(not Global.unlocks.has(who, "tank", "kit1"), "but only once: later ones don't")


func test_guests_keep_theirs_for_the_session() -> void:
	var guest := {"profile": "", "key": "guest:2", "name": "Kit", "color": Color.WHITE}
	check(Global.unlocks.grant(guest, "tank", "cap"), "new")
	check(not Global.unlocks.grant(guest, "tank", "cap"), "only once")
	check(Global.unlocks.has(guest, "tank", "cap"), "kept")
	Global.unlocks.reset_session()
	check(not Global.unlocks.has(guest, "tank", "cap"), "until the session's over")


func test_unlocks_add_up() -> void:
	var shared := {"mage": ["cap"]}
	Unlocks.merge(shared, {"mage": ["cap", "kit1", "kit2"], "tank": ["cap"]})
	check_eq(Unlocks.sanitized(shared), {"mage": ["cap", "kit1", "kit2"], "tank": ["cap"]}, "the most of everyone's")
	check_eq(Unlocks.playable_kits("mage", shared), ["", "fireball", "round_trip"] as Array[String],
		"standard and the kits they've unlocked")
	check_eq(Unlocks.playable_kits("tank", shared), [""] as Array[String], "a cap is no kit")
	check_eq(Unlocks.sanitized({"mage": "nonsense", "nobody": ["cap"], "tank": ["cap", "gold"]}),
		{"tank": ["cap"]}, "junk from the network is dropped")
	check_eq(Unlocks.sanitized(7), {}, "whatever it is")


func test_squads_share_raised_caps() -> void:
	var was_mode: int = Squads.mode
	var was_roster: Dictionary = Squads.roster
	Squads.mode = Squads.Mode.HOST
	Squads.roster = {1: Squads._entry(0, "Host"), 5: Squads._entry(1, "Guest")}
	Squads.roster[5]["unlocks"] = {"duelist": ["cap"]}
	check_eq(Squads.shared_unlocks(), {"duelist": ["cap"]}, "one player's are everyone's")
	Squads.mode = was_mode
	Squads.roster = was_roster


func test_the_lighthouse_raises_the_cap_at_once() -> void:
	var setup := _game(["soldier"])
	var player: Node = setup[0].all_players[0]
	player.set_attribute("fire_rate", 200)
	check_eq(player.get_attribute("fire_rate"), 100, "100 before")
	_beat(setup[1], "mole")
	check(not _has(player, "cap"), "not for the Mole")
	_beat(setup[1], "lighthouse")
	check(_has(player, "cap"), "unlocked")
	player.set_attribute("fire_rate", 200)
	check_eq(player.get_attribute("fire_rate"), 105, "105 after, the same run")
	player.set_attribute("range", 200)
	check_eq(player.get_attribute("range"), 100, "the other stats as before")
	var listed: Array = setup[1].earned_this_run(player)
	check(listed.any(func(e: Dictionary) -> bool: return e["id"] == "unlocks:soldier:cap"), "on the summary")
	await _clear(setup[0])


func test_nothing_unlocks_outside_the_campaign() -> void:
	Global.game_mode = Global.MODE_STANDARD
	var setup := _game(["soldier"])
	_beat(setup[1], "lighthouse")
	setup[1].game_won(true)
	check_eq(Global.unlocks.owned(ChallengeService.who_for_player(setup[0].all_players[0])), {}, "an arena win")
	await _clear(setup[0])


func test_kits_one_and_three_take_two_wins() -> void:
	var setup := _game(["mage"])
	var player: Node = setup[0].all_players[0]
	setup[0].mult = 2.5
	setup[1].game_won(true)
	check(_has(player, "kit1"), "a win: kit 1")
	check(not _has(player, "kit3"), "however hard it was")
	await _clear(setup[0])
	setup = _game(["mage"])
	player = setup[0].all_players[0]
	setup[0].mult = 1.7
	setup[1].game_won(true)
	check(not _has(player, "kit3"), "x1.7 isn't enough")
	setup[0].mult = 1.7999999
	setup[1].game_won(true)
	check(_has(player, "kit3"), "x1.8, however it adds up")
	await _clear(setup[0])


func test_summary_knows_unlocks() -> void:
	for step: String in [Unlocks.CAP] + Unlocks.KIT_STEPS:
		for class_id: String in Kits.KITS:
			var notice := Unlocks.notice(class_id, step)
			check_eq(Unlocks.find_notice(notice["id"]), notice, "found by its id")
			check(str(notice["text"]) != "", "says what it's for")
	check_eq(Unlocks.find_notice("unlocks:mage:kit9"), {}, "no such step")
	var summary := WaveSummary.new()
	var entries := summary._challenges_in({"challenges": ["unlocks:mage:kit1", "shish_kebab", "nope"]})
	check_eq(entries.size(), 2, "listed with the challenges")
	summary.free()


func test_the_challenge_needs_the_kit_unlocked_and_played() -> void:
	var setup := _game(["brawler"], ["both_barrels"])
	for i in 6:
		_kill(setup, &"shot", _shot(3))
	check(not _has(setup[0].all_players[0], "kit2"), "it has to be your own")
	await _clear(setup[0])
	setup = _owner_game("brawler", "")
	for i in 6:
		_kill(setup, &"shot", _shot(3))
	check(not _has(setup[0].all_players[0], "kit2"), "and you have to be playing it")
	await _clear(setup[0])


func test_full_house() -> void:
	var setup := _owner_game("brawler")
	for i in 5:
		_kill(setup, &"shot", _shot(3))
	_kill(setup, &"shot", _shot(4))
	check(not _done(setup), "five and one")
	_kill(setup, &"shot", _shot(3))
	check(_done(setup), "six with one shot")
	await _clear(setup[0])


func test_crash_test() -> void:
	var setup := _owner_game("soldier")
	var decoys := [Node.new(), Node.new()]
	for i in 7:
		_kill(setup, &"booby_trap", decoys[0])
	_kill(setup, &"booby_trap", decoys[1])
	check(not _done(setup), "seven and one")
	_kill(setup, &"booby_trap", decoys[0])
	check(_done(setup), "eight with one decoy")
	for d: Node in decoys:
		d.free()
	await _clear(setup[0])


func test_penny_pincher() -> void:
	var setup := _owner_game("scavenger")
	_play_act(setup, "mole")
	_play_act(setup, "lighthouse", 0, 1)
	check(not _done(setup), "bought something early in the act")
	await _clear(setup[0])
	setup = _owner_game("scavenger")
	_play_act(setup, "mole")
	_play_act(setup, "lighthouse", 0, 4)
	check(not _done(setup), "bought something just before the boss")
	_play_act(setup, "crusher")
	check(not _done(setup), "only the Lighthouse counts")
	await _clear(setup[0])
	setup = _owner_game("scavenger")
	_play_act(setup, "mole", 0, 2)
	check(not _done(setup), "the Great Mole doesn't count")
	_play_act(setup, "lighthouse", 5)
	check(_done(setup), "act 1's shops don't matter, nor the one after its boss")
	await _clear(setup[0])


## Spends `before` ahead of chapter 1, and 5 after chapter `spend_after`.
func _play_act(setup: Array, boss_id: String, before := 0, spend_after := 0) -> void:
	var tracker: ChallengeTracker = setup[1]
	var player: Node = setup[0].all_players[0]
	player.resources = 100
	player.spend_resources(before)
	for chapter in range(1, 5):
		tracker.round_started(true)
		tracker.round_ended()
		if chapter == spend_after:
			player.spend_resources(5)
	tracker.round_started(false)
	_beat(tracker, boss_id)
	tracker.round_ended()


func test_steady_hands() -> void:
	var setup := _owner_game("sniper")
	setup[1].round_started(true)
	for i in 24:
		_fire(setup, 1)
	_fire(setup, 0)
	for i in 24:
		_fire(setup, 2)
	_fire(setup, 0, true)
	check(not _done(setup), "a miss starts it over")
	_fire(setup, 1)
	check(_done(setup), "25 in a row, a shot at a boss aside")
	await _clear(setup[0])


func test_delegating() -> void:
	var setup := _owner_game("engineer")
	var tracker: ChallengeTracker = setup[1]
	var turret := _shot(1)
	turret.from_equipment = true
	turret.source_kind = "mini_turret"
	tracker.round_started(true)
	for i in 30:
		_kill(setup, &"shot", turret)
		_kill(setup, &"swing", self, true)
	tracker.round_ended()
	check(not _done(setup), "as many as the turrets")
	tracker.round_started(true)
	for i in 30:
		_kill(setup, &"shot", turret)
	tracker.round_ended()
	check(_done(setup), "30 by turrets, more than by hand")
	await _clear(setup[0])


func test_critical_mass_and_quarantine() -> void:
	var setup := _owner_game("mage")
	var ball := _shot(1)
	ball.wave_art = "fireball"
	for i in 8:
		check(not _done(setup), "not at %d" % i)
		_kill(setup, &"shot", ball)
	check(_done(setup), "eight with one fireball")
	await _clear(setup[0])
	setup = _owner_game("medic")
	for i in 11:
		var dot := Dot.new()
		dot.kind = "plague"
		dot.batch = 77 if i != 3 else 78
		_kill(setup, &"plague", dot)
		dot.free()
		if i == 9:
			check(not _done(setup), "nine from one bubble and one from another")
	check(_done(setup), "ten from one bubble")
	await _clear(setup[0])


func test_running_hot() -> void:
	var setup := _owner_game("gunner")
	var player: Node = setup[0].all_players[0]
	var tracker: ChallengeTracker = setup[1]
	player.heat = 0.5
	for i in 40:
		_kill(setup, &"shot", _shot(i))
	check(not _done(setup), "cold kills")
	player.heat = 0.8
	for i in 29:
		_kill(setup, &"shot", _shot(i))
	player.overheated = true
	tracker.kit_goals.shot_fired(self, player)
	player.overheated = false
	_kill(setup, &"shot", _shot(50))
	check(not _done(setup), "overheating starts it over")
	for i in 29:
		_kill(setup, &"burn", self)
	check(_done(setup), "30 hot ones")
	await _clear(setup[0])


func test_touche() -> void:
	var setup := _owner_game("duelist")
	var player: Node = setup[0].all_players[0]
	for i in 2:
		_kill(setup, &"swing", self, true, true)
	_kill(setup, &"swing", self, true)
	player.health_changed.emit(player.health - 1)
	_kill(setup, &"swing", self, true, true)
	check(not _done(setup), "a hit starts it over")
	for i in 2:
		_kill(setup, &"swing", self, true, true)
	check(_done(setup), "three elites unhurt")
	await _clear(setup[0])


func test_signed_for() -> void:
	var setup := _owner_game("tank")
	var player: Node = setup[0].all_players[0]
	setup[1].kit_goals.slam_landed(player, 7)
	check(not _done(setup), "seven")
	setup[1].kit_goals.slam_landed(player, 8)
	check(_done(setup), "eight")
	await _clear(setup[0])


func test_booby_trap_blows_up_when_it_runs_out() -> void:
	var setup := _game(["soldier"], ["booby_trap"])
	var near := _runner(setup[0], Vector2(60, 0), 500)
	var far := _runner(setup[0], Vector2(200, 0), 500)
	var decoy := _place(setup[0], "booby_trap", Vector2.ZERO)
	check_eq(decoy.lives, 3, "three hits")
	decoy.expire()
	check(near.health <= 500 - 45, "45 or so to those near it")
	check_eq(far.health, 500, "nothing further out")
	await _clear(setup[0])


func test_mini_turret_shoots_and_stays_put() -> void:
	var setup := _game(["engineer"], ["two_for_one"])
	var stats := Equipment.stats(Equipment.find("mini_turret"), 0)
	var full := Equipment.stats(Equipment.find("turret"), 0)
	check_near(stats["cooldown"] * 2.0, full["cooldown"], "ready twice as often")
	check_eq(int(stats["damage"]) * 2, int(full["damage"]), "half the damage")
	check(not stats.has("pickup"), "can't be packed up")
	var target := _runner(setup[0], Vector2(60, 0), 500)
	var turret := _place(setup[0], "mini_turret", Vector2.ZERO)
	for i in 60:
		await get_tree().physics_frame
	check(target.health < 500, "it shoots")
	check(is_instance_valid(turret), "still there")
	await _clear(setup[0])


func test_plague_bubble_poisons_what_stands_in_it() -> void:
	var setup := _game(["medic"], ["plague_doctor"])
	var inside := _runner(setup[0], Vector2(30, 0), 500)
	var outside := _runner(setup[0], Vector2(300, 0), 500)
	inside.speed = 0.0
	outside.speed = 0.0
	var bubble := _place(setup[0], "plague_bubble", Vector2.ZERO)
	for i in 90:
		await get_tree().physics_frame
	check(inside.health < 500, "poisoned (%d left)" % inside.health)
	check(inside.health > 480, "but slowly")
	check_eq(outside.health, 500, "only inside")
	var dots := inside.get_children().filter(func(c: Node) -> bool: return c is Dot)
	check_eq(dots.size(), 1, "one dose, topped up")
	if not dots.is_empty():
		check_eq(dots[0].batch, bubble.get_instance_id(), "that knows its bubble")
	await _clear(setup[0])


func test_grapple_pulls_you_in_and_slams() -> void:
	var setup := _game(["tank"], ["special_delivery"])
	var player: Node = setup[0].all_players[0]
	player.position = Vector2.ZERO
	var target := _runner(setup[0], Vector2(120, 0), 500)
	target.speed = 0.0
	await get_tree().physics_frame
	var hook := _place(setup[0], "grapple_hook", Vector2.ZERO)
	for i in 60:
		await get_tree().physics_frame
	check(player.position.x > 60.0, "over to it (%.0f px)" % player.position.x)
	check(target.health < 500, "and landed hard")
	check(target.position.x > 115.0, "without dragging it back")
	check(not is_instance_valid(hook), "the hook's gone")
	await _clear(setup[0])


func test_redline_hits_harder_hot() -> void:
	var setup := _game(["gunner"], ["redline"])
	var player: Node = setup[0].all_players[0]
	var shots: Array = []
	player.shot_fired.connect(func(shot: Node) -> void: shots.append(shot.damage))
	player.heat = 0.0
	player._shoot(Vector2.LEFT)
	player.heat = 0.95
	player._shoot(Vector2.LEFT)
	check_eq(shots.size(), 2, "two shots")
	if shots.size() == 2:
		check(shots[1] > shots[0] * 1.5, "%s cold, %s hot" % shots)
	await _clear(setup[0])


func test_tightwad_follows_the_pocket() -> void:
	var setup := _game(["scavenger"], ["tightwad"])
	var player: Node = setup[0].all_players[0]
	var most := int(Kits.perk(player, "tightwad"))
	var base: int = player.get_attribute("fire_rate")
	check_eq(player.boosted_attribute("fire_rate"), base - most, "empty pockets")
	player.add_resources(1000)
	check_eq(player.boosted_attribute("fire_rate"), base + most, "full ones")
	check_eq(PlayerStats.snapshot(player)["attributes"]["fire_rate"], base + most, "shown with their stats")
	player.spend_resources(1000)
	check_eq(player.boosted_attribute("fire_rate"), base - most, "spent")
	check_eq(player.get_attribute("fire_rate"), base, "the stat itself never moves")
	await _clear(setup[0])


func test_rapier_is_narrow_and_long() -> void:
	var setup := _game(["duelist"], ["fencer"])
	var player: Node = setup[0].all_players[0]
	player.position = Vector2.ZERO
	player.body.rotation = 0.0
	var ahead := _runner(setup[0], Vector2(48, 0), 500)
	var beside := _runner(setup[0], Vector2(0, 40), 500)
	for r: Node in [ahead, beside]:
		r.speed = 0.0
	await get_tree().physics_frame
	player._try_melee()
	for i in 20:
		await get_tree().physics_frame
	check(ahead.health < 500, "what's in front")
	check_eq(beside.health, 500, "not what's beside")
	await _clear(setup[0])


func test_a_raised_cap_is_worth_a_little() -> void:
	check_near(CharacterClasses.stat_multiplier(105, "ranged_damage")
		/ CharacterClasses.stat_multiplier(100, "ranged_damage"), 1.07, "7% more damage", 0.01)
	check_near(CharacterClasses.stat_multiplier(120, "harvesting")
		/ CharacterClasses.stat_multiplier(100, "harvesting"), 1.08, "8% more resources", 0.01)
	var setup := _game(["brawler"])
	var player: Node = setup[0].all_players[0]
	player.set_attribute("ranged_damage", 105)
	check_eq(player.boosted_attribute("ranged_damage"), 100, "nothing without the unlock")
	player.raised_caps = {"ranged_damage": 105}
	player.set_attribute("ranged_damage", 105)
	check_eq(player.boosted_attribute("ranged_damage"), 105, "all of it with")
	await _clear(setup[0])
	check_near(CharacterClasses.block_chance(105), 0.815, "armor has its own step")
