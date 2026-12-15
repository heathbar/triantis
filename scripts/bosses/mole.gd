extends Boss
## The Great Mole (boss of wave 5, Campaign act 1): a huge mole that tunnels
## under the meadow. Built 2026-12-12 to replace the Fruit Bowl here (which
## stays in the game for Boss Test).
##
## Underground it can't be hurt; all that shows is a mound of earth heaving
## along over it, leaving a trail of crumbs. It burrows at TRAVEL_SPEED
## towards a player, slowing to TRACK_SPEED (scaled to suit that player's
## pace, as the Crusher's charges are) once it's within TRACK_RANGE. When it
## reaches them, or has tracked them for TRACK_TIME (or burrowed for
## BURROW_MAX in all), it stops and the ground rumbles and cracks for
## RUMBLE_TIME. But if anyone is within FLEE_RANGE when it goes under, it
## may (FLEE_CHANCE) tunnel away instead, to a spot clear of everyone, and comes up there after
## the same rumble: then it bursts up, costing anyone within ERUPT_RADIUS
## ERUPT_DAMAGE and throwing them out of the way, and flinging out CLODS
## lumps of earth (a few aimed at players nearby) that land after a moment,
## marked on the ground, each costing CLOD_DAMAGE where it lands.
##
## Up, it sits dazed in its hole for DAZE_TIME: this is when to hit it (it
## doesn't hurt to touch, so melee can get stuck in). Then it digs back down,
## leaving the hole behind. Squirrels (Grenadiers) live in its tunnels: each
## time it bursts up there's a SQUIRREL_CHANCE that one scrambles out of the
## hole (no more than MAX_SQUIRRELS of them about at once).
##
## Stage two (PHASE_MARK of its health; damage stops there): it dives at
## once, and the meadow catches fire round the edges, creeping inwards
## unevenly as its health falls, to a small patch of grass off to one side
## as it dies (scripts/bosses/mole_fire.gd). It never tunnels or comes up
## where the fire has reached (asked 2026-12-13): it steers round burnt
## ground, and if what it's after is in the fire it goes to the nearest
## grass instead. Earth puts it out: every eruption
## and clod smothers the fire round where it lands for a while, so luring the
## Mole into the flames wins ground back. From then on its dazes are shorter
## (PHASE2_DAZE), it burrows faster (PHASE2_SPEED), the squirrels' pinecones
## light little fires where they land,
## and every DOUBLE_EVERY-th time it surfaces it only pops up briefly
## (SHORT_DAZE) before diving straight for someone else (a quick burrow with
## a short rumble, QUICK_RUMBLE).
##
## Enraged (ENRAGE_AT): shorter rumbles, faster burrowing, more clods, and
## the shared rampage (scripts/bosses/boss_rampage.gd).
##
## Freeze Ray: slows its burrowing (at boss strength).
##
## Squads game: it tunnels through the arena all present squads' maps make
## up, going after the squad it went after least recently, as the Crusher
## does, so it can only be hit on whichever map it comes up on. The host
## moves it; eruptions and clods are hazards that every copy plays out
## (each hurts its own players, smothers its own copy of the fire and lets
## out its own squirrels if the hole is on its map). The fire's spread is
## worked out from the run's seed, so it burns alike everywhere.
##
## Art: assets/meadow/boss/mole-* (pixel-art/meadow/mole_hd.py): rise-a..e
## (bursting up; played backwards it digs down), daze-a..d (the dazed sway),
## hole, mound-a..c, clod-a/b. Every mole frame is drawn with HOLE_AT on the
## middle of its hole.

const MoleFire := preload("res://scripts/bosses/mole_fire.gd")
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const TargetMarker := preload("res://scripts/target_marker.gd")
const ExplosionArt := preload("res://scripts/explosion_art.gd")
const ActThemeArt := preload("res://scripts/act_theme.gd")
const SQUIRREL := preload("res://scenenodethings/enemies/grenadier.tscn")

const DEFAULT_HEALTH := 1680
const ENRAGE_AT := 240.0

## Its body while it's up: a circle BODY_RADIUS round BODY_OFFSET from the
## middle of its hole (the mole sits up out of the hole, above it on screen).
const BODY_OFFSET := Vector2(0, -20)
const BODY_RADIUS := 20.0
## Its holes stay this far inside the arena's edges.
const ARENA_INSET := 40.0
## Seconds before it first moves (it starts under the middle of the arena).
const FIRST_MOVE := 1.5
## Burrowing round burnt ground: how often it works out its way again
## (seconds).
const PATH_EVERY := 0.2

## Burrowing (px a second): fast while it's far from its target, slow once
## it's close (that's scaled to the target's speed over PACE_SPEED, clamped
## to PACE_MIN..PACE_MAX).
const TRAVEL_SPEED := 210.0
const TRACK_SPEED := 92.0
const TRACK_RANGE := 140.0
const TRACK_TIME := 2.2
const PHASE2_TRACK_TIME := 1.8
const BURROW_MAX := 8.0
## If a player is this close when it goes under, FLEE_CHANCE of the time it
## tunnels away to a spot at least this far from everyone (the farthest it
## can find if there's none), picked from FLEE_TRIES random spots; the rest
## of the time it goes after someone as usual (asked 2026-12-12; 250 px every
## time made it run off all fight, so 125 px half the time from 2026-12-13).
const FLEE_RANGE := 125.0
const FLEE_CHANCE := 0.5
const FLEE_TRIES := 24
## It comes up as soon as it's this close under its target.
const ARRIVE := 6.0
const PACE_SPEED := 100.0
const PACE_MIN := 0.7
const PACE_MAX := 1.3
const PHASE2_SPEED := 1.2
const ENRAGED_SPEED := 1.35

