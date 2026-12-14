extends "res://tests/test_case.gd"
## Class Mods shared by the arena and the Campaign (scripts/class_mods/).

const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const BraidTide := preload("res://scripts/braid/braid_tide.gd")
const ExplosionArt := preload("res://scripts/explosion_art.gd")
const Blast := preload("res://scripts/equipment/blast.gd")


func test_every_tree_deals_three_cards() -> void:
	for class_id in ClassMod.TREES:
		var player := _FakePlayer.new()
		player.class_id = class_id
		var cards := ClassMod.offer(player, RandomNumberGenerator.new())
		check_eq(cards.size(), ClassMod.OFFER_COUNT, "%s gets %d cards" % [class_id, ClassMod.OFFER_COUNT])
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
	fx._st[scavenger] = {}
	fx._st[squadmate] = {}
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
	tide.pickups_swallowed.connect(func(count: int) -> void: counts.append(count))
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
	var enemy := _FakeEnemy.new()
	enemy.dead = true
	add_child(enemy)
	var ev := ClassMod.mechanics(player)
	fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	check_eq(player.cuts, [0.45] as Array[float], "one kill cut (50% of 0.9 s) per volley")
	fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	fx._volley_hit(_pellet(1, 1), enemy, player, ev)
	check_eq(player.cuts, [0.45, INF] as Array[float], "the 4th pellet landed loads the next shot")
	enemy.free()
	player.free()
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
