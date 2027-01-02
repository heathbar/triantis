extends "res://tests/test_case.gd"

const Mole := preload("res://game/bosses/mole.gd")
const MoleFire := preload("res://game/bosses/mole_fire.gd")
const Boss := preload("res://game/bosses/boss.gd")

## The arena's grid (640x360 at 16 px).
const COLS := 40
const ROWS := 23


func test_fire_is_the_same_on_every_copy() -> void:
	var a := MoleFire.burn_order(COLS, ROWS, 1234)
	var b := MoleFire.burn_order(COLS, ROWS, 1234)
	check(a == b, "same seed, same fire")
	check(a != MoleFire.burn_order(COLS, ROWS, 99), "another run's fire differs")


func _flood(order: PackedFloat32Array, level: float, from: Array[int], burnt: bool) -> int:
	var seen := {}
	var queue: Array[int] = []
	for c in from:
		if (order[c] < level) == burnt and not seen.has(c):
			seen[c] = true
			queue.append(c)
	while not queue.is_empty():
		var c: int = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var x: int = c % COLS + d.x
			@warning_ignore("integer_division")
			var y: int = c / COLS + d.y
			if x < 0 or y < 0 or x >= COLS or y >= ROWS:
				continue
			var o := y * COLS + x
			if not seen.has(o) and (order[o] < level) == burnt:
				seen[o] = true
				queue.append(o)
	return seen.size()


func test_fire_comes_in_from_the_edge_and_leaves_one_lopsided_patch() -> void:
	var edge: Array[int] = []
	for y in ROWS:
		for x in COLS:
			if x == 0 or y == 0 or x == COLS - 1 or y == ROWS - 1:
				edge.append(y * COLS + x)
	var off_middle := 0
	for seed in 8:
		var order := MoleFire.burn_order(COLS, ROWS, seed)
		var n := order.size()
		for level in [MoleFire.START_COVER, MoleFire.HALF_COVER, MoleFire.END_COVER]:
			var burnt := 0
			var first_grass := -1
			for i in n:
				if order[i] < level:
					burnt += 1
				elif first_grass < 0:
					first_grass = i
			check(absf(float(burnt) / n - level) < 0.01, "burnt share is the level")
			check_eq(_flood(order, level, edge, true), burnt, "all the fire joins up with the edge")
			var grass: Array[int] = [first_grass]
			check_eq(_flood(order, level, grass, false), n - burnt, "the grass left is in one piece")
		var mid := Vector2.ZERO
		var count := 0
		for i in n:
			if order[i] >= 0.8:
				mid += Vector2(i % COLS, int(i / float(COLS)))
				count += 1
		mid /= count
		if mid.distance_to(Vector2(COLS, ROWS) / 2.0) > 3.0:
			off_middle += 1
	check(off_middle >= 5, "the last grass is off to one side most runs (%d/8)" % off_middle)


func test_fire_goes_with_the_moles_health_not_time() -> void:
	check_near(MoleFire.cover_for(0.0), MoleFire.START_COVER, "stage two starts")
	check_near(MoleFire.cover_for(0.5), MoleFire.HALF_COVER, "a quarter health left")
	check_near(MoleFire.cover_for(1.0), MoleFire.END_COVER, "dead")
	var fire := MoleFire.new()
	fire.setup(Rect2(0, 0, 640, 360), 7)
	fire.start(0.0)
	fire.now = 500.0
	check_near(fire.burning_share(), 0.0, "time alone burns nothing")
	fire.advance(0.5, 1.0)
	check_near(fire.level, MoleFire.LEVEL_RATE, "it creeps towards the level")
	for i in 100:
		fire.advance(0.5, 0.5)
	check_near(fire.level, 0.5, "and gets there")
	fire.advance(0.2, 1.0)
	check_near(fire.level, 0.5, "never back")
	check(absf(fire.burning_share() - 0.5) < 0.01, "half burnt")
	fire.free()


