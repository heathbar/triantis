extends "res://tests/test_case.gd"
## Class Mods shared by the arena and the Campaign (scripts/class_mods/).

const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const BraidTide := preload("res://scripts/braid/braid_tide.gd")
const ExplosionArt := preload("res://scripts/explosion_art.gd")
const Blast := preload("res://scripts/equipment/blast.gd")
const ClassModPicker := preload("res://scripts/class_mods/class_mod_picker.gd")


func test_every_tree_deals_three_cards() -> void:
	for class_id in ClassMod.TREES:
		var player := _FakePlayer.new()
		player.class_id = class_id
		var cards := ClassMod.offer(player, RandomNumberGenerator.new())
		check_eq(cards.size(), ClassMod.OFFER_COUNT, "%s gets %d cards" % [class_id, ClassMod.OFFER_COUNT])
		player.free()


## The picker's chalk boxes: a full one round the card the cursor's on, a
## fainter one round the selected card once it's moved off, none elsewhere.
func test_picker_boxes_the_cursor_and_the_selected_card() -> void:
	var player: Node = load("res://scenenodethings/player.tscn").instantiate()
	player.class_id = "tank"
	player.device = Global.KEYBOARD
	add_child(player)
	var picker := ClassModPicker.new()
	add_child(picker)
	var players: Array[Node] = [player]
	picker.open(players, 1)
	var seat: Dictionary = picker._seats[0]
	var boxes := func() -> Array:
		return (seat["panels"] + [seat["ready_button"]]).map(func(p: Control) -> int:
			return roundi(p.get_theme_stylebox("panel").rim_color.a * 100.0))
	check_eq(boxes.call(), [100, 0, 0, 0], "the cursor starts on the first card")
	picker._handle(seat, "down")
	picker._handle(seat, "accept")
	check_eq(boxes.call(), [0, 100, 0, 0], "the second card, selected")
	check_eq(seat["badges"].map(func(b: Control) -> float: return b.modulate.a), [0.0, 1.0, 0.0], "it says so")
	picker._handle(seat, "down")
	picker._handle(seat, "down")
	check_eq(boxes.call(), [0, roundi(ClassModPicker.SELECTED_RIM * 100.0), 0, 100], "on READY UP, still selected")
	picker._handle(seat, "bank")
	check(not seat["inspecting"], "nothing to inspect on READY UP")
	picker._handle(seat, "up")
	picker._handle(seat, "bank")
	check(seat["inspecting"] and seat["inspect_box"].visible, "X inspects a card")
	picker.free()
	player.free()


func test_ricochet_bounces_off_the_arena_edge() -> void:
	var shot := ModShot.new()
	shot.edge_bounds = Rect2(0, 0, 100, 100)
	shot.bounces_left = 1
	shot.direction = Vector2.RIGHT
	shot.speed = 100.0
	shot.lifetime = 10.0
	shot.position = Vector2(95, 50)
	add_child(shot)
	shot._physics_process(0.1)  # would end at x 105, past the edge
	check(shot.direction.x < 0.0, "turned back from the right edge")
	check_eq(shot.bounces_left, 0, "used its bounce")
	check(shot.global_position.x <= 100.0, "kept inside the field")
	shot.free()


func test_ricochet_range_shrinks_each_bounce() -> void:
	var shot := ModShot.new()
	shot.bounces_left = 3
	shot.bounce_gain = 0.05
	shot.damage = 100
	shot.speed = 1000.0
	shot.lifetime = 1.0
	add_child(shot)
	for leg in [700.0, 490.0, 343.0]:
		shot._age = 0.5
		check(shot.on_wall(Vector2.ZERO, Vector2.LEFT), "bounces")
		check_near((shot.lifetime - shot._age) * shot.speed, leg, "%d px left" % leg)
	check_eq(shot.damage, 116, "+5% a bounce")
	check(not shot.on_wall(Vector2.ZERO, Vector2.LEFT), "the 4th wall stops it")
	shot.free()