## The warning before it bursts up (seconds).
const RUMBLE_TIME := 1.0
const PHASE2_RUMBLE := 0.85
const ENRAGED_RUMBLE := 0.65
const QUICK_RUMBLE := 0.7

## Bursting up.
const ERUPT_RADIUS := 30.0
const ERUPT_DAMAGE := 2
## Players caught are thrown out to this far past the edge of the burst.
const ERUPT_THROW := 10.0
## It smothers the fire this far round its hole.
const DOUSE_RADIUS := 60.0

## Clods: how many, how far they fly (px), how many of them are aimed at
## players within CLOD_AIM_RANGE, how long they're in the air, how big a
## thump and how much it costs, how high they arc, and how much fire each
## smothers.
const CLODS := 5
const PHASE2_CLODS := 7
const ENRAGED_CLODS := 9
const CLOD_MIN := 50.0
const CLOD_MAX := 150.0
const CLOD_AIMED := 2
const CLOD_AIM_RANGE := 170.0
const CLOD_AIM_SPREAD := 14.0
const CLOD_FLIGHT_MIN := 0.9
const CLOD_FLIGHT_MAX := 1.3
const CLOD_RADIUS := 12.0
const CLOD_DAMAGE := 1
const CLOD_HEIGHT := 34.0
const CLOD_DOUSE := 18.0
## How long a landed clod's puff of dust shows.
const CLOD_PUFF := 0.35

## Up: the rise (frames played over RISE_TIME), then dazed; then the dig down.
const RISE_TIME := 0.4
const DAZE_TIME := 3.6
const PHASE2_DAZE := 2.9
const SHORT_DAZE := 1.1
const DIG_TIME := 0.45
const DAZE_FRAME_TIME := 0.22

## Stage two: at this share of its health, after a dive of PHASE_DIVE
## seconds; every DOUBLE_EVERY-th time up is a short one and a quick burrow.
const PHASE_MARK := 0.5
const PHASE_DIVE := 2.5
const DOUBLE_EVERY := 3

## Enemies in the fire (touching it, within ENEMY_TOUCH px, or out in the
## burnt ground behind it) catch fire: ENEMY_BURN_SHARE of their health a
## second, burning on for ENEMY_BURN_SECS after they're out of it; checked
## every ENEMY_BURN_EVERY seconds (asked 2026-12-13). Ours only: each squad
## burns its own (mirrors are other squads' enemies).
const ENEMY_TOUCH := 6.0
const ENEMY_BURN_SHARE := 0.25
const ENEMY_BURN_SECS := 2.0
const ENEMY_BURN_EVERY := 0.25

## The chance a squirrel comes out of the hole when it bursts up (the host
## rolls, so every squad gets one or none alike; was one every time, two in
## stage two, until 2026-12-12), and the most of ours about at once.
const SQUIRREL_CHANCE := 0.25
const MAX_SQUIRRELS := 3

## Holes left behind (the oldest goes past this), and the crumb trail.
const MAX_HOLES := 10
const TRAIL_STEP := 5.0
const TRAIL_FADE := 2.2
const MAX_TRAIL := 160
const MOUND_FRAME_TIME := 0.12

const RISE_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/boss/mole-rise-1a.png"),
	preload("res://assets/meadow/boss/mole-rise-1b.png"),
	preload("res://assets/meadow/boss/mole-rise-1c.png"),
	preload("res://assets/meadow/boss/mole-rise-1d.png"),
	preload("res://assets/meadow/boss/mole-rise-1e.png"),
]
const DAZE_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/boss/mole-daze-1a.png"),
	preload("res://assets/meadow/boss/mole-daze-1b.png"),
	preload("res://assets/meadow/boss/mole-daze-1c.png"),
	preload("res://assets/meadow/boss/mole-daze-1d.png"),
]
const MOUND_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/boss/mole-mound-1a.png"),
	preload("res://assets/meadow/boss/mole-mound-1b.png"),
	preload("res://assets/meadow/boss/mole-mound-1c.png"),
]
const CLOD_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/boss/mole-clod-1a.png"),
	preload("res://assets/meadow/boss/mole-clod-1b.png"),
]
## Dead: X'd-out eyes, then (after DEAD_GAPE seconds) its mouth drops open
## (asked 2026-12-13).
const DEAD_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/boss/mole-dead-1a.png"),
	preload("res://assets/meadow/boss/mole-dead-1b.png"),
]
const DEAD_GAPE := 0.35
const HOLE := preload("res://assets/meadow/boss/mole-hole-1.png")
## Where the middle of the hole is in the mole frames, and in the hole art.
const HOLE_AT := Vector2(36, 50)
const HOLE_ART_AT := Vector2(25, 15)
const SOIL := Color(0.4, 0.27, 0.15)
const SOIL_LIGHT := Color(0.62, 0.45, 0.27)
const CRACK := Color(0.12, 0.08, 0.05)
## The ring round where it's about to burst up.
const WARN := Color(1.0, 0.78, 0.42)
const STAR := Color(1.0, 0.9, 0.4)
const FLASH_TINT := Color(1.0, 0.5, 0.45)

enum Mode { WAIT, BURROW, RUMBLE, UP, DIG }

