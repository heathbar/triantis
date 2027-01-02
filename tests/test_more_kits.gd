extends "res://tests/kit_case.gd"

const BossBody := preload("res://game/bosses/boss_body.gd")
const ModShot := preload("res://game/class_mods/mod_shot.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const ResourcePickup := preload("res://game/items/resource_pickup.gd")
const Stuck := preload("res://game/kits/stuck.gd")
const SOLID := PhysicsLayers.WALLS | PhysicsLayers.FENCES

var _shots: Array[Node] = []
# Their damage as they were fired: most are gone by the time it's asked.
var _damages: Array[int] = []


func test_one_two_charges_back_and_forth() -> void:
	var setup := _start("soldier", "one_two")
	var player: Node = setup[0].all_players[0]
	var state: Object = setup[0].class_mod_fx._st[player]
	check_eq(player.damage, 8, "the rifle's a bit weaker")
	var target := _runner(setup[0], Vector2(26, 0), 5000)
	target.speed = 0.0
	var plain: int = player.melee_damage
	await _swing(player)
	check_eq(5000 - target.health, plain, "a plain swing")
	check_eq(state.loaded, 5, "loads five shots")
	target.position = Vector2(60, 0)
	target.velocity = Vector2.ZERO
	for i in 6:
		player._shoot(Vector2.RIGHT)
		await get_tree().physics_frame
	check_eq(_damages, [11, 11, 11, 11, 11, 8] as Array[int], "and only five")
	for i in 4:
		player._shoot(Vector2.RIGHT)
	await _frames(30)
	check(state.swing_ready, "ten that hit charge the next swing")
	player.position = target.position - Vector2(26, 0)
	target.velocity = Vector2.ZERO
	var before: int = target.health
	await _swing(player)
	check_eq(before - target.health, plain * 2, "which does double")
	check(not state.swing_ready, "once")
	await _finish(setup)


func test_a_charged_swing_that_misses_is_kept() -> void:
	var setup := _start("soldier", "one_two")
	var player: Node = setup[0].all_players[0]
	var state: Object = setup[0].class_mod_fx._st[player]
	state.swing_ready = true
	await _swing(player)
	check(state.swing_ready, "still charged")
	await _finish(setup)


func test_the_larger_shot_bonus_counts() -> void:
	var setup := _start("soldier", "one_two")
	var player: Node = setup[0].all_players[0]
	var state: Object = setup[0].class_mod_fx._st[player]
	state.loaded = 1
	state.shot_bonus = 1.5
	player._shoot(Vector2.LEFT)
	check_eq(_damages[0], 12, "Bayonet's half, not both")
	await _finish(setup)


func test_battle_standard_boosts_who_stands_by_it() -> void:
	var setup := _start("soldier", "standard_bearer")
	var player: Node = setup[0].all_players[0]
	var rate: int = player.boosted_attribute("fire_rate")
	var armor: int = player.boosted_attribute("armor")
	_place(setup[0], "battle_standard", Vector2(20, 0))
	_place(setup[0], "battle_standard", Vector2(-20, 0))
	await _frames(5)
	check_eq(player.boosted_attribute("fire_rate"), rate + 15, "faster, once for two flags")
	check_eq(player.boosted_attribute("armor"), armor + 15, "tougher")
	player.position = Vector2(400, 0)
	await _frames(30)
	check_eq(player.boosted_attribute("fire_rate"), rate, "not from over there")
	await _finish(setup)


func test_grab_pack_pulls_loot_and_recharges() -> void:
	var setup := _start("scavenger", "smash_and_grab")
	var player: Node = setup[0].all_players[0]
	player.body.rotation = 0.0
	var beside := _runner(setup[0], Vector2(40, 6), 500)
	beside.speed = 0.0
	for i in 5:
		setup[0]._spawn_resource(Vector2(40 + i * 8, 70))
	setup[0]._spawn_resource(Vector2(40, 400))
	check(player.use_equipment(), "used")
	var full: float = player.equipment_cooldown_total
	await _frames(12)
	check(player.position.x > 60.0 and player.position.x < 100.0, "a short dash (%.0f)" % player.position.x)
	check_near(player.equipment_cooldown, full - 5 * 0.2 - 12.0 / 60.0, "0.2 s for each of the five", 0.06)
	check_eq(beside.health, 500, "nobody's hurt")
	check(absf(beside.position.y - 6.0) > 3.0, "but they're knocked aside")
	await _frames(60)
	check_eq(get_tree().get_nodes_in_group("pickups").size(), 1, "all but the far one")
	await _finish(setup)


func test_pickaxe_mines_the_big_ones() -> void:
	var setup := _start("scavenger", "prospector")
	var player: Node = setup[0].all_players[0]
	var small := _runner(setup[0], Vector2(26, -8), 5000)
	var elite := _runner(setup[0], Vector2(26, 8), 5000)
	elite.is_elite = true
	var dropped := [0]  # A lambda gets its own copy of an int.
	setup[0].child_entered_tree.connect(func(node: Node) -> void: dropped[0] += int(node is ResourcePickup))
	for r: Node in [small, elite]:
		r.speed = 0.0
	for i in 7:
		small.position = Vector2(26, -8)
		elite.position = Vector2(26, 8)
		for r: Node in [small, elite]:
			r._knockback_velocity = Vector2.ZERO
		await _swing(player)
		check_eq(dropped[0], mini(i + 1, 5), "after %d hits" % (i + 1))
	await _finish(setup)


func test_crossbow_pins_to_a_wall() -> void:
	var setup := _start("sniper", "crossbow")
	var player: Node = setup[0].all_players[0]
	_wall(setup[0], Vector2(160, 0))
	var near := _runner(setup[0], Vector2(90, 0), 5000)
	near.speed = 0.0
	player._shoot(Vector2.RIGHT)
	await _frames(35)
	check(near.position.x > 130.0, "thrown back (%.0f)" % near.position.x)
	check(near._chill_mult < 0.1 and near._slow_left > 0.5, "and pinned")
	near.position = Vector2(90, 100)
	near._slow_left = 0.0
	near._refresh_slow()
	player.position = Vector2(0, 100)
	player._fire_cooldown = 0.0
	player._shoot(Vector2.UP)
	await _frames(5)
	check(near._slow_left <= 0.0, "only the one it hit")
	await _finish(setup)


func test_crossbow_leaves_the_open_alone() -> void:
	var setup := _start("sniper", "crossbow")
	var player: Node = setup[0].all_players[0]
	var target := _runner(setup[0], Vector2(90, 0), 5000)
	target.speed = 0.0
	player._shoot(Vector2.RIGHT)
	await _frames(40)
	check(target.position.x > 150.0, "thrown back")
	check(target._slow_left <= 0.0, "nothing to pin it to")
	await _finish(setup)


func test_ghillie_suit_ends_with_one_big_shot() -> void:
	var setup := _start("sniper", "ghillie_suit")
	var player: Node = setup[0].all_players[0]
	check(player.use_equipment(), "on")
	check(player.is_in_group(&"cloaked"), "hidden")
	await _frames(3)
	player._shoot(Vector2.LEFT)
	player._shoot(Vector2.LEFT)
	check_eq(_damages[0], roundi(player.damage * 2.5), "2.5x")
	check_eq(_damages[1], player.damage, "once")
	await _frames(2)
	check(not player.is_in_group(&"cloaked"), "and seen again")
	player.equipment_cooldown = 0.0
	player.use_equipment()
	await _swing(player)
	check(not player.is_in_group(&"cloaked"), "a swing gives it away too")
	player._shoot(Vector2.LEFT)
	check_eq(_damages[2], player.damage, "and loses the bonus")
	await _finish(setup)


func test_a_wrench_hurries_the_turret() -> void:
	var setup := _start("engineer", "percussive_maintenance")
	var player: Node = setup[0].all_players[0]
	var standard := Equipment.stats(Equipment.find("turret"), player.get_attribute("engineering"))
	check_near(player.equipment_stats()["interval"], standard["interval"] / 0.7, "30% slower left alone", 0.001)
	player.class_mod_picks = {"ratchet": 1}
	var state: Object = setup[0].class_mod_fx._st[player]
	check(player.use_equipment(), "put down")
	var turret: Deployable = get_tree().get_first_node_in_group("deployables")
	turret.global_position = Vector2(24, 0)
	var life: float = turret.duration
	state.ratchet = 2
	state.landed = true
	state.swing_at = setup[0].class_mod_fx._time
	await _swing(player)
	check(turret.is_hurried(), "sped up")
	check_eq(turret.duration, life, "and no longer lived")
	player._melee_cooldown = 0.0
	await _swing(player)
	check_eq(state.ratchet, 2, "neither a hit nor a miss for Ratchet")
	turret.global_position = Vector2(-24, 0)
	turret._hurry_left = 0.0
	await _swing(player)
	check(not turret.is_hurried(), "not from the wrong side")
	await _finish(setup)


func test_live_wire_needs_two_posts() -> void:
	var setup := _start("engineer", "live_wire")
	var player: Node = setup[0].all_players[0]
	player.position = Vector2(0, -50)
	check(player.use_equipment(), "one post")
	check_eq(player.equipment_cooldown, 0.0, "costs nothing")
	await _frames(2)
	player.position = Vector2(0, 50)
	check(player.use_equipment(), "and another")
	check(player.equipment_cooldown > 15.0, "starts the clock")
	await _frames(2)
	check_eq(get_tree().get_nodes_in_group("deployables").size(), 1, "makes one wire")
	var on_it := _runner(setup[0], Vector2(0, 0), 500)
	var off_it := _runner(setup[0], Vector2(80, 0), 500)
	off_it.speed = 0.0
	await _frames(6)
	var bill: int = 500 - on_it.health
	check(bill >= 10, "shocks what's on it (%d)" % bill)
	check(on_it._chill_mult < 0.1, "and stops it")
	await _frames(20)
	check_eq(500 - on_it.health, bill, "once a second")
	check_eq(off_it.health, 500, "and nothing else")
	await _finish(setup)


func test_live_wire_wont_go_through_walls_or_too_far() -> void:
	var setup := _start("engineer", "live_wire")
	var player: Node = setup[0].all_players[0]
	_wall(setup[0], Vector2(50, 0))
	await _frames(2)
	for at: Vector2 in [Vector2(0, 0), Vector2(100, 0), Vector2(100, 400)]:
		player.position = at
		check(player.use_equipment(), "post at %s" % at)
		await _frames(2)
		check_eq(player.equipment_cooldown, 0.0, "still the first one")
		var posts := get_tree().get_nodes_in_group("deployables")
		check_eq(posts.size(), 1, "moved, not added")
		check_eq(posts[0].global_position, at, "to here")
	await _finish(setup)


func test_door_kicker_drives_them_into_the_wall() -> void:
	var setup := _start("brawler", "door_kicker")
	var player: Node = setup[0].all_players[0]
	player.body.rotation = 0.0
	_wall(setup[0], Vector2(200, 0))
	var ahead := _runner(setup[0], Vector2(70, 4), 5000)
	var behind := _runner(setup[0], Vector2(-60, 0), 5000)
	behind.speed = 0.0
	var health: int = player.health
	await _frames(2)
	check(player.use_equipment(), "charge")
	await _frames(45)
	check(ahead.position.x > 150.0, "shoved to the wall (%.0f)" % ahead.position.x)
	check(ahead._slow_left > 0.8 and ahead._chill_mult < 0.1, "and stunned there (%.1f)" % ahead._slow_left)
	await _frames(30)
	check_eq(player.health, health, "unhurt, and not left touching it")
	check(player.position.x > 100.0 and player.position.x < ahead.position.x, "just behind it")
	check(behind._slow_left <= 0.0, "nothing behind")
	await _finish(setup)


func test_flashbang_stuns_without_hurting() -> void:
	var setup := _start("brawler", "flash_and_clear")
	var player: Node = setup[0].all_players[0]
	player.body.rotation = 0.0
	var near := _runner(setup[0], Vector2(150, 50), 500)
	var far := _runner(setup[0], Vector2(150, 180), 500)
	for r: Node in [near, far]:
		r.speed = 0.0
	check(player.use_equipment(), "thrown")
	await _frames(50)
	check(near._slow_left > 0.8 and near._chill_mult < 0.1, "stunned")
	check_eq(near.health, 500, "unhurt")
	check(far._slow_left <= 0.0, "not from over there")
	await _frames(40)
	check_eq(get_tree().get_nodes_in_group("deployables").size(), 0, "gone")
	await _finish(setup)


func test_round_trip_hits_both_ways_and_comes_home() -> void:
	var setup := _start("mage", "round_trip")
	var player: Node = setup[0].all_players[0]
	var target := _runner(setup[0], Vector2(100, 0), 5000)
	target.speed = 0.0
	target.mass = 1000.0
	player._shoot(Vector2.RIGHT)
	var orb := _shots[0]
	check_eq(orb.damage, player.damage, "%d a hit" % player.damage)
	var furthest := 0.0
	var beside := _runner(setup[0], Vector2(0, 70), 5000)
	beside.speed = 0.0
	var last := Vector2.ZERO
	for i in 260:
		if not is_instance_valid(orb):
			break
		furthest = maxf(furthest, orb.position.x)
		last = orb.position
		if orb._returned:
			player.position.y = minf(player.position.y + 1.0, 50.0)
		await get_tree().physics_frame
	check(furthest > 180.0 and furthest < 240.0, "out to its range (%.0f)" % furthest)
	check(not is_instance_valid(orb), "then home")
	check(last.distance_to(player.position) < 16.0, "wherever home has got to")
	check_eq(5000 - target.health, player.damage * 2, "hitting on the way out and back")
	check(beside.health < 5000, "and popping there")
	await _finish(setup)


func test_round_trip_turns_at_a_wall() -> void:
	var setup := _start("mage", "round_trip")
	var orb := _orb(setup)
	check(orb.on_wall(Vector2(60, 0), Vector2.LEFT), "carries on")
	check(orb._returned and orb.direction.x < 0.0, "the other way")
	check(not orb.on_wall(Vector2(20, 0), Vector2.RIGHT), "only once")
	await _finish(setup)


func test_round_trip_leaves_its_vortex_out_there() -> void:
	var setup := _start("mage", "round_trip")
	setup[0].all_players[0].class_mod_picks = {"void": 3}
	var orb := _orb(setup)
	check(orb.vortex_radius > 0.0, "Void III's vortex")
	orb.global_position = Vector2(150, 0)
	orb._fly_back()
	check_eq(orb.vortex_radius, 0.0, "left where it turned")
	var near := _runner(setup[0], Vector2(150, 20), 5000)
	near.speed = 0.0
	orb.global_position = Vector2(150, 0)
	orb._physics_process(0.016)
	check(orb._tethers.is_empty(), "and nothing's dragged home")
	await _finish(setup)


func test_mirror_image_blinks_and_draws_them_off() -> void:
	var setup := _start("mage", "smoke_and_mirrors")
	var player: Node = setup[0].all_players[0]
	player.body.rotation = 0.0
	_wall(setup[0], Vector2(400, 0))
	var between := _runner(setup[0], Vector2(60, 0), 500)
	between.speed = 0.0
	await _frames(2)
	check(player.use_equipment(), "blink")
	check_near(player.position.x, 130.0, "130 px, through whoever's there", 12.0)
	var double: Node = get_tree().get_first_node_in_group("decoys")
	check(double != null and double.global_position.length() < 2.0, "leaving a double")
	check(double != null and double.lures(Vector2(150, 0)) and not double.lures(Vector2(250, 0)), "that draws 200 px")
	player.position = Vector2(330, 0)
	player.equipment_cooldown = 0.0
	player.use_equipment()
	check(player.position.x < 395.0, "but not through walls (%.0f)" % player.position.x)
	await _frames(60 * 5)
	check(get_tree().get_nodes_in_group("decoys").is_empty(), "gone in 4 s or so")
	await _finish(setup)


func test_bonesaw_heals_every_twenty() -> void:
	var standard := Global.loadout_for_character(Global.character_of_class("medic"))
	var setup := _start("medic", "bonesaw")
	var player: Node = setup[0].all_players[0]
	check_eq(player.get_attribute("melee_damage"), 0, "no melee penalty")
	check_eq(player.get_attribute("ranged_damage"), standard["attributes"].get("ranged_damage", 0) - 15, "weaker shots")
	check_near(player.shot_speed * player.shot_lifetime, 250.0, "a shorter Pistol", 2.0)
	var fx: Node = setup[0].class_mod_fx
	for i in 20:
		fx.melee_kill(player)
	await _frames(3)
	check_eq(fx._st[player].saw_kills, 20, "kept while nobody's hurt")
	player.health = player.max_health - 1
	await _frames(3)
	check_eq(player.health, player.max_health, "then spent on whoever is")
	check_eq(fx._st[player].saw_kills, 0, "and starts over")
	await _finish(setup)


func test_a_real_saw_kill_counts_once() -> void:
	var setup := _start("medic", "bonesaw")
	var player: Node = setup[0].all_players[0]
	var victim := _runner(setup[0], Vector2(22, 0), 1)
	victim.died.connect(func(who: Node, at: Vector2) -> void:
		setup[0].class_mod_fx.on_enemy_died(who, at, victim))
	victim.speed = 0.0
	await _swing(player)
	check_eq(setup[0].class_mod_fx._st[player].saw_kills, 1, "one kill")
	await _finish(setup)


func test_bubble_grenade_finds_the_hurt() -> void:
	var setup := _start("medic", "house_call")
	var medic: Node = setup[0].all_players[0]
	medic.body.rotation = 0.0
	var friend := _join(setup[0], "tank", Vector2(120, 40))
	friend.health = friend.max_health - 1
	check(medic.use_equipment(), "thrown")
	var bubble: Deployable = get_tree().get_first_node_in_group("deployables")
	await _frames(35)
	check(bubble.global_position.distance_to(friend.global_position) < 8.0, "to them")
	await _frames(100)
	check_eq(friend.health, friend.max_health, "and it heals")
	check(bubble.duration < 9.0, "for a while")
	medic.equipment_cooldown = 0.0
	bubble.expire()
	await _frames(2)
	medic.aiming = true
	medic.use_equipment()
	await _frames(35)
	for d: Node in get_tree().get_nodes_in_group("deployables"):
		check_near(d.global_position.x, 170.0, "as far as you aim when nobody's hurt", 3.0)
	await _finish(setup)


func test_daisy_chain_goes_off_together() -> void:
	var setup := _start("gunner", "daisy_chain")
	var player: Node = setup[0].all_players[0]
	player.body.rotation = 0.0
	check(player.use_equipment(), "laid")
	var chain: Deployable = get_tree().get_first_node_in_group("deployables")
	check_eq(chain._mines.size(), 3, "three mines")
	check_near(chain._mines[0].distance_to(chain._mines[1]), 35.0, "35 px apart")
	check_near(chain._mines[0].x, chain._mines[2].x, "in a row across the way")
	await _frames(50)
	check(is_instance_valid(chain), "waiting")
	var along: Vector2 = chain._mines[0].direction_to(chain._mines[2])
	var trips := _runner(setup[0], chain._mines[0] + along * 10.0, 5000)
	var other := _runner(setup[0], chain._mines[2] + along * 45.0, 5000)
	for r: Node in [trips, other]:
		r.speed = 0.0
	await _frames(40)
	check(not is_instance_valid(chain), "all gone")
	check(other.health < 5000, "the far one's went off too")
	check(trips.health < other.health, "and they add up (%d, %d)" % [trips.health, other.health])
	await _finish(setup)


func test_coolant_flush() -> void:
	var setup := _start("gunner", "coolant_flush")
	var player: Node = setup[0].all_players[0]
	var near := _runner(setup[0], Vector2(40, 0), 500)
	near.speed = 1.0
	player.heat = 1.0
	player.overheated = true
	check(player.use_equipment(), "used")
	check_eq(player.heat, 0.0, "cold")
	check(not player.overheated, "and unlocked")
	for i in 40:
		player._shoot(Vector2.LEFT)
	check_eq(player.heat, 0.0, "and stays so")
	await _frames(30)
	check(near.position.x > 70.0, "steam pushes them back (%.0f)" % near.position.x)
	check_near(near._chill_mult, 0.6, "and slows them")
	await _frames(60 * 4)
	player._shoot(Vector2.LEFT)
	check(player.heat > 0.0, "back to normal after")
	await _finish(setup)


func test_ball_and_chain_hits_hard_far_out() -> void:
	var setup := _start("tank", "ball_and_chain")
	var player: Node = setup[0].all_players[0]
	var close := _runner(setup[0], Vector2(20, 0), 5000)
	var far := _runner(setup[0], Vector2(52, 0), 5000)
	for r: Node in [close, far]:
		r.speed = 0.0
	await _swing(player)
	check_eq(5000 - far.health, player.melee_damage, "all of it at the end")
	check_eq(5000 - close.health, roundi(player.melee_damage * 0.5), "half up close")
	await _finish(setup)


func test_scorched_earth_burns_the_ground() -> void:
	var setup := _start("tank", "scorched_earth")
	var player: Node = setup[0].all_players[0]
	var fx: Node = setup[0].class_mod_fx
	for i in 30:
		player._shoot(Vector2.from_angle(TAU * i / 30.0))
	await _frames(45)
	check_eq(fx._patches[player].size(), 12, "twelve patches at most")
	var at: Vector2 = fx._patches[player][11].global_position
	check_near(at.length(), 120.0, "where the flames land", 20.0)
	var stood := _runner(setup[0], at, 5000)
	stood.speed = 0.0
	await _frames(60)
	var fire: Node = fx.burn_of(stood)
	check(fire != null, "sets them on fire")
	check(fire != null and fire.stacks <= 3, "three stacks at most")
	await _frames(80)
	check(stood.health < 5000, "it hurts")
	check(not fx._patches.has(player), "and it's out after 2 s")
	await _finish(setup)


func test_one_flame_keeps_one_patch() -> void:
	var setup := _start("tank", "scorched_earth")
	var player: Node = setup[0].all_players[0]
	for i in 10:
		player._shoot(Vector2.RIGHT)
		await _frames(7)
	await _frames(30)
	check(setup[0].class_mod_fx._patches[player].size() <= 5, "the same ground, kept alight")
	await _finish(setup)


func test_knives_stick_until_the_katana_pulls_them() -> void:
	var setup := _start("duelist", "pocketful_of_knives")
	var player: Node = setup[0].all_players[0]
	var target := _runner(setup[0], Vector2(26, 0), 5000)
	target.speed = 0.0
	target.mass = 1000.0
	player._shoot(Vector2.RIGHT)
	await _frames(6)
	check_eq(5000 - target.health, player.damage * 3, "three knives")
	var before: int = target.health
	await _swing(player)
	check_eq(before - target.health, roundi(player.melee_damage * 1.45), "15% for each")
	before = target.health
	await _swing(player)
	check_eq(before - target.health, player.melee_damage, "then they're out")
	for i in 5:
		player._shoot(Vector2.RIGHT)
	await _frames(6)
	before = target.health
	await _swing(player)
	check_eq(before - target.health, roundi(player.melee_damage * 2.5), "ten count at most")
	player._shoot(Vector2.RIGHT)
	await _frames(6)
	check(_stuck_in(target), "stuck")
	await _frames(60 * 4)
	check(not _stuck_in(target), "they fall out after 4 s")
	await _finish(setup)


func test_a_killing_spree_lasts() -> void:
	var setup := _start("duelist", "killing_spree")
	var player: Node = setup[0].all_players[0]
	var speed: int = player.boosted_attribute("speed")
	check(player.use_equipment(), "used")
	var shot: Deployable = get_tree().get_first_node_in_group("deployables")
	check(player.boosted_attribute("speed") > speed, "faster")
	var life: float = shot.duration
	setup[0].class_mod_fx.melee_kill(player)
	check_near(shot.duration, life + 1.0, "a second for a kill")
	for i in 20:
		setup[0].class_mod_fx.melee_kill(player)
	check_near(shot.duration, 10.0, "ten at most")
	await _frames(60 * 9)
	check(is_instance_valid(shot), "still going")
	check_near(player.equipment_cooldown, player.equipment_cooldown_total, "the recharge waits for it", 0.05)
	await _frames(80)
	check(not is_instance_valid(shot), "over")
	check(player.equipment_cooldown < player.equipment_cooldown_total, "now it recharges")
	await _finish(setup)


func test_every_kits_art_is_there() -> void:
	const PlayerGun := preload("res://game/player/player_gun.gd")
	const MeleeSwing := preload("res://game/weapons/melee_swing.gd")
	for type: Dictionary in Guns.TYPES:
		check(PlayerGun.TEXTURES.has(type["id"]), "%s has a picture" % type["id"])
		check(PlayerGun.SHOT_SOUNDS.has(type["id"]), "%s has a sound" % type["id"])
		if type.has("art"):
			check(not ModArt.frames(type["art"]).is_empty(), "%s's shots have a picture" % type["id"])
	for type: Dictionary in Melee.TYPES:
		check(ResourceLoader.exists(MeleeSwing.TEXTURE_PATH % type["id"]), "%s has a picture" % type["id"])
	for anim: String in ["smoke_puff", "steam", "echo_pop"]:
		check(ModArt.frames(anim).size() > 3, anim)


# Everyone's equipment is drawn in other squads' games from its stats alone.
func test_ghosts_of_kit_equipment_work_alone() -> void:
	var setup := _start("soldier", "")
	for class_id: String in Kits.KITS:
		for kit: Dictionary in Kits.KITS[class_id]:
			if not kit.has("equipment"):
				continue
			var item := Equipment.find(kit["equipment"])
			var real := Equipment.create(item, setup[0].all_players[0], Equipment.stats(item, 0))
			setup[0].add_child(real)
			var state: float = real.ghost_state()
			var setup_data: Dictionary = real.ghost_setup()
			var ghost := Equipment.create(item, null, Equipment.stats(item, 0))
			ghost.ghost = true
			ghost.ghost_value = state
			setup[0].add_child(ghost)
			ghost.apply_ghost_setup(setup_data)
			await _frames(3)
			check(is_instance_valid(ghost), "%s: still there" % item["id"])
			if is_instance_valid(ghost):
				ghost.free()
			if is_instance_valid(real):
				real.free()
	await _finish(setup)


func _start(class_id: String, kit: String) -> Array:
	var setup := _game([class_id], [kit])
	_watch(setup[0], setup[0].all_players[0])
	return setup


func _join(game: Node, class_id: String, at: Vector2) -> Node:
	var player: Node = load(PLAYER_SCENE).instantiate()
	player.player_index = 1
	player.class_id = class_id
	var loadout := Global.loadout_for_character(Global.character_of_class(class_id))
	for part: String in ["attributes"]:
		player.set(part, loadout[part])
	player.gun_id = loadout["gun"]
	player.melee_id = loadout["melee"]
	player.equipment_id = loadout["equipment"]
	player.game = game
	game.add_child(player)
	game.all_players.append(player)
	_watch(game, player)
	player.position = at
	return player


func _runner(game: Node, at: Vector2, health: int) -> Node:
	var enemy := super(game, at, health)
	enemy.collision_mask |= SOLID
	return enemy


func _watch(game: Node, player: Node) -> void:
	game.class_mod_fx.watch(player)
	player.collision_mask |= SOLID
	player.position = Vector2.ZERO
	player.body.rotation = 0.0
	player.shot_fired.connect(func(shot: Node) -> void:
		_shots.append(shot)
		_damages.append(shot.damage))


func _orb(setup: Array) -> Node:
	setup[0].all_players[0]._shoot(Vector2.RIGHT)
	return _shots[-1]


func _wall(game: Node, at: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = PhysicsLayers.WALLS
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(20, 300)
	wall.add_child(shape)
	wall.position = at
	game.add_child(wall)


func _swing(player: Node) -> void:
	player._melee_cooldown = 0.0
	player.body.rotation = 0.0
	player._try_melee()
	await _frames(22)


func _stuck_in(enemy: Node) -> bool:
	return enemy.get_children().any(func(c: Node) -> bool:
		return c.get_script() == Stuck and not c.is_queued_for_deletion())


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _finish(setup: Array) -> void:
	_shots.clear()
	_damages.clear()
	await _clear(setup[0])