func test_the_fire_slides_and_never_jumps() -> void:
	var fire := MoleFire.new()
	fire.setup(Rect2(0, 0, 640, 360), 7)
	fire.start(0.0)
	fire.level = 0.5  # As if the Mole lost half its health in one blow.
	var was := {}
	var jumps := 0
	for step in 80:
		fire.advance(0.5, 0.3)
		var alight := {}
		for y in 45:
			for x in 80:
				if not fire.burning_at(Vector2(x, y) * 8.0 + Vector2(4, 4)):
					continue
				alight[Vector2i(x, y)] = true
				if was.has(Vector2i(x, y)) or mini(mini(x, 79 - x), mini(y, 44 - y)) < 2:
					continue
				var near := false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						near = near or was.has(Vector2i(x + dx, y + dy))
				jumps += int(not near)
		was = alight
	check_eq(jumps, 0, "ground only catches from fire beside it")
	check(absf(fire.burning_share() - 0.5) < 0.01, "and it all gets there")
	fire.free()


func test_the_mole_is_kept_out_of_the_fire() -> void:
	var fire := MoleFire.new()
	var rect := Rect2(0, 0, 640, 360)
	fire.setup(rect, 3)
	fire.start(0.0)
	fire.level = 0.7
	var inner := rect.grow(-40.0)
	for k in 30:
		var a := Vector2(randf_range(40, 600), randf_range(40, 320))
		var b := Vector2(randf_range(40, 600), randf_range(40, 320))
		var from := fire.nearest_clear(a, inner)
		var to := fire.nearest_clear(b, inner)
		check(fire.clear_at(from) and fire.clear_at(to), "nearest_clear is clear")
		var here := from
		for p in fire.path_clear(from, to):
			check(fire._line_clear(here, p), "each leg of the way stays clear")
			here = p
		check(here.distance_to(to) < 1.0, "and gets there")
	fire.free()


func test_the_floor_beyond_the_fire_is_burning_ash() -> void:
	var fire := MoleFire.new()
	fire.setup(Rect2(100, 0, 640, 360), 7)
	var floor_rects: Array[Rect2] = [Rect2(0, 0, 150, 360), Rect2(100, -60, 640, 60)]
	fire.set_outside(floor_rects)
	for r in fire.outside:
		check(not r.intersects(Rect2(100, 0, 640, 360)), "the grid is cut out of it")
	var mouth := Vector2(50, 180)
	check(not fire.burning_at(mouth), "not before the fire starts")
	fire.start(0.0)
	fire.now = MoleFire.CATCH_TIME - 0.1
	check(not fire.burning_at(mouth), "nor while it's only catching")
	fire.now = MoleFire.CATCH_TIME
	check(fire.burning_at(mouth) and fire.burning_at(Vector2(300, -30)), "burning once it has")
	check(not fire.burning_at(Vector2(50, 400)), "off the floor isn't")
	check(not fire.clear_at(mouth), "the Mole can't go there")
	fire.put_out(2.0)
	check(not fire.burning_at(mouth), "out with the rest")
	fire.free()


func test_earth_puts_it_out_for_a_while() -> void:
	var fire := MoleFire.new()
	fire.setup(Rect2(0, 0, 640, 360), 7)
	fire.start(0.0)
	fire.now = 10.0
	fire.level = 0.6
	fire.advance(0.6, 40.0)
	var spot := Vector2.INF
	for y in range(8, 360, 16):
		for x in range(8, 640, 16):
			if fire.burning_at(Vector2(x, y)):
				spot = Vector2(x, y)
				break
		if spot != Vector2.INF:
			break
	check(spot != Vector2.INF, "something's burning")
	fire.douse(spot, 30.0)
	check(not fire.burning_at(spot), "smothered")
	fire.now += MoleFire.DOUSE_TIME + MoleFire.DOUSE_EDGE_LAG + 0.1
	fire.advance(0.6, MoleFire.CATCH_TIME * 0.4)
	check(not fire.burning_at(spot), "it doesn't come back all at once")
	fire.advance(0.6, 20.0)
	check(fire.burning_at(spot), "but creeps back")
	fire.put_out(fire.now)
	check(not fire.burning_at(spot), "out once the Mole's dead")
	fire.free()


