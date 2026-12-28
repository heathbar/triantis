extends "res://tests/test_case.gd"
## Nobody leaves the map, whatever shoves them (scripts/player/map_guard.gd),
## and the pause menu's Reset Position (GameBase.reset_player). In real games:
## each test starts one, then does everything in a single frame of it.

const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")

const TEST_PATH := "user://test_map_guard.cfg"
## Half a player.
const HALF := 13.0

var _game: GameBase
var _real := {}


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)


func _exit_tree() -> void:
	_stop()
	release_test_profiles(TEST_PATH)


## Starts a game of `mode` with `count` players.
func _start(mode: String, count: int) -> void:
	_real = {"players": Global.players, "game_mode": Global.game_mode, "run_seed": Global.run_seed}
	var players: Array[Dictionary] = []
	for i in count:
		players.append({"slot": i, "device": 90 + i, "character": i, "skin": i, "name": "", "profile": "",
			"bot": false})
	Global.players = players
	Global.game_mode = mode
	Global.run_seed = 7
	_game = (load(Global.game_scene()) as PackedScene).instantiate()
	add_child(_game)
	await _settle()


## Starts a Campaign with two players at round `i` (its boss: SEGMENTS_PER_ACT)
## of act `a`.
func _start_round(a: int, i: int) -> void:
	await _start(Global.MODE_BRAID, 2)
	if i > 0 or a > 0:
		_game._build_act(a)
		_game.segment = i - 1
		_game._start_segment(_game._open_next_round() if i > 0 else 0)
		await _settle()


func _stop() -> void:
	if _game == null:
		return
	_game.free()
	_game = null
	get_tree().paused = false
	Global.players = _real["players"]
	Global.game_mode = _real["game_mode"]
	Global.run_seed = _real["run_seed"]


## Lets the physics take new walls in.
func _settle() -> void:
	for i in 2:
		await get_tree().physics_frame


func _player(i: int) -> Player:
	return _game.all_players[i]


func _knock_out(player: Player) -> void:
	player.health = 0
	player._die(player.global_position)


## What the guard does at the end of a frame.
func _keep(player: Player) -> void:
	_game.get_node("MapGuard").keep(player)


## The open floor of our lane `along` px into the first chapter.
func _spot(along: float) -> Vector2:
	var level: Node2D = _game.level
	return level.nearest_open(level.lane_point(0, level.segment_start(0) + along))


## Two open spots of the level with one block between them.
func _either_side_of_a_block() -> Array[Vector2]:
	for wall: Rect2 in _game.level.wall_rects():
		var left := Vector2(wall.position.x - HALF - 1.0, wall.get_center().y)
		var right := Vector2(wall.end.x + HALF + 1.0, wall.get_center().y)
		if left.distance_to(right) < 100.0 and _game.on_map(left) and _game.on_map(right):
			return [left, right]
	check(false, "a block with room on both sides to test with")
	return [Vector2.ZERO, Vector2.ZERO]


## Out in the void, past the lane's wall above `at`.
func _void_above(at: Vector2) -> Vector2:
	while _game.level.is_ground_at(at):
		at.y -= 8.0
	return at + Vector2(0, -12)


# --- Bosses -----------------------------------------------------------------------------

## Has a boss `shove` (player, which way) a player who's against each wall of
## its room in turn, into the wall at all sorts of slants. How many of those
## leave them outside the room, with these move_bounds, and with or without
## the guard.
func _shoved_out(shove: Callable, bounds: Rect2, guarded: bool) -> int:
	var player := _player(0)
	var room: Rect2 = _game.level.room
	var out := 0
	player.move_bounds = bounds
	for wall: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		for slant in range(-75, 76, 15):
			player.place_at(room.get_center() + wall * (room.size / 2.0 - Vector2.ONE * HALF))
			player.health = player.max_health
			shove.call(player, wall.rotated(deg_to_rad(slant)))
			if guarded:
				_keep(player)
			if not room.has_point(player.global_position):
				out += 1
	return out


