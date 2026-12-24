extends RefCounted
## Where the Campaign's enemies come from (scripts/braid/braid_game.gd hands
## each scheduled group to spawn_group): behind the squad, through a door in
## the lane's wall (after it flashes), from a spawn vent ahead, out of the
## tide, or (boss fights) somewhere in the room, by BraidTuning's spawn
## shares; and how a group spreads out where it comes out.

const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const BraidModifiers := preload("res://scripts/braid/braid_modifiers.gd")
const BraidGame := preload("res://scripts/braid/braid_game.gd")

## Up to this far (px) off its spot, so no two enemies spawn exactly stacked.
const SPAWN_JITTER := 4.0
## A group comes out spread this far apart (px, roughly; see _group_spots).
const SPAWN_SPACING := 24.0
## The tide spawns enemies this far in front of itself.
const TIDE_SPAWN_AHEAD := 20.0

var game: BraidGame


func _init(game_node: BraidGame) -> void:
	game = game_node


## Where the group comes from: behind the squad, through a door in the
## lane's wall (after it flashes), or ahead / out of the tide (_spawn_point),
## by BraidTuning's spawn shares.
func spawn_group(group: WaveEnemyGroup, elite: bool, count: int) -> void:
	if not game.is_boss_round():
		var roll := randf()
		var behind_share := BraidModifiers.AMBUSH_BEHIND_SHARE if game._mod("ambush") \
			else BraidTuning.BEHIND_SPAWN_SHARE
		var door_share := BraidModifiers.AMBUSH_DOOR_SHARE if game._mod("ambush") \
			else BraidTuning.DOOR_SPAWN_SHARE
		if roll < behind_share:
			var behind := _behind_spawn_point()
			if behind != Vector2.INF:
				_emit_group(group, elite, count, behind)
				return
		elif roll < behind_share + door_share:
			var door := _pick_door()
			if door:
				var rows := ceili(float(count) / BraidTuning.DOOR_ROW)
				door.open(game._door_warning(), (rows - 1) * BraidTuning.DOOR_ROW_TIME)
				if game.link:
					game.link.send_door(door, game._door_warning(), (rows - 1) * BraidTuning.DOOR_ROW_TIME)
				var seg := game.round_index()
				# The points, not the door: the level (and its doors) may be
				# gone by then (a new act).
				var exit: Vector2 = door.exit_point()
				var across: Vector2 = door.across()
				for row in rows:
					var n := mini(BraidTuning.DOOR_ROW, count - row * BraidTuning.DOOR_ROW)
					var delay := game._door_warning() + row * BraidTuning.DOOR_ROW_TIME
					# (Checking the game's still there: this lambda is ours, not
					# the game's, so leaving the game doesn't cut it off.)
					game.get_tree().create_timer(delay, false).timeout.connect(func() -> void:
						if is_instance_valid(game) and game.is_wave_running() and not game.squad_out \
								and game.round_index() == seg:
							_emit_from_door(group, elite, n, exit, across))
				return
	_emit_group(group, elite, count, _spawn_point())


## A group comes out at `at`, spread round it (_group_spots).
func _emit_group(group: WaveEnemyGroup, elite: bool, count: int, at: Vector2) -> void:
	for p in _group_spots(at, count):
		_add_group_enemy(group, elite, p)


## One row of a group coming through a door: side by side right in front of
## the doorway (`exit`, `across` it), fading up out of the dark.
func _emit_from_door(group: WaveEnemyGroup, elite: bool, count: int, exit: Vector2,
		across: Vector2) -> void:
	var gap := BraidTuning.DOOR_WIDTH / (count + 1)
	for i in count:
		var p := exit + across * (gap * (i + 1) - BraidTuning.DOOR_WIDTH / 2.0)
		p += across * randf_range(-1.0, 1.0)
		_emerge(_add_group_enemy(group, elite, p))


func _add_group_enemy(group: WaveEnemyGroup, elite: bool, at: Vector2) -> Node2D:
	return game._add_enemy(group.enemy_scene, at,
		game.segment_wave.enemy_health_multiplier * group.health_multiplier * game._enemy_health_mult(),
		game.segment_wave.enemy_speed_multiplier * group.speed_multiplier, elite)