func test_rail_pierces_by_chance() -> void:
	var fx := ClassModFx.new()
	var player := _FakeShooter.new()
	player.class_id = "sniper"
	fx._st[player] = fx._new_state(player)
	seed(1)
	for level in [1, 2, 3]:
		player.class_mod_picks = {"rail": level}
		var pierced := 0
		for i in 2000:
			var shot := ModShot.new()
			fx._apply(shot, player, ClassMod.mechanics(player), true)
			if shot.pierce_left > 0:
				pierced += 1
			check_eq(shot.line_secs > 0.0, level == 3 and shot.pierce_left > 0, "only Rail III's piercing shots burn")
			shot.free()
		check_near(pierced / 2000.0, 0.2 if level == 1 else 0.3, "Rail %d's chance" % level, 0.04)
	player.free()
	fx.free()


func test_no_bounce_without_bounces_left() -> void:
	var shot := ModShot.new()
	shot.edge_bounds = Rect2(0, 0, 100, 100)
	shot.direction = Vector2.RIGHT
	shot.speed = 100.0
	shot.lifetime = 10.0
	shot.position = Vector2(95, 50)
	add_child(shot)
	shot._physics_process(0.1)
	check(shot.direction.x > 0.0, "flies straight off the edge")
	shot.free()


func test_salvage_three_takes_what_the_tide_swallows() -> void:
	var fx := ClassModFx.new()
	fx.game = Node2D.new()
	add_child(fx.game)
	var scavenger := _FakePlayer.new()
	scavenger.class_id = "scavenger"
	scavenger.class_mod_picks = {"salvage": 3}
	var squadmate := _FakePlayer.new()
	squadmate.class_id = "scavenger"
	squadmate.class_mod_picks = {"salvage": 2}
	fx._st[scavenger] = fx._new_state(scavenger)
	fx._st[squadmate] = fx._new_state(squadmate)
	fx.on_tide_pickups(3)
	check_eq(scavenger.harvested, 3, "Salvage III collects the swallowed pickups")
	check_eq(squadmate.harvested, 0, "Salvage II (and the rest of the squad) gets none")
	scavenger.free()
	squadmate.free()
	fx.game.free()
	fx.free()


func test_tide_reports_swallowed_pickups() -> void:
	var tide := BraidTide.new()
	add_child(tide)
	var behind := Node2D.new()
	behind.add_to_group("pickups")
	behind.position = Vector2(0, 0)
	add_child(behind)
	var ahead := Node2D.new()
	ahead.add_to_group("pickups")
	ahead.position = Vector2(1000, 0)
	add_child(ahead)
	var counts: Array[int] = []
	tide.pickups_swallowed.connect(func(pickups: Array[Node2D]) -> void: counts.append(pickups.size()))
	tide.update(500.0, 0.016, [])
	check_eq(counts, [1] as Array[int], "one pickup swallowed, reported once")
	check(not ahead.is_queued_for_deletion(), "the pickup ahead of the tide is left alone")
	tide.free()
	behind.free()
	ahead.free()


func test_small_blasts_use_the_small_explosion() -> void:
	check(ExplosionArt.is_small(24.0), "an Underbarrel burst (24 px) is small")
	check(ExplosionArt.is_small(36.0), "Underbarrel II-III bursts (36 px) are small")
	check(not ExplosionArt.is_small(60.0), "a bomber's blast (60 px) is big")
	var world := Node2D.new()
	add_child(world)
	var shot := ModShot.new()
	shot.fx = Node.new()  # (only checked for null: no spikes, lines or bomblets)
	shot.burst_radius = 24.0
	shot.position = Vector2(40, 30)
	world.add_child(shot)
	shot._stop()
	var blasts := world.get_children().filter(func(n: Node) -> bool: return n.get_script() == Blast)
	check_eq(blasts.size(), 1, "the grenade burst leaves one explosion")
	if blasts.size() == 1:
		check_eq(blasts[0].radius, 24.0, "sized to the burst")
		check_eq(blasts[0].position, Vector2(40, 30), "where the grenade stopped")
	shot.fx.free()
	world.free()


