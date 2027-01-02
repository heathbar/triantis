extends "res://tests/kit_case.gd"

const Augments := preload("res://game/player/augments.gd")
const AugmentStrip := preload("res://game/ui/augment_strip.gd")
const HealthHud := preload("res://game/ui/health_hud.gd")


func _player(class_id: String, kit := "", picks := {}) -> Node:
	var setup := _game([class_id], [kit])
	var player: Node = setup[0].all_players[0]
	player.class_mod_picks = picks
	setup[0].class_mod_fx._st[player] = setup[0].class_mod_fx._new_state(player)
	return player


func _texts(player: Node) -> Array:
	return Augments.of(player).map(func(a: Dictionary) -> String:
		return ("%s %s" % [a["stat"], a.get("text", "")]).strip_edges())


func test_nothing_to_show() -> void:
	var player := _player("soldier")
	check_eq(_texts(player), [], "a plain Soldier")
	player.game.queue_free()


func test_tightwad() -> void:
	var player := _player("scavenger", "tightwad")
	var most := int(Kits.perk(player, "tightwad"))
	player.resources = 0
	player._update_tightwad()
	check_eq(_texts(player), ["fire_rate -%d" % most], "empty pockets")
	player.add_resources(5000)
	check_eq(_texts(player), ["fire_rate +%d" % most], "full ones")
	player.game.queue_free()


func test_drum_mag_and_bayonet_side_by_side() -> void:
	var player := _player("soldier", "", {"drum": 2, "bayonet": 3})
	var fx: Node = player.game.class_mod_fx
	check_eq(_texts(player), ["fire_rate +0%"], "there from the start")
	fx._st[player].drum = 3.0
	fx._set_boost(player, "drum", {"fire_rate": 19})
	check_eq(_texts(player), ["fire_rate +30%"], "three seconds in, and only once")
	fx._timed(player, "bayonet", {"fire_rate": 16}, 3.0)
	check_eq(_texts(player), ["fire_rate +30%", "fire_rate"], "a melee kill adds a plain one")
	fx._set_boost(player, "bayonet", {})
	check_eq(_texts(player), ["fire_rate +30%"], "until it runs out")
	player.game.queue_free()


func test_ratchet_shows_what_the_next_swing_does() -> void:
	var player := _player("engineer", "", {"ratchet": 2})
	var fx: Node = player.game.class_mod_fx
	var s: RefCounted = fx._st[player]
	fx._time = 100.0
	s.ratchet = 4
	s.swing_at = 100.0
	s.landed = false
	check_eq(_texts(player), ["melee_damage +40%"], "mid-swing it may still land")
	fx._time = 100.0 + player.melee_interval + 0.1
	check_eq(_texts(player), ["melee_damage +30%"], "a miss takes off 10%")
	s.landed = true
	check_eq(_texts(player), ["melee_damage +40%"], "a hit doesn't")
	fx._time = 110.0
	check_eq(_texts(player), ["melee_damage +0%"], "too long without a swing")
	player.game.queue_free()


func test_the_rest() -> void:
	var player := _player("tank", "", {"bulwark": 1})
	var fx: Node = player.game.class_mod_fx
	fx._bulwark_gain(player, {"per": 5, "max": 25})
	check_eq(_texts(player), ["armor +5"], "Bulwark")
	player.game.queue_free()

	player = _player("gunner", "redline")
	check_eq(_texts(player), ["ranged_damage -33%"], "a cold Redline")
	player.heat = 1.0
	check_eq(_texts(player), ["ranged_damage +17%"], "a hot one")
	player.game.queue_free()

	player = _player("soldier", "one_two")
	fx = player.game.class_mod_fx
	fx._st[player].loaded = 5
	fx._st[player].swing_ready = true
	check_eq(_texts(player), ["ranged_damage x5", "melee_damage"], "One-Two, both ways")
	player.game.queue_free()

	player = _player("engineer", "", {"overclock": 3})
	player.game.class_mod_fx._st[player].charged = 3
	check_eq(_texts(player), ["melee_damage x3"], "Overclock III")
	player.game.queue_free()

	player = _player("mage", "fireball", {"void": 2})
	player.game.class_mod_fx._st[player].fed_next = 4
	check_eq(_texts(player), ["ranged_damage +40%"], "a fed Fireball")
	player.game.queue_free()

	player = _player("duelist")
	player.game.class_mod_fx._st[player].next_double = true
	check_eq(_texts(player), ["melee_damage"], "Riposte III")
	var shot := RefCounted.new()
	player.add_boost(shot, {"speed": 40, "fire_rate": 40, "armor": 40})
	check_eq(_texts(player), ["fire_rate", "melee_damage", "armor", "speed"], "and an Adrenaline Shot")
	player.remove_boost(shot)
	check_eq(_texts(player), ["melee_damage"], "that wears off")
	player.game.queue_free()


func test_every_stat_has_an_icon() -> void:
	for stat: String in Augments.ORDER:
		check(AugmentStrip.ICONS.has(stat), stat)


func test_the_strip_never_moves_the_panel() -> void:
	var player := _player("scavenger", "tightwad")
	for slot in 4:
		player.player_index = slot
		var hud := HealthHud.new()
		add_child(hud)
		hud.add_player(player)
		var column: Control = hud.get_child(-1)
		var panel: Control = column.get_child(1 if slot >= 2 else 0)
		var strip: Control = column.get_child(0 if slot >= 2 else 1)
		player.player_index = slot
		strip.set_process(false)
		strip.hide()
		await get_tree().process_frame
		await get_tree().process_frame
		var before := panel.get_global_rect()
		strip.set_process(true)
		await get_tree().process_frame
		await get_tree().process_frame
		check(strip.visible, "shown for Tightwad")
		check_eq(panel.get_global_rect(), before, "corner %d" % slot)
		check(not panel.get_global_rect().intersects(strip.get_global_rect()), "clear of the panel")
		hud.free()
	player.game.queue_free()


func test_boosts_go_past_the_cap() -> void:
	var player := _player("scavenger", "tightwad")
	var most := int(Kits.perk(player, "tightwad"))
	player.set_attribute("fire_rate", 500)
	check_eq(player.get_attribute("fire_rate"), 100, "the stat itself stops at 100")
	player.add_resources(5000)
	check_eq(player.boosted_attribute("fire_rate"), 100 + most, "full pockets go on top")
	var full: float = player.fire_interval
	var shot := RefCounted.new()
	player.add_boost(shot, {"fire_rate": 40, "armor": 400, "speed": 40})
	check_eq(player.boosted_attribute("fire_rate"), 140 + most, "so does everything else")
	check(player.fire_interval < full, "and it really is faster")
	check_near(player.block_chance, 0.9, "nobody is ever unhittable")
	player.remove_boost(shot)
	player.spend_resources(5000)
	check_eq(player.boosted_attribute("fire_rate"), 100 - most, "empty pockets come off the 100")
	player.set_attribute("fire_rate", -500)
	check_eq(player.boosted_attribute("fire_rate"), -100 - most, "and go below -100")
	player.game.queue_free()