## Fades `enemy` up from black (its alpha kept: Braid fades enemies). A
## slow tint it picks up in those few frames is lost.
func _emerge(enemy: Node2D) -> void:
	var tween := enemy.create_tween()
	tween.tween_method(func(v: float) -> void:
		enemy.modulate = Color(v, v, v, enemy.modulate.a),
		0.0, 1.0, BraidTuning.DOOR_EMERGE_TIME)


## Where a group of `count` coming out at `at` stands: spread round it about
## SPAWN_SPACING apart (a sunflower pattern), on open floor in the same lane,
## clear of walls where there's room. Bodies that start piled on each other
## are pushed apart by the physics hard enough to fly off across the screen,
## or (beside a vent or door) right through the lane's wall. Each spot is
## jittered a little: never two enemies exactly stacked (another group may
## come out of this vent too).
func _group_spots(at: Vector2, count: int) -> Array[Vector2]:
	var grid := game.level.grid
	var step := SPAWN_SPACING / sqrt(PI)
	var turn := randf() * TAU
	var spots: Array[Vector2] = []
	var taken := {}
	# Roomy floor first, then any open floor.
	for need in [2, 1]:
		for k in count * 8:
			if spots.size() >= count:
				return spots
			if taken.has(k):
				continue
			var p := at + Vector2.from_angle(turn + k * 2.39996) * step * sqrt(float(k))
			if grid.clearance(grid.cell_of(p)) >= need and game.level.same_lane(p, at):
				taken[k] = true
				spots.append(p + Vector2.from_angle(randf() * TAU) * randf_range(1.0, SPAWN_JITTER))
	# No room at all: on the spot (_confine keeps them out of the walls).
	while spots.size() < count:
		spots.append(at + Vector2.from_angle(randf() * TAU) * randf_range(1.0, SPAWN_JITTER))
	return spots


## A spawn vent serving our lane ahead of the squad, just off screen (most of
## the time), or the tide's front in our lane.
func _spawn_point() -> Vector2:
	if game.is_boss_round():
		return _room_spawn_point()
	var lane := game.my_lane()
	# The tide only spits enemies out while it's off screen behind us (never
	# on top of the squad, as at a segment's start).
	# (Nor while it's still behind the segment's start: that's the last
	# checkpoint's shop.)
	var tide_hidden := not _tide_on_screen() and _tide_spawn_x() >= game.level.segment_start(game.segment)
	if tide_hidden and randf() < BraidTuning.TIDE_SPAWN_SHARE:
		return _tide_spawn_point()
	var limit := game.level.gate_x(game.segment) - BraidTuning.SPAWN_GATE_MARGIN
	var ahead := game._view_edge(1) + BraidTuning.SPAWN_SCREEN_MARGIN
	var seen := game.view_rect().grow(BraidTuning.SPAWN_SCREEN_MARGIN)
	var vents := game.level.vents_between(lane, ahead, minf(game._squad_s() + BraidTuning.SPAWN_AHEAD_MAX, limit)).filter(
		func(v: Vector2) -> bool: return not seen.has_point(v))
	if not vents.is_empty():
		return vents.pick_random()
	if tide_hidden:
		return _tide_spawn_point()
	# No vent in reach: just off screen ahead, in our lane there (not past
	# the checkpoint).
	for i in 12:
		var at_x := ahead + i * BraidTuning.FLOW_CELL
		if at_x > limit:
			break
		var p := game.level.random_open_point_at(game.level.lane_at(game.act_lane(), at_x), at_x)
		if p != Vector2.INF and not seen.has_point(p):
			return p
	# The checkpoint's on screen (we're nearly there): from behind instead,
	# not popping up in front of its shop.
	var behind := _behind_spawn_point()
	return behind if behind != Vector2.INF else _tide_spawn_point()


## True if any of the tide's front (or just ahead of it, where it spits
## enemies out) is on screen (or nearly).
func _tide_on_screen() -> bool:
	var seen := game.view_rect().grow(BraidTuning.SPAWN_SCREEN_MARGIN)
	var wall := BraidTuning.OUTER_WALL
	for s in [game.tide.front, game.tide.front + TIDE_SPAWN_AHEAD + BraidTuning.FLOW_CELL]:
		var lane := game.level.lane_at(game.act_lane(), s)
		for v in [wall, BraidTuning.BAND_HEIGHT / 2.0, BraidTuning.BAND_HEIGHT - wall]:
			if seen.has_point(game.level.point_at(lane, s, v)):
				return true
	return false