func test_choke_narrows_pellets_and_sends_them_further() -> void:
	var fx := ClassModFx.new()
	var player := _FakeShooter.new()
	add_child(player)
	var shot := ModShot.new()
	shot.direction = Vector2.from_angle(0.4)
	shot.lifetime = 1.0
	shot.damage = 5
	fx._choke(shot, player, ClassMod.TREES["brawler"]["gun"][2]["stages"][1], false)
	check_near(shot.direction.angle(), 0.2, "Choke II halves the pellet's angle off the aim")
	check_near(shot.lifetime, 1.4, "and it flies 40% further")
	check_eq(shot.damage, 5, "a pellet keeps its damage")
	shot.free()
	player.free()
	fx.free()


func test_choke_slug_carries_every_pellet() -> void:
	var fx := ClassModFx.new()
	var player := _FakeShooter.new()
	add_child(player)
	var shot := ModShot.new()
	shot.direction = Vector2.from_angle(0.3)
	shot.lifetime = 1.0
	shot.damage = 5
	shot.flak_shards = 5
	fx._choke(shot, player, ClassMod.TREES["brawler"]["gun"][2]["stages"][2], true)
	check_near(shot.direction.angle(), 0.0, "the slug flies dead on the aim")
	check_eq(shot.damage, 25, "with all 5 pellets' damage")
	check_eq(shot.pellet_weight, 5, "and counts as all 5 pellets")
	check_near(shot.lifetime, 2.8, "twice Choke's range")
	check_eq(shot.pierce_left, 99, "through everything")
	check_eq(shot.flak_shards, 0, "and never bursts into flak")
	shot.free()
	player.free()
	fx.free()


func test_point_blank_only_close_up() -> void:
	var shooter := Node2D.new()
	add_child(shooter)
	var near := _FakeEnemy.new()
	near.position = Vector2(50, 0)  # near edge 42 px away (8 px half extent)
	add_child(near)
	var far := _FakeEnemy.new()
	far.position = Vector2(70, 0)
	add_child(far)
	var shot := ModShot.new()
	shot.shooter = shooter
	shot.close_range = 48.0
	check(shot.is_close(near), "an enemy whose edge is 42 px away is close")
	check(not shot.is_close(far), "one 62 px away isn't")
	shot.free()
	shooter.free()
	near.free()
	far.free()


func test_point_blank_three_knocks_down_on_a_full_volley() -> void:
	var fx := _fx_with_game()
	var player := _FakeShooter.new()
	player.class_id = "brawler"
	player.class_mod_picks = {"pointblank": 3}
	var enemy := _FakeEnemy.new()
	add_child(enemy)
	var ev := ClassMod.mechanics(player)
	for i in 4:
		fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	check_eq(enemy.slows, 0, "4 of 5 pellets don't knock down")
	fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	check_eq(enemy.slows, 1, "the 5th pellet does")
	fx._volley_hit(_pellet(2, 5), enemy, player, ev)
	check_eq(enemy.slows, 2, "a slug counts as a full volley")
	enemy.free()
	player.free()
	fx.game.free()
	fx.free()


func test_pump_action_cuts_the_wait_once_per_volley() -> void:
	var fx := _fx_with_game()
	var player := _FakeShooter.new()
	player.class_id = "brawler"
	player.class_mod_picks = {"pump": 3}
	var dead := _FakeEnemy.new()
	dead.dead = true
	add_child(dead)
	var alive := _FakeEnemy.new()
	add_child(alive)
	var ev := ClassMod.mechanics(player)
	# Volley 1 kills with its first pellet, then lands 4: still one cut.
	for i in 4:
		fx._volley_hit(_pellet(1, 1), dead, player, ev)
	check_eq(player.cuts, [0.45] as Array[float], "a kill and 4 pellets in one volley cut once (50% of 0.9 s)")
	# Volley 2 lands 4 pellets on something it doesn't kill (a boss, say).
	for i in 3:
		fx._volley_hit(_pellet(2, 1), alive, player, ev)
	check_eq(player.cuts, [0.45] as Array[float], "3 pellets on a live enemy don't cut")
	fx._volley_hit(_pellet(2, 1), alive, player, ev)
	check_eq(player.cuts, [0.45, 0.45] as Array[float], "the 4th pellet landed cuts 50%, not the whole wait")
	# Stage 2: kills only.
	player.class_mod_picks = {"pump": 2}
	ev = ClassMod.mechanics(player)
	for i in 5:
		fx._volley_hit(_pellet(3, 1), alive, player, ev)
	check_eq(player.cuts.size(), 2, "Pump II: pellets alone don't cut")
	dead.free()
	alive.free()
	player.free()
	fx.game.free()
	fx.free()