func _check_shoves(shove: Callable) -> void:
	var room: Rect2 = _game.level.room
	var act: Rect2 = _game.level.bounds
	for player in _game.all_players:
		check_eq(player.move_bounds, room, "the room is all there is for a boss fight")
	check(_shoved_out(shove, act, false) > 0, "with nothing to stop it, they'd be out")
	check_eq(_shoved_out(shove, room, false), 0, "the room's bounds are enough alone")
	check_eq(_shoved_out(shove, act, true), 0, "and so is the guard")


func test_the_crusher_cant_throw_anyone_through_a_wall() -> void:
	await _start_round(2, BraidTuning.SEGMENTS_PER_ACT)
	var truck: Node2D = _game.boss
	_check_shoves(func(player: Player, way: Vector2) -> void:
		truck.heading = way.angle()
		truck.body.global_position = player.global_position - way * 20.0
		truck._throw_aside(player))
	_game._build_act(3)
	check_eq(_player(0).move_bounds, _game.level.bounds, "the next act: all of it again")
	_stop()


func test_the_mole_cant_throw_anyone_through_a_wall() -> void:
	await _start_round(0, BraidTuning.SEGMENTS_PER_ACT)
	var mole: Node2D = _game.boss
	_check_shoves(func(player: Player, way: Vector2) -> void:
		mole._erupted(player.global_position - way * 15.0, 0))
	_stop()


# --- The guard --------------------------------------------------------------------------

func test_a_shove_through_a_wall_ends_against_it() -> void:
	await _start_round(0, 0)
	var player := _player(0)
	var sides := _either_side_of_a_block()
	player.place_at(sides[0])
	_keep(player)
	check_eq(player.global_position, sides[0], "left alone where they stand")
	player.global_position = sides[1]
	_keep(player)
	check(_game.on_map(player.global_position), "not in the block")
	check(player.global_position.x < sides[0].x + HALF, "nor on its other side")
	# Out over the lane's own wall.
	player.place_at(sides[0])
	player.global_position = _void_above(sides[0])
	_keep(player)
	check(_game.on_map(player.global_position), "not out in the void")
	check(player.global_position.distance_to(sides[0]) < 400.0, "but still about where they were")
	_stop()


func test_being_put_somewhere_is_no_shove() -> void:
	await _start_round(0, 0)
	var player := _player(0)
	var sides := _either_side_of_a_block()
	player.place_at(sides[0])
	_keep(player)
	player.place_at(sides[1])
	_keep(player)
	check_eq(player.global_position, sides[1], "put past a wall on purpose")
	# Too far for a shove, whoever did it.
	var far := _spot(1500.0)
	check(far.distance_to(sides[1]) > 200.0, "a long way off")
	player.global_position = far
	_keep(player)
	check_eq(player.global_position, far, "a long jump onto open floor is all right")
	_stop()


func test_someone_down_is_kept_on_the_map_too() -> void:
	await _start_round(0, 0)
	var player := _player(0)
	var at := _spot(400.0)
	player.place_at(at)
	_knock_out(player)
	player.global_position = _void_above(at)
	_keep(player)
	check(player.is_dead(), "still down")
	check(_game.on_map(player.global_position), "somewhere they can be revived")
	check_eq(player._death_marker.global_position, player.global_position, "with the X on them")
	_stop()


func test_the_arenas_edge_holds_everyone() -> void:
	await _start(Global.MODE_STANDARD, 1)
	var player := _player(0)
	_knock_out(player)
	player.global_position = _game.grass_bounds.end + Vector2(300, 300)
	_keep(player)
	check(_game.grass_bounds.has_point(player.global_position), "back at the edge, down or not")
	check_eq(player._death_marker.global_position, player.global_position, "with the X on them")
	_stop()


func test_siege_lanes_that_grow_over_someone_let_them_out() -> void:
	await _start(Global.MODE_SIEGE, 1)
	var player := _player(0)
	var map: Node2D = _game.map
	var tried := 0
	for act in 3:
		var ground: Array[Vector2] = []
		for y in map.rows:
			for x in map.cols:
				if map.is_floor(Vector2i(x, y)):
					ground.append(map.cell_center(Vector2i(x, y)))
		_game._grow_lanes()
		check_eq(player.move_bounds, map.bounds(), "act %d: they can walk to the ends of it" % (act + 2))
		check(_game.camera.limit_left <= map.bounds().position.x
			and _game.camera.limit_right >= map.bounds().end.x, "and the camera can follow them")
		for at in ground:
			if map.is_floor_at(at):
				continue
			tried += 1
			player.place_at(at)
			_keep(player)
			check(map.is_floor_at(player.global_position), "%s: left in a wall or the void" % at)
	check(tried > 0, "ground that goes, to test with")
	_stop()