## Just off the screen behind the squad in our lane, between the tide and the
## squad (Vector2.INF if there's no room: the tide is too close, or the
## segment's start is on screen).
func _behind_spawn_point() -> Vector2:
	var hi := game._view_edge(-1) - BraidTuning.SPAWN_SCREEN_MARGIN
	var lo := maxf(game.tide.front + TIDE_SPAWN_AHEAD + BraidTuning.FLOW_CELL * 2.0,
		game.level.segment_start(game.segment) + BraidTuning.FLOW_CELL * 2.0)
	lo = maxf(lo, hi - BraidTuning.BEHIND_SPAWN_DEPTH)
	if hi <= lo:
		return Vector2.INF
	var seen := game.view_rect().grow(BraidTuning.SPAWN_SCREEN_MARGIN)
	for i in 8:
		var at_x := randf_range(lo, hi)
		var p := game.level.random_open_point_at(game.level.lane_at(game.act_lane(), at_x), at_x)
		# (Round a corner an earlier stretch can be on screen.)
		if p != Vector2.INF and not seen.has_point(p):
			return p
	return Vector2.INF


## A door into our lane that's on screen or just ahead, not too close to any
## of our lane squad's players, and not already opening (null if none).
func _pick_door() -> Node:
	# (Counting how far the tide comes on while the door flashes.)
	var from_x := maxf(game._view_edge(-1), game.tide.front + BraidTuning.DOOR_TIDE_MARGIN
		+ game.level.tide_speed_at(game.tide.front) * game._door_warning())
	var to_x := minf(game._view_edge(1) + BraidTuning.DOOR_AHEAD,
		game.level.gate_x(game.segment) - BraidTuning.SPAWN_GATE_MARGIN)
	var min_d := BraidTuning.DOOR_MIN_PLAYER_DISTANCE
	var people: Array = []
	for player: Node2D in game.all_players:
		people.append(player.global_position)
	if game.link:
		for mate: Node2D in game.link.teammates():
			people.append(mate.global_position)
	var choices: Array[Node] = []
	for lane in [game.level.lane_at(game.act_lane(), from_x), game.level.lane_at(game.act_lane(), to_x)]:
		for door: Node2D in game.level.doors_between(lane, from_x, to_x):
			if door in choices or door.is_busy() or game.level.lane_at(game.act_lane(), door.s) != door.lane:
				continue
			var near := false
			for at: Vector2 in people:
				if at.distance_squared_to(door.exit_point()) < min_d * min_d:
					near = true
					break
			if not near:
				choices.append(door)
	return choices.pick_random() if not choices.is_empty() else null


## Boss fights: somewhere in the room past the mouths that's off screen
## (anywhere in it, if it's all on screen).
func _room_spawn_point() -> Vector2:
	var area: Rect2 = game.level.arena.grow(-BraidTuning.FLOW_CELL * 2.0)
	var view := game.view_rect().grow(BraidTuning.SPAWN_SCREEN_MARGIN)
	var p := Vector2.INF
	var allowed := Vector2.INF
	for i in 32:
		p = game.level.nearest_open(Vector2(randf_range(area.position.x, area.end.x),
			randf_range(area.position.y, area.end.y)))
		# (Somewhere the boss allows: not in the Great Mole's fire.)
		if is_instance_valid(game.boss) and not game.boss.spawn_ok(p):
			continue
		if not view.has_point(p):
			return p
		allowed = p
	if allowed != Vector2.INF:
		return allowed
	return game.boss.spawn_fallback(p) if is_instance_valid(game.boss) else p


## Just ahead of the tide, in whichever lane our squad was in there (before a
## junction it may not be the one we're in now).
func _tide_spawn_point() -> Vector2:
	var x := maxf(_tide_spawn_x(), game.level.segment_start(game.segment) + BraidTuning.FLOW_CELL)
	for i in 12:
		var at_x := x + i * BraidTuning.FLOW_CELL
		var p := game.level.random_open_point_at(game.level.lane_at(game.act_lane(), at_x), at_x)
		if p != Vector2.INF:
			return p
	return game.level.lane_point(game.level.lane_at(game.act_lane(), x), x)


## Progress just ahead of the tide, where it spits enemies out.
func _tide_spawn_x() -> float:
	return maxf(game.tide.front + TIDE_SPAWN_AHEAD, 8.0)