func test_engineer_is_a_wrench_class() -> void:
	check_eq(ClassMod.main_slot("engineer"), "melee", "Engineer mods lean on the wrench")
	var ids := []
	for slot in ["melee", "gun"]:
		for branch in ClassMod.TREES["engineer"][slot]:
			ids.append("%s:%s" % [slot, branch["id"]])
	check_eq(ids, ["melee:torque", "melee:ratchet", "melee:overclock", "melee:linker", "gun:nailer"],
		"Engineer branches")


func test_overclock_counts_once_per_swing() -> void:
	var fx := _fx_with_game()
	var player := _FakeMelee.new()
	player.class_mod_picks = {"overclock": 1}
	player.equipment_cooldown = 5.0
	fx._st[player] = fx._new_state(player)
	var swing := Node.new()
	for i in 3:  # one swing hitting three enemies
		fx._on_melee_hit(null, player, swing)
	check_near(player.equipment_cooldown, 4.5, "0.5 s off for the swing, not per enemy")
	swing.free()
	player.free()
	fx.game.free()
	fx.free()


func test_overclock_three_charges_swings_on_equipment_use() -> void:
	var fx := _fx_with_game()
	var player := _FakeMelee.new()
	player.class_mod_picks = {"overclock": 3}
	fx._st[player] = fx._new_state(player)
	fx._on_equipment_used(null, player)
	check_eq(fx._st[player].charged, 3, "next 3 swings charged")
	player.free()
	fx.game.free()
	fx.free()


func test_ratchet_winds_up_and_down() -> void:
	var fx := _fx_with_game()
	var player := _FakeMelee.new()
	player.class_mod_picks = {"ratchet": 2}
	var s: Object = fx._new_state(player)
	fx._st[player] = s
	var st: Dictionary = ClassMod.mechanics(player)["ratchet"]
	for i in 8:
		var swing := Node.new()
		fx._on_melee_hit(null, player, swing)
		swing.free()
	check_eq(s.ratchet, 6, "stops at +60%")
	s.landed = false
	s.swing_at = fx._time
	fx._ratchet_wind_down(s, st)
	check_eq(s.ratchet, 5, "a miss takes one step off at stage II")
	s.swing_at = fx._time - 10.0
	s.landed = true
	fx._ratchet_wind_down(s, st)
	check_eq(s.ratchet, 0, "idle winds it all the way down")
	player.free()
	fx.game.free()
	fx.free()


func test_ratchet_three_rings_and_drops_back() -> void:
	var fx := _fx_with_game()
	var player := _FakeMelee.new()
	player.class_mod_picks = {"ratchet": 3}
	add_child(fx)
	fx.add_child(player)
	var s: Object = fx._new_state(player)
	fx._st[player] = s
	for i in 6:
		var swing := Node.new()
		fx._on_melee_hit(null, player, swing)
		swing.free()
	check_eq(s.ratchet, 3, "reaching +60% lets out the ring and drops to +30%")
	fx.game.free()
	fx.free()


func test_linker_wrench_hits_jump_to_nearby_enemies() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var near := _ZapTarget.new()
	near.position = Vector2(40, 0)
	var already := _ZapTarget.new()
	already.position = Vector2(20, 0)
	var far := _ZapTarget.new()
	far.position = Vector2(500, 0)
	for e in [near, already, far]:
		fx.game.add_child(e)
	var first := _ZapTarget.new()
	fx.game.add_child(first)
	fx._chain(first, 6, 3, {first.get_instance_id(): true, already.get_instance_id(): true}, null, false)
	check_eq(near.taken, 6, "jumps to the enemy nearby")
	check_eq(already.taken, 0, "skips what the swing already hit")
	check_eq(far.taken, 0, "doesn't reach far away")
	fx.free()