var body: BossBody
var hp := 1
var max_hp := 1
var mode := Mode.WAIT
## When the current mode ends (wave seconds; not burrowing).
var mode_end := FIRST_MOVE
## Where it is (the middle of its hole, or the mound; our coordinates).
var pos := Vector2.ZERO
## When it last burst up and last started digging down (wave seconds),
## whether this time up is a short one, and how long its current rumble is.
var up_at := -1.0
var dig_at := -1.0
var short_up := false
var rumble_len := RUMBLE_TIME
## Stage two: reached the mark (it's diving), and when the fire started.
var phase2 := false
var fire_at := -1.0
## The fire.
var fire: MoleFire
## Speed multiplier from slows (host's), and how long it has left.
var slow_mult := 1.0
var _slow_left := 0.0
## Holes it's left (our coordinates), oldest first.
var holes: Array[Vector2] = []
## Crumbs: [position, when].
var _trail: Array = []
var _since_crumb := 0.0

## Host: player key -> [shared position, when heard, move speed].
var _positions := {}
var _squad_last := {}
var _player_last := {}
var target := -1
var pace := 1.0
var _burrow_time := 0.0
var _track_time := 0.0
## Host: this burrow is running away (to _flee_goal), not after anyone.
var _fleeing := false
var _flee_goal := Vector2.ZERO
## Host: its way round the fire (points to head for in turn), and when it
## next works it out again.
var _path := PackedVector2Array()
var _path_in := 0.0
## Host: the next burrow is a quick one (straight at someone, short rumble).
var _quick := false
## Host: times up left before a short one (stage two).
var _ups_to_double := DOUBLE_EVERY

## Not the host: where the host last said it was.
var _host_pos := Vector2.ZERO
var _host_at := -1.0
## Our squirrels out of its holes (weak references).
var _squirrels: Array = []
var _pending_slow := []
var _enemy_burn_in := 0.0


func boss_begin() -> void:
	enrage_at = ENRAGE_AT
	max_hp = scaled_health(base_health(DEFAULT_HEALTH))
	hp = max_hp
	pos = shared_centre()
	body = add_body(0, pos + BODY_OFFSET, BODY_RADIUS, _paint)
	body.contact_damage = 0
	body.dormant = true
	fire = MoleFire.new()
	fire.z_index = -1
	var rect := fire_area()
	fire.setup(rect, hash([Global.run_seed, wave_index, "mole fire"]))
	fire.set_outside(outer_floor())
	add_child(fire)
	add_to_group("grenade_landings")


## The ground that can burn: every present squad's map put together (just
## ours in a local game), our coordinates.
func fire_area() -> Rect2:
	var bounds := map_rect()
	if squads_game:
		var squads := present_squads()
		if not squads.is_empty():
			var all := squad_map_shared(squads[0])
			for squad in squads:
				all = all.merge(squad_map_shared(squad))
			bounds = Rect2(to_local_pos(all.position), all.size)
	return bounds


## Floor beyond the fire's area that can be seen (our coordinates): ash
## once the fire starts. None in the arena (the camera stops at the map's
## edge).
func outer_floor() -> Array[Rect2]:
	return []


## Where its holes can be: the fire's area, less ARENA_INSET.
func arena() -> Rect2:
	return fire_area().grow(-ARENA_INSET)


func is_up() -> bool:
	return mode == Mode.UP


## Whether it can be hurt: up, out of the ground, and not diving for stage two.
func vulnerable() -> bool:
	return mode == Mode.UP and elapsed >= up_at + RISE_TIME * 0.5 and not is_defeated()


## How far through stage two's health it is (0 at the mark, 1 dead).
func fire_progress() -> float:
	var mark := ceili(max_hp * PHASE_MARK)
	return 1.0 - float(hp) / maxf(mark, 1)


func _speed_mult() -> float:
	var m := slow_mult
	if phase2:
		m *= PHASE2_SPEED
	if is_enraged():
		m *= ENRAGED_SPEED
	return m


func _rumble_time() -> float:
	if _quick:
		return QUICK_RUMBLE
	if is_enraged():
		return ENRAGED_RUMBLE
	return PHASE2_RUMBLE if phase2 else RUMBLE_TIME


func _daze_time() -> float:
	if short_up:
		return SHORT_DAZE
	return PHASE2_DAZE if phase2 else DAZE_TIME


# --- Every frame ----------------------------------------------------------------------