func test_pinecones_light_little_fires_once_it_has_started() -> void:
	var fire := MoleFire.new()
	fire.setup(Rect2(0, 0, 640, 360), 7)
	var mid := Vector2(320, 180)
	fire.light_spot(mid)
	check(not fire.burning_at(mid), "no fire before stage two")
	fire.start(0.0)
	fire.now = 1.0
	fire.light_spot(mid)
	check(fire.burning_at(mid), "a pinecone fire in the middle")
	fire._rebuild_ground()
	fire.now += MoleFire.SPOT_TIME + 0.1
	check(not fire.burning_at(mid), "and it burns out")
	fire._rebuild_ground()
	check(not fire._scorched_mesh.is_empty(), "leaving a black patch")
	check(fire._burning_mesh.is_empty(), "with nothing alight")
	fire.free()


func test_it_is_a_boss_in_wave_five() -> void:
	check(Boss.exists("mole"), "registered")
	var wave: Resource = load("res://balance/waves/wave_05.tres")
	check_eq(wave.boss_id, "mole", "wave 5's boss")


func test_only_hurt_while_up_and_stage_two_starts_at_half() -> void:
	var mole: Node = Mole.new()
	mole.max_hp = 1000
	mole.hp = 1000
	mole.mode = Mole.Mode.BURROW
	mole.apply_damage(0, 100, 0)
	check_eq(mole.hp, 1000, "underground: no damage")
	mole.mode = Mole.Mode.UP
	mole.up_at = 0.0
	mole.elapsed = 1.0
	check(mole.vulnerable(), "up and dazed: can be hit")
	mole.apply_damage(0, 100, 0)
	check_eq(mole.hp, 900, "up: damage")
	mole.apply_damage(0, 800, 0)
	check_eq(mole.hp, 500, "damage stops at the stage-two mark")
	check(mole.phase2, "stage two")
	check_near(mole.fire_at, 1.0, "the fire starts")
	check_eq(mole.mode, Mole.Mode.DIG, "it dives")
	mole.mode = Mole.Mode.UP
	mole.apply_damage(0, 100, 0)
	check_eq(mole.hp, 500, "can't be hurt during the dive")
	mole.elapsed = 10.0
	mole.apply_damage(0, 600, 0)
	check_eq(mole.hp, 0, "then it can")
	check(mole.is_defeated(), "and dies")
	mole.free()


class _ArenaGame extends Node2D:
	var squads_game := false
	var link = null
	var grass_bounds := Rect2(0, 0, 640, 360)


func test_it_tunnels_away_from_anyone_close_when_it_goes_under() -> void:
	var game := _ArenaGame.new()
	var mole: Node = Mole.new()
	mole.game = game
	mole.fire = MoleFire.new()
	mole.fire.setup(game.grass_bounds, 1)
	mole.pos = Vector2(320, 180)
	mole._positions = {0: [Vector2(360, 180), 0.0, 100.0]}
	var fled := 0
	for i in 200:
		mole._start_burrow()
		if not mole._fleeing:
			continue
		fled += 1
		check(mole._flee_goal.distance_to(Vector2(360, 180)) >= Mole.FLEE_RANGE,
			"to somewhere clear of them (%s)" % mole._flee_goal)
		check(mole.arena().has_point(mole._flee_goal), "inside the arena")
	check(fled > 60 and fled < 140, "a player 40 px away: it runs about half the time (%d/200)" % fled)
	mole._positions = {0: [Vector2(320 + Mole.FLEE_RANGE + 20.0, 180), 0.0, 100.0]}
	for i in 20:
		mole._start_burrow()
		check(not mole._fleeing, "just past FLEE_RANGE: it never runs")
	mole._positions = {0: [Vector2(600, 330), 0.0, 100.0]}
	mole.pos = Vector2(60, 40)
	mole._start_burrow()
	check(not mole._fleeing, "nobody near: it goes after them")
	check_eq(mole.target, 0, "its target")
	mole.fire.free()
	mole.free()
	game.free()