func test_torque_three_pickups_cut_the_cooldown() -> void:
	var fx := _fx_with_game()
	var player := _FakeMelee.new()
	player.equipment_cooldown = 1.0
	fx._st[player] = fx._new_state(player)
	fx.on_resource_collected(player)
	check_eq(player.equipment_cooldown, 1.0, "no Torque III, no change")
	player.class_mod_picks = {"torque": 3}
	fx.on_resource_collected(player)
	check_near(player.equipment_cooldown, 0.7, "0.3 s off per pickup")
	player.free()
	fx.game.free()
	fx.free()


func test_modded_shots_are_built_as_mod_shots_and_slugs_fold_the_volley() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	fx.set_physics_process(false)  # (the fake game has no waves to tick in)
	var player: Node = load("res://scenenodethings/player.tscn").instantiate()
	player.class_id = "brawler"
	fx.game.add_child(player)
	player.equip_gun("scrap_shotgun")
	fx.watch(player)
	var fired: Array[Node] = []
	player.shot_fired.connect(func(shot: Node) -> void: fired.append(shot))
	player._shoot(Vector2.RIGHT)
	var pellets: int = player.shot_pellets
	check(pellets > 1, "the shotgun fires several pellets")
	check(fired.all(func(s: Node) -> bool: return s.get_script() != ModShot),
		"no Class Mod: plain shots")
	fired.clear()
	player.class_mod_picks = {"choke": 3}
	for volley in 4:
		await get_tree().physics_frame  # (one volley a physics frame)
		player._shoot(Vector2.RIGHT)
	check_eq(fired.size(), pellets * 3 + 1, "three volleys of pellets, then one slug")
	check(fired.all(func(s: Node) -> bool: return s.get_script() == ModShot and s.fx == fx),
		"each shot was built as a ModShot, set up by the effects node")
	var slug: Node = fired[fired.size() - 1]
	check_eq(slug.damage, player.damage * pellets, "the slug hits as hard as every pellet")
	check_eq(slug.pierce_left, 99, "and goes through everything")
	var shots: Array = fx.game.get_children().filter(func(n: Node) -> bool: return n.get_script() == ModShot)
	check_eq(shots.size(), fired.size(), "the dropped pellets were never added")
	fx.game.free()
	fx.free()


func _fx_with_game() -> Node:
	var fx := ClassModFx.new()
	fx.game = Node2D.new()
	add_child(fx.game)
	return fx


func _pellet(volley: int, weight: int) -> Node:
	var shot := ModShot.new()
	shot.volley = volley
	shot.volley_size = 5
	shot.pellet_weight = weight
	shot.queue_free()
	return shot


## Just enough of a Player for Choke, Point Blank and Pump Action.
class _FakeShooter:
	extends Node2D
	var class_id := ""
	var class_mod_picks := {}
	var body := Node2D.new()
	var shot_pellets := 5
	var fire_interval := 0.9
	var cuts: Array[float] = []

	func muzzle_position(direction: Vector2) -> Vector2:
		return global_position + direction * 17.0

	func shorten_fire_cooldown(seconds: float) -> void:
		cuts.append(seconds)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			body.free()


class _FakeEnemy:
	extends Node2D
	var dead := false
	var slows := 0

	func is_dead() -> bool:
		return dead

	func apply_slow(_mult: float, _secs: float) -> void:
		slows += 1


## Just enough of a Player for ClassMod.offer and the Salvage tide hook.
class _FakePlayer:
	extends Node
	var class_id := ""
	var class_mod_picks := {}
	var harvested := 0
	var global_position := Vector2.ZERO

	func harvest(amount: int) -> void:
		harvested += amount


## Just enough of a Player for the Engineer's wrench mods.
class _FakeMelee:
	extends Node2D
	var class_id := "engineer"
	var class_mod_picks := {}
	var equipment_cooldown := 0.0
	var melee_damage := 10


## An enemy that counts the damage it takes (Linker).
class _ZapTarget:
	extends Node2D
	var taken := 0

	func _ready() -> void:
		add_to_group("enemies")

	func take_damage(amount: int, _source: Node, _knockback: Vector2) -> void:
		taken += amount