func boss_tick(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	if _slow_left <= 0.0:
		slow_mult = 1.0
	var before := pos
	if is_defeated():
		pass
	elif is_authority:
		_host_think(delta)
	else:
		_follow_host(delta)
	body.position = pos + BODY_OFFSET
	var on_map := map_rect().grow(4.0).has_point(pos)
	var out := not vulnerable() or not on_map
	if body.dormant != out:
		body.dormant = out
	# Fire.
	fire.now = elapsed
	if fire_at >= 0.0 and not fire.is_started():
		fire.start(fire_at)
	if is_defeated():
		fire.put_out(defeated_at)
	elif fire.is_started():
		fire.advance(MoleFire.cover_for(fire_progress()), delta)
		for player in living_players():
			if fire.burning_at(player.global_position):
				player.hurt_by(MoleFire.DAMAGE, player.global_position)
		_enemy_burn_in -= delta
		if _enemy_burn_in <= 0.0:
			_enemy_burn_in = ENEMY_BURN_EVERY
			_burn_enemies()
	_lay_trail(before)
	queue_redraw()


func _host_think(delta: float) -> void:
	for player in living_players():
		_positions[key_of(player)] = [to_shared_pos(player.global_position), elapsed,
			player.move_speed]
	for key in _positions.keys():
		if elapsed - float(_positions[key][1]) > POSITION_STALE:
			_positions.erase(key)
	match mode:
		Mode.WAIT:
			if elapsed >= mode_end:
				_start_burrow()
		Mode.BURROW:
			_burrow(delta)
		Mode.RUMBLE:
			if elapsed >= mode_end:
				_erupt()
		Mode.UP:
			if elapsed >= mode_end:
				_dig()
		Mode.DIG:
			if elapsed >= mode_end:
				_start_burrow()


## In stage two our enemies only spawn on unburnt ground, CLEAR_RADIUS from
## the fire (asked 2026-12-13).
func spawn_ok(at: Vector2) -> bool:
	return not fire.is_started() or fire.clear_at(at)


func spawn_fallback(at: Vector2) -> Vector2:
	return fire.nearest_clear(at, fire_area().grow(-MoleFire.CLEAR_RADIUS)) if fire.is_started() else at


## Sets our enemies in (or touching) the fire burning.
func _burn_enemies() -> void:
	var fx: Node = game.get("class_mod_fx")
	if fx == null:
		return
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy is BossBody or enemy.get("is_mirror") or enemy.is_queued_for_deletion() \
				or not enemy.has_method("take_damage") \
				or (enemy.has_method("is_dead") and enemy.is_dead()):
			continue
		var at := enemy.global_position
		var hot := fire.burning_at(at)
		for off in [Vector2(ENEMY_TOUCH, 0), Vector2(-ENEMY_TOUCH, 0), Vector2(0, ENEMY_TOUCH), Vector2(0, -ENEMY_TOUCH)]:
			hot = hot or fire.burning_at(at + off)
		if hot:
			_set_burning(fx, enemy)


## Burning for ENEMY_BURN_SECS more, with the shared burn (as Incendiary's,
## scripts/class_mods/class_mod_fx.gd). If it's already burning (from a
## Gunner, say) the burn just lasts longer and is at least ours: the fire
## never adds to Incendiary's stacks.
func _set_burning(fx: Node, enemy: Node2D) -> void:
	var dps := maxf(float(enemy.get("max_health") if enemy.get("max_health") != null else 10) \
		* ENEMY_BURN_SHARE, 1.0)
	for child in enemy.get_children():
		if child is ClassModFx.Dot and child.kind == "burn":
			child.left = maxf(child.left, ENEMY_BURN_SECS)
			if child.dps < dps:
				child.per_stack = maxf(child.per_stack, dps / child.stacks)
				child.dps = child.per_stack * child.stacks
			return
	fx.poison(enemy, dps, ENEMY_BURN_SECS, 0.0, null, false, "burn")


## Host: players' keys, the one to go after next first (the squad it went
## after least recently, then the player in it, the nearer of two).
func _target_order() -> Array:
	var keys := _positions.keys()
	var score := {}
	for key in keys:
		@warning_ignore("integer_division")
		var squad := int(key) / 16
		score[key] = float(_squad_last.get(squad, -1000.0)) * 1000.0 \
			+ float(_player_last.get(key, -1000.0)) \
			+ pos.distance_to(to_local_pos(_positions[key][0])) * 0.0001
	keys.sort_custom(func(a: int, b: int) -> bool: return score[a] < score[b])
	return keys


func _pick_target() -> void:
	var order := _target_order()
	# A quick burrow goes after someone else, if there is anyone.
	if _quick and order.size() > 1 and order[0] == target:
		order.push_back(order.pop_front())
	target = order[0] if not order.is_empty() else -1
	if target >= 0:
		@warning_ignore("integer_division")
		_squad_last[target / 16] = elapsed
		_player_last[target] = elapsed
		var speed := float(_positions[target][2]) if _positions[target].size() > 2 else PACE_SPEED
		pace = clampf(speed / PACE_SPEED, PACE_MIN, PACE_MAX)


func _start_burrow() -> void:
	mode = Mode.BURROW
	_burrow_time = 0.0
	_track_time = 0.0
	_path_in = 0.0
	_fleeing = _nearest_player() <= FLEE_RANGE and randf() < FLEE_CHANCE
	if _fleeing:
		_flee_goal = _flee_spot()
	else:
		_pick_target()


## Host: how far the nearest player is (INF with none).
func _nearest_player() -> float:
	var best := INF
	for key in _positions:
		best = minf(best, pos.distance_to(to_local_pos(_positions[key][0])))
	return best


## Host: somewhere in the arena at least FLEE_RANGE from every player (a
## random one of those tried), else the farthest from them it tried.
func _flee_spot() -> Vector2:
	var area := arena()
	var players: Array[Vector2] = []
	for key in _positions:
		players.append(to_local_pos(_positions[key][0]))
	var clear: Array[Vector2] = []
	var best := area.get_center()
	var best_d := -1.0
	for i in FLEE_TRIES:
		var spot := area.position + Vector2(randf(), randf()) * area.size
		if not fire.clear_at(spot):
			continue
		var d := INF
		for at in players:
			d = minf(d, spot.distance_to(at))
		if d >= FLEE_RANGE:
			clear.append(spot)
		if d > best_d:
			best_d = d
			best = spot
	if not clear.is_empty():
		return clear.pick_random()
	return best if best_d >= 0.0 else fire.nearest_clear(pos, area)


func _burrow(delta: float) -> void:
	_burrow_time += delta
	if not _fleeing and (target < 0 or not _positions.has(target)):
		_pick_target()
	var goal := arena().get_center()
	if _fleeing:
		goal = _flee_goal
	elif target >= 0 and _positions.has(target):
		goal = to_local_pos(_positions[target][0])
	goal = goal.clamp(arena().position, arena().end)
	if not fire.clear_at(goal):
		goal = fire.nearest_clear(goal, arena())
	var d := pos.distance_to(goal)
	var near := d <= TRACK_RANGE and not _quick and not _fleeing
	var speed := (TRACK_SPEED * pace if near else TRAVEL_SPEED * (1.2 if _quick else 1.0)) * _speed_mult()
	var stuck := not _step_towards(goal, speed * delta, delta)
	if near:
		_track_time += delta
	var track_limit := PHASE2_TRACK_TIME if phase2 else TRACK_TIME
	var safe := fire.clear_at(pos)
	if safe and (d <= ARRIVE or stuck or _track_time >= track_limit or _burrow_time >= BURROW_MAX):
		mode = Mode.RUMBLE
		rumble_len = _rumble_time()
		mode_end = elapsed + rumble_len


## Host: burrows `step` px towards `goal`, along a way round ground the
## fire has reached (straight out of it, if the fire has caught up with it).
## False if it can't get any nearer.
func _step_towards(goal: Vector2, step: float, delta: float) -> bool:
	if not fire.clear_at(pos):
		pos = pos.move_toward(fire.nearest_clear(pos, arena()), step)
		return true
	_path_in -= delta
	if _path_in <= 0.0 or _path.is_empty():
		_path_in = PATH_EVERY
		_path = fire.path_clear(pos, goal)
	var moved := false
	while step > 0.0 and not _path.is_empty():
		var next := _path[0]
		var gap := pos.distance_to(next)
		if gap > step:
			pos = pos.move_toward(next, step)
			return true
		pos = next
		step -= gap
		moved = moved or gap > 0.01
		_path.remove_at(0)
	return moved


## Host: it bursts up where it is.
func _erupt() -> void:
	short_up = false
	if phase2:
		_ups_to_double -= 1
		if _ups_to_double <= 0 and not _quick:
			_ups_to_double = DOUBLE_EVERY
			short_up = true
	_quick = short_up
	mode = Mode.UP
	up_at = elapsed
	mode_end = elapsed + RISE_TIME + _daze_time()
	emit_hazard("erupt", pos, elapsed + 0.6, {"sq": 1 if randf() < SQUIRREL_CHANCE else 0})
	_throw_clods()


func _throw_clods() -> void:
	var count := ENRAGED_CLODS if is_enraged() else (PHASE2_CLODS if phase2 else CLODS)
	var aimed: Array[Vector2] = []
	for key in _target_order():
		var at := to_local_pos(_positions[key][0])
		if at.distance_to(pos) <= CLOD_AIM_RANGE and at.distance_to(pos) > ERUPT_RADIUS:
			aimed.append(at)
	var turn := randf() * TAU
	var area := fire_area().grow(-12.0)
	for i in count:
		var spot: Vector2
		if i < CLOD_AIMED and i < aimed.size():
			spot = aimed[i] + Vector2.from_angle(randf() * TAU) * randf() * CLOD_AIM_SPREAD
		else:
			var a := turn + i * TAU / count + randf_range(-0.3, 0.3)
			spot = pos + Vector2.from_angle(a) * randf_range(CLOD_MIN, CLOD_MAX)
		spot = spot.clamp(area.position, area.end)
		var land := elapsed + randf_range(CLOD_FLIGHT_MIN, CLOD_FLIGHT_MAX)
		emit_hazard("clod", spot, land + CLOD_PUFF, {"land": land, "off": pos + Vector2(0, -16) - spot,
			"f": i % CLOD_FRAMES.size()})


## Host: it digs back down.
func _dig() -> void:
	mode = Mode.DIG
	dig_at = elapsed
	mode_end = elapsed + DIG_TIME


## Not the host: carry on from the host's last word, easing towards it.
func _follow_host(delta: float) -> void:
	if _host_at < 0.0:
		return
	if mode == Mode.BURROW:
		pos = pos.lerp(_host_pos, 1.0 - exp(-12.0 * delta))
	else:
		pos = _host_pos


func _lay_trail(before: Vector2) -> void:
	while not _trail.is_empty() and elapsed - float(_trail[0][1]) > TRAIL_FADE:
		_trail.pop_front()
	if mode != Mode.BURROW:
		return
	_since_crumb += before.distance_to(pos)
	if _since_crumb >= TRAIL_STEP:
		_since_crumb = 0.0
		_trail.append([pos, elapsed])
		if _trail.size() > MAX_TRAIL:
			_trail.pop_front()


# --- Hits ---------------------------------------------------------------------------

func on_body_hit(hit_body: Node, amount: int, source: Node, at: Vector2, from_equipment: bool) -> void:
	if not vulnerable():
		hit_body.flash = 0.0
		return
	super(hit_body, amount, source, at, from_equipment)


func on_body_slow(_body: Node, mult: float, seconds: float) -> void:
	var m := boss_slow(mult)
	if _pending_slow.is_empty() or m < float(_pending_slow[0]):
		_pending_slow = [m, seconds]


## Host: damage stops at the stage-two mark: it dives, the fire starts, and
## it can't be hurt again until it next comes up. (Damage reported while
## it's underground was done just before it went: it still counts while it
## digs down.)
func apply_damage(_part: int, amount: int, _squad: int) -> void:
	if mode != Mode.UP and mode != Mode.DIG:
		return
	if fire_at >= 0.0 and elapsed < fire_at + DIG_TIME + PHASE_DIVE:
		return
	if not phase2:
		var mark := ceili(max_hp * PHASE_MARK)
		if hp - amount <= mark:
			hp = mini(hp, mark)
			phase2 = true
			_ups_to_double = DOUBLE_EVERY
			fire_at = elapsed
			if mode == Mode.UP:
				_dig()
			mode_end = maxf(mode_end, elapsed + DIG_TIME + PHASE_DIVE)
			return
	hp = maxi(hp - amount, 0)
	if hp == 0:
		defeat()


func boss_report() -> Dictionary:
	var data := {}
	if not _pending_slow.is_empty():
		data["slow"] = _pending_slow
		_pending_slow = []
	if squads_game:
		var at := {}
		var speeds := {}
		for player in living_players():
			at[key_of(player)] = to_shared_pos(player.global_position)
			speeds[key_of(player)] = player.move_speed
		data["pos"] = at
		data["spd"] = speeds
	return data


func boss_receive(_squad: int, data: Dictionary) -> void:
	var speeds: Dictionary = data.get("spd", {})
	for key in data.get("pos", {}):
		_positions[int(key)] = [data["pos"][key], elapsed, float(speeds.get(key, PACE_SPEED))]
	var slow: Array = data.get("slow", [])
	if slow.size() == 2 and float(slow[0]) <= slow_mult:
		slow_mult = float(slow[0])
		_slow_left = maxf(_slow_left, float(slow[1]))


func boss_state() -> Dictionary:
	return {"hp": hp, "max": max_hp, "p": to_shared_pos(pos), "m": mode, "end": mode_end,
		"up": up_at, "dig": dig_at, "rl": rumble_len, "short": short_up, "p2": phase2, "fire": fire_at, "slow": slow_mult}


func apply_boss_state(state: Dictionary) -> void:
	hp = int(state.get("hp", hp))
	max_hp = int(state.get("max", max_hp))
	if state.has("p"):
		_host_pos = to_local_pos(state["p"])
		if _host_at < 0.0:
			pos = _host_pos
		_host_at = elapsed
	mode = int(state.get("m", mode)) as Mode
	mode_end = float(state.get("end", mode_end))
	up_at = float(state.get("up", up_at))
	dig_at = float(state.get("dig", dig_at))
	rumble_len = float(state.get("rl", rumble_len))
	short_up = bool(state.get("short", short_up))
	phase2 = bool(state.get("p2", phase2))
	fire_at = float(state.get("fire", fire_at))
	slow_mult = float(state.get("slow", 1.0))
	_slow_left = 0.3 if slow_mult < 1.0 else 0.0


## A Grenadier's pinecone landed (scripts/enemyai/enemy_grenade.gd): in stage
## two it lights a little fire.
func grenade_landed(at: Vector2) -> void:
	if fire.is_started() and not is_defeated():
		fire.light_spot(at)


# --- Hazards ------------------------------------------------------------------------

func hazard_tick(h: Dictionary, _delta: float) -> void:
	match h["kind"]:
		"erupt":
			if not h.get("done", false):
				h["done"] = true
				_erupted(h["pos"], int(h.get("sq", 0)))
		"clod":
			if not h.get("landed", false) and elapsed >= float(h["land"]):
				h["landed"] = true
				var at: Vector2 = h["pos"]
				hurt_players(func(p: Vector2) -> bool:
					return p.distance_to(at) <= CLOD_RADIUS + PLAYER_HALF, CLOD_DAMAGE)
				fire.douse(at, CLOD_DOUSE)


## Our copy of it bursting up at `at`: hurts and throws our players there,
## smothers the fire, leaves a hole and lets squirrels out.
func _erupted(at: Vector2, squirrels: int) -> void:
	for player in living_players():
		var away: Vector2 = player.global_position - at
		if away.length() > ERUPT_RADIUS + PLAYER_HALF:
			continue
		player.hurt_by(ERUPT_DAMAGE, player.global_position)
		# (Dead centre: towards the middle of the arena, away from the edge.)
		var dir := away.normalized() if away.length() > 0.5 \
			else at.direction_to(arena().get_center())
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
		player.global_position = at + dir * (ERUPT_RADIUS + PLAYER_HALF + ERUPT_THROW)
		if player is Player:
			player.stay_in_bounds()
	fire.now = elapsed
	fire.douse(at, DOUSE_RADIUS)
	holes.append(at)
	if holes.size() > MAX_HOLES:
		holes.pop_front()
	if map_rect().grow(-8.0).has_point(at):
		ExplosionArt.play_small_sound()
		_let_out_squirrels(at, squirrels)


func _let_out_squirrels(at: Vector2, count: int) -> void:
	_squirrels = _squirrels.filter(func(w: WeakRef) -> bool:
		var e: Node = w.get_ref()
		return e != null and not e.is_queued_for_deletion() \
			and not (e.has_method("is_dead") and e.is_dead()))
	for i in count:
		if _squirrels.size() >= MAX_SQUIRRELS:
			return
		var dir := Vector2.from_angle(randf() * TAU)
		var spot := at + Vector2(dir.x * 26.0, dir.y * 14.0 + 4.0)
		var squirrel: Node = game.spawn_enemy_at(SQUIRREL, spot, false, dir * 60.0)
		if squirrel != null:
			_squirrels.append(weakref(squirrel))


func draw_hazard(h: Dictionary) -> void:
	var at: Vector2 = h["pos"]
	match h["kind"]:
		"erupt":
			_draw_burst(at, elapsed - float(h["born"]))
		"clod":
			var land := float(h["land"])
			var born := float(h["born"])
			if elapsed < land:
				var k := clampf((elapsed - born) / maxf(land - born, 0.01), 0.0, 1.0)
				draw_circle(at, CLOD_RADIUS, Color(SOIL, 0.14 + 0.16 * k))
				TargetMarker.draw(self, at, CLOD_RADIUS)
				var off: Vector2 = h.get("off", Vector2.ZERO)
				var ground := at + off * (1.0 - k)
				var lift := 4.0 * CLOD_HEIGHT * k * (1.0 - k)
				draw_circle(ground + Vector2(0, 2), 3.0, Color(ActThemeArt.shadow_ink(), 0.35))
				var tex := CLOD_FRAMES[int(h.get("f", 0)) % CLOD_FRAMES.size()]
				draw_texture(tex, (ground - Vector2(0, lift) - tex.get_size() / 2.0).round())
			else:
				var t := (elapsed - land) / CLOD_PUFF
				for i in 6:
					var d := Vector2.from_angle(i * TAU / 6.0 + float(h["id"])) * (4.0 + 12.0 * t)
					draw_circle(at + d * Vector2(1.0, 0.6), 3.0 * (1.0 - t) + 0.5,
						Color(SOIL_LIGHT, 0.7 * (1.0 - t)))


## Earth flying out as it bursts up, `t` seconds in.
func _draw_burst(at: Vector2, t: float) -> void:
	var k := clampf(t / 0.6, 0.0, 1.0)
	draw_arc(at, ERUPT_RADIUS * (0.6 + 0.7 * k), 0.0, TAU, 40, Color(SOIL_LIGHT, 0.6 * (1.0 - k)), 3.0)
	for i in 12:
		var a := i * TAU / 12.0 + 0.4
		var d := Vector2.from_angle(a) * (10.0 + 46.0 * k)
		var lift := 22.0 * 4.0 * k * (1.0 - k) * (0.6 + 0.4 * float(i % 3) / 2.0)
		draw_circle(at + d * Vector2(1.0, 0.65) - Vector2(0, lift), 2.5 * (1.0 - k) + 1.0,
			Color(SOIL if i % 2 == 0 else SOIL_LIGHT, 1.0 - k))


# --- HUD ----------------------------------------------------------------------------

func bar_segments() -> Array:
	return [{"label": info["name"], "frac": float(hp) / maxf(max_hp, 1.0),
		"color": info["color"], "dim": not vulnerable() and not is_defeated()}]


func bar_note() -> String:
	if is_enraged():
		return super.bar_note()
	if fire_at >= 0.0 and elapsed < fire_at + 4.0:
		return "THE MEADOW'S ON FIRE!"
	if is_defeated():
		return ""
	match mode:
		Mode.UP:
			return "DAZED: HIT IT!" if vulnerable() else ""
		Mode.RUMBLE:
			return "IT'S COMING UP!"
		_:
			return "UNDERGROUND"


func markers() -> Array:
	if is_defeated() or not map_rect().has_point(pos):
		return []
	return [[pos, info.get("color", Color.WHITE)]]


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	for at in holes:
		draw_texture(HOLE, (at - HOLE_ART_AT).round())
	var on_map := map_rect().grow(40.0).has_point(pos)
	# The crumb trail.
	for crumb: Array in _trail:
		var c: Vector2 = crumb[0]
		var age := elapsed - float(crumb[1])
		var a := clampf(1.0 - age / TRAIL_FADE, 0.0, 1.0)
		var h := int(c.x * 13.0 + c.y * 7.0)
		var jit := Vector2(float(posmod(h, 7)) - 3.0, float(posmod(h >> 3, 5)) - 2.0)
		draw_rect(Rect2((c + jit).floor(), Vector2(2, 2)), Color(SOIL, 0.8 * a))
		draw_rect(Rect2((c - jit * 1.3).floor(), Vector2.ONE), Color(SOIL_LIGHT, 0.7 * a))
	if not is_defeated() and on_map:
		match mode:
			Mode.WAIT, Mode.BURROW:
				_draw_mound(Vector2.ZERO)
			Mode.RUMBLE:
				_draw_rumble()
	super._draw()


func _draw_mound(shake: Vector2) -> void:
	# A shadow under the heaving earth, then the earth, with crumbs hopping
	# off it.
	draw_set_transform(pos + Vector2(0, 1), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 14.0, Color(ActThemeArt.shadow_ink(), 0.4))
	draw_set_transform(Vector2.ZERO)
	var tex := MOUND_FRAMES[int(elapsed / MOUND_FRAME_TIME) % MOUND_FRAMES.size()]
	draw_texture(tex, (pos + shake - Vector2(tex.get_width() / 2.0, tex.get_height() - 4.0)).round())
	for i in 4:
		var phase := fposmod(elapsed * 2.6 + i * 0.37, 1.0)
		var side := Vector2.from_angle(i * 1.9 + floorf(elapsed * 2.6 + i * 0.37) * 2.3)
		var spot := pos + side * Vector2(10.0 + 6.0 * phase, 4.0 + 3.0 * phase) \
			- Vector2(0, 10.0 * 4.0 * phase * (1.0 - phase))
		draw_rect(Rect2(spot.floor(), Vector2(2, 2)), Color(SOIL if i % 2 else SOIL_LIGHT, 1.0 - phase * 0.5))


## The ground cracking and heaving where it's about to burst up: a dark
## patch the size of the burst, a pulsing warning ring round it, cracks
## running out to the ring, earth jumping, and the mound shaking harder.
func _draw_rumble() -> void:
	var total := maxf(rumble_len, 0.01)
	var k := clampf(1.0 - (mode_end - elapsed) / total, 0.0, 1.0)
	draw_circle(pos, ERUPT_RADIUS, Color(CRACK, 0.22 + 0.3 * k))
	var pulse := 0.5 + 0.5 * sin(elapsed * (12.0 + 24.0 * k))
	draw_arc(pos, ERUPT_RADIUS, 0.0, TAU, 48, Color(WARN, 0.55 + 0.45 * pulse), 2.0)
	draw_arc(pos, ERUPT_RADIUS * (0.35 + 0.65 * k), 0.0, TAU, 40, Color(WARN, 0.35), 1.0)
	for i in 8:
		var a := i * TAU / 8.0 + 0.3
		var reach := ERUPT_RADIUS * minf(k * 1.4, 1.0) * (0.75 + 0.25 * float(i % 3) / 2.0)
		var mid := Vector2.from_angle(a + 0.3 * (1.0 if i % 2 else -1.0)) * reach * 0.5
		var end := Vector2.from_angle(a) * reach
		draw_line(pos, pos + mid, CRACK, 2.0)
		draw_line(pos + mid, pos + end, CRACK, 2.0)
		if i % 2 == 0:
			draw_line(pos + mid, pos + mid + Vector2.from_angle(a + 0.9) * reach * 0.3, CRACK, 1.0)
	for i in 10:
		var phase := fposmod(elapsed * (3.0 + 3.0 * k) + i * 0.29, 1.0)
		var spot := pos + Vector2.from_angle(i * 2.39) * ERUPT_RADIUS * (0.25 + 0.06 * (i % 10)) \
			- Vector2(0, (4.0 + 8.0 * k) * 4.0 * phase * (1.0 - phase))
		draw_rect(Rect2(spot.floor(), Vector2(2, 2)), SOIL_LIGHT if i % 2 else SOIL)
	var shake := Vector2(sin(elapsed * 61.0), cos(elapsed * 47.0)) * (1.0 + 1.5 * k)
	_draw_mound(shake.round())


## The mole on its body (body's origin is BODY_OFFSET above the hole).
func _paint(b: BossBody) -> void:
	if not map_rect().grow(60.0).has_point(pos):
		return
	var tex: Texture2D = null
	var anchor := -BODY_OFFSET - HOLE_AT
	if is_defeated():
		var t := elapsed - defeated_at
		# (The burst behind it, so its face shows.)
		paint_death(b, BODY_RADIUS, t, info.get("color", Color.WHITE))
		tex = DEAD_FRAMES[1 if t >= DEAD_GAPE else 0]
		b.draw_texture(tex, anchor)
		return
	match mode:
		Mode.UP:
			var t := elapsed - up_at
			if t < RISE_TIME:
				var i := clampi(int(t / RISE_TIME * RISE_FRAMES.size()), 0, RISE_FRAMES.size() - 1)
				tex = RISE_FRAMES[i]
			else:
				tex = DAZE_FRAMES[int((t - RISE_TIME) / DAZE_FRAME_TIME) % DAZE_FRAMES.size()]
		Mode.DIG:
			var left := clampf(1.0 - (elapsed - dig_at) / DIG_TIME, 0.0, 1.0)
			if left > 0.0:
				tex = RISE_FRAMES[clampi(int(left * RISE_FRAMES.size()), 0, RISE_FRAMES.size() - 1)]
	if tex == null:
		return
	var tint := FLASH_TINT if b.flash > 0.0 else Color.WHITE
	b.draw_texture(tex, anchor, tint)
	if mode == Mode.UP and elapsed - up_at >= RISE_TIME:
		_paint_stars(b, elapsed - up_at)


## Little stars circling its head while it's dazed.
func _paint_stars(b: CanvasItem, t: float) -> void:
	var head := -BODY_OFFSET - Vector2(0, 46)
	for i in 3:
		var a := t * 3.2 + i * TAU / 3.0
		var p := head + Vector2(cos(a) * 13.0, sin(a) * 4.0)
		var c := Color(STAR, 0.6 + 0.4 * sin(a))
		b.draw_rect(Rect2(p.floor(), Vector2.ONE), c)
		b.draw_rect(Rect2(p.floor() + Vector2(-1, 0), Vector2.ONE), Color(c, c.a * 0.7))
		b.draw_rect(Rect2(p.floor() + Vector2(1, 0), Vector2.ONE), Color(c, c.a * 0.7))
		b.draw_rect(Rect2(p.floor() + Vector2(0, -1), Vector2.ONE), Color(c, c.a * 0.7))
		b.draw_rect(Rect2(p.floor() + Vector2(0, 1), Vector2.ONE), Color(c, c.a * 0.7))


## The intro's picture: sat up out of its hole, centred on the origin.
static func paint_preview(c: CanvasItem, age: float) -> void:
	var tex := DAZE_FRAMES[int(age / DAZE_FRAME_TIME) % DAZE_FRAMES.size()]
	c.draw_texture(tex, -HOLE_AT + Vector2(0, 20))