# --- Reset Position ---------------------------------------------------------------------

func test_reset_puts_you_beside_a_teammate() -> void:
	await _start_round(0, 0)
	var me := _player(0)
	var mate := _player(1)
	var by := _spot(900.0)
	mate.place_at(by)
	for lost: Vector2 in [_spot(300.0), _void_above(by)]:
		me.global_position = lost
		_game.reset_player(me)
		var gap := me.global_position.distance_to(by)
		check(_game.on_map(me.global_position), "on the map")
		check(gap >= GameBase.RESET_SPACE and gap <= GameBase.RESET_RINGS[-1] + 0.1,
			"beside them, not on them (%.0f px)" % gap)
		check_eq(mate.global_position, by, "who stays put")
		var at := me.global_position
		_keep(me)
		check_eq(me.global_position, at, "and it's not taken for a shove")
	_stop()


func test_reset_alone_is_our_lane_clear_of_the_tide() -> void:
	await _start_round(0, 0)
	var me := _player(0)
	_knock_out(_player(1))
	_game.tide.front = _game.level.segment_start(0) + 600.0
	for lost: Vector2 in [_spot(100.0), _spot(1200.0), _void_above(_spot(700.0))]:
		me.global_position = lost
		_game.reset_player(me)
		check(_game.on_map(me.global_position), "on the map")
		check(_game.level.progress(me.global_position) > _game.tide.front + GameBase.RESET_DANGER_GAP,
			"clear of the tide")
		check(_game.level.progress(me.global_position) < _game.level.gate_x(0), "in the same chapter")
	_stop()


func test_reset_isnt_a_way_to_be_revived() -> void:
	await _start_round(0, 0)
	var me := _player(0)
	var mate := _player(1)
	mate.place_at(_spot(1200.0))
	var fell := _spot(300.0)
	me.place_at(fell)
	_knock_out(me)
	_game.reset_player(me)
	check(me.is_dead(), "still down")
	check(me.global_position.distance_to(fell) < 50.0, "where they fell, not carried to a teammate")
	# Unless nobody could get to them there.
	me.global_position = _void_above(fell)
	_game.reset_player(me)
	check(me.global_position.distance_to(mate.global_position) < 150.0, "off the map: to the teammate")
	check_eq(me._death_marker.global_position, me.global_position, "with the X on them")
	_stop()


func test_reset_keeps_away_from_enemies() -> void:
	await _start(Global.MODE_STANDARD, 1)
	var me := _player(0)
	var middle: Vector2 = _game.grass_bounds.get_center()
	me.place_at(middle + Vector2(300, 200))
	_game.reset_player(me)
	check(me.global_position.distance_to(middle) < 1.0, "alone in the arena: the middle")
	var enemy: Enemy = _game.spawn_enemy_at(load("res://scenenodethings/enemies/brute.tscn"), middle)
	me.place_at(middle + Vector2(300, 200))
	_game.reset_player(me)
	check(me.global_position.distance_to(enemy.global_position)
		>= Deployable.half_extent(enemy) + GameBase.RESET_DANGER_GAP, "not on top of one")
	check(me.global_position.distance_to(middle) <= GameBase.RESET_RINGS[-1] + 0.1, "but near it")
	_stop()


func test_reset_lands_someone_whos_in_the_air() -> void:
	await _start(Global.MODE_SIEGE, 1)
	var me := _player(0)
	me.toss(me.global_position + Vector2(60, 0), 1.0, 60.0, 0.0)
	_game.reset_player(me)
	var at := me.global_position
	check(not me.is_tossed(), "not in the air any more")
	check(_game.map.is_floor_at(at) and at.distance_to(_game.PLAYER_START) < 150.0, "in Siege: by the crystal")
	_stop()
