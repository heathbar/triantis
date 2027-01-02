extends Boss
## The way to fight it is to stand with a wall behind you and sidestep at the
## last moment: a fast crash stalls it, and it takes extra damage. Wild drives
## drag the fight round the map and bring it at the next player from a new
## direction. Each charge's speed, acceleration and steering are scaled by its
## target's move speed, so a slow class gets the same time to sidestep as a fast
## one. Parked or revving, it doesn't hurt to touch: a brush would give the
## player hit cooldown, and the charge straight after would pass harmlessly. In a
## squads game the host drives, taking turns visiting each squad's map (a squad
## can only hit it while it's there), and every copy carries it on between
## updates, running over only its own players and enemies.

const CrusherFire := preload("res://game/bosses/crusher_fire.gd")
const CrusherGarage := preload("res://game/bosses/crusher_garage.gd")
const CrusherWreck := preload("res://game/bosses/crusher_wreck.gd")
const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const BLAST_SOUND := preload("res://assets/meadow/enemies/bomber.wav")
const BLAST_VOLUME := 0.45

const DEFAULT_HEALTH := 3600
const ENRAGE_AT := 240.0

## The art is drawn facing up: 52 wide, 72 long.
const SIZE := Vector2(72, 52)
const HALF := SIZE / 2.0
## It shoves things a little ahead of its bumper as it goes.
const FOOT_MARGIN := 6.0
const ARENA_INSET := 42.0

const REV_TIME := 0.8
const ENRAGED_REV := 0.55
const DOUBLE_REV := 0.45
const LOCK_TIME := 0.3
const REV_TURN := 9.0
const TOP_SPEED := 270.0
const ENRAGED_TOP_SPEED := 320.0
const ACCEL := 1000.0
const BRAKE := 650.0
const OVERSHOOT := 110.0
## A lane can shrink while it revs (a player ran behind the garage), so the
## shortest it'll still go through with is less.
const MIN_CHARGE := 260.0
const MIN_LANE := 200.0
## No run-up.
const CLOSE_RANGE := 110.0
const CHARGE_TURN := 0.9
const ENRAGED_CHARGE_TURN := 1.3
## The sidestep window: how close is worked out from its size (commit_dist), so
## the target has DODGE_SLACK times the time they need to walk out of its path
## before its bumper reaches them. It's against the unenraged top speed, so
## enraged the window is tighter; each charge's pace scales both speeds, so it
## holds for every class.
const DODGE_SLACK := 4.0 / 3.0
const PAUSE := 0.45
## The player speed the numbers above are tuned for, and the limits on how far a
## charge is scaled.
const PACE_SPEED := 100.0
const PACE_MIN := 0.65
const PACE_MAX := 1.4
const ENRAGED_PAUSE := 0.25

## ROAM_TURN is high so it keeps to the route it shows; slower, it swings wide of
## it. The map's too small for a much longer straight drive, so the swerves make
## up the length.
const ROAM_EVERY_MIN := 2
const ROAM_EVERY_MAX := 4
const ROAM_REV := 0.5
const ROAM_SPEED := 460.0
const ROAM_TURN := 10.0
const ROAM_MIN := 450.0
const ROAM_RUNUP := 300.0
const ROAM_LEG := 120.0
const ROAM_SWERVE_MIN := 70.0
const ROAM_SWERVE_MAX := 150.0
const ROAM_REACH := 26.0
const ROAM_LEG_TIME := 2.0
const ROAM_PAUSE := 0.3
const ROAM_CRAWL := 70.0
const ROAM_TRIES := 48
const ROAM_INSET := 24.0

const HURT_SPEED := 70.0
const RUN_OVER_DAMAGE := 3
const ENRAGED_RUN_OVER_DAMAGE := 4
const FLING := 10.0
const CRUSH_DAMAGE := 1000000

const CRASH_SPEED := 150.0
const STALL_TIME := 3.0
const STALL_MULT := 2.0
const RECOVER := 0.5

## The exit revs are timed so the door is up as it goes.
const GARAGE_MARKS: Array[float] = [2.0 / 3.0, 1.0 / 3.0]
const HEAL_RATE := 0.006
const TANK_HEALTH := 0.12
const GARAGE_DRIVE_SPEED := 230.0
const GARAGE_DRIVE_TURN := 3.4
const ENTER_SPEED := 140.0
const ENTER_TURN := 8.0
const FIRST_MOVE := 2.5
const EXIT_REV := 1.0
const BLAST_REV := 0.8
const EXIT_LANE := 320.0
## Drawn only: it hurts nobody.
const TANK_BLAST_RADIUS := 56.0
## The boss bar and the players' corner panels cover about the top 90, and it
## needs room at the sides for the truck to drive round it. In a squads game it
## stays inside the part every squad's map shares, so every squad can shoot the
## tanks.
const GARAGE_TOP_GAP := 100.0
const GARAGE_SIDE_ROOM := 130.0
const GARAGE_SHARED_INSET := 16.0

const TRACK_STEP := 5.0
const TRACK_FADE := 5.0
const MAX_TRACKS := 400

const TEXTURE := preload("res://assets/junkyard/boss/crusher.png")
## It's about this tall.
const SHADOW_REACH := 11.0
const ActThemeArt := preload("res://game/visuals/act_theme.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")
const FLASH_TINT := Color(1.0, 0.55, 0.5)
const HEAL_COLOR := Color(0.35, 1.0, 0.4)
const EXHAUST := Vector2(-37.0, 12.0)

enum Mode { IDLE, REV, CHARGE, BRAKE, STALL, ROAM_REV, ROAM, GARAGE_DRIVE, GARAGE_ENTER, GARAGE,
	GARAGE_EXIT }

var body: BossBody
var hp := 1
var max_hp := 1
var mode := Mode.GARAGE_EXIT
var mode_end := FIRST_MOVE
var heading := PI / 2.0
var speed := 0.0
var lane := 0.0
var slow_mult := 1.0
var _slow_left := 0.0

var garage: CrusherGarage
var tanks: Array[BossBody] = []
var tank_hp: Array[int] = [1, 1]
var tank_max := 1
## It can't be hurt once it's on its way.
var garage_done := 0
var garage_pending := false
var path: Array[Vector2] = []
var path_at := 0

var _positions := {}
var pace := 1.0
var _squad_last := {}
var _player_last := {}
var target := -1
var _charge_left := 0.0
var _second := false
var _charges_to_roam := ROAM_EVERY_MAX
## No enraged second charge after one.
var _after_roam := false
var _leg_time := 0.0
## Mending not yet a whole point.
var _heal_acc := 0.0
var _fire := CrusherFire.new()
var _wreck := CrusherWreck.new()
var _bonked := {}
const WHEEL_BONK := 12.0

var _host_pos := Vector2.ZERO
var _host_heading := 0.0
var _host_at := -1.0

var _tracks: Array = []
var _since_track := 0.0
var _pending_slow := []


func boss_begin() -> void:
	enrage_at = ENRAGE_AT
	max_hp = scaled_health(base_health(DEFAULT_HEALTH))
	hp = max_hp
	tank_max = maxi(roundi(max_hp * TANK_HEALTH), 1)
	tank_hp = [tank_max, tank_max]
	garage = CrusherGarage.new()
	garage.setup(garage_door())
	add_child(garage)
	body = add_body(0, garage.park_spot(), HALF.y, _paint, SIZE)
	body.contact_damage = 0
	body.rotation = heading
	for i in 2:
		var tank := add_body(1 + i, garage.tank_body_spot(i), CrusherGarage.TANK_BOX.y / 2.0,
			func(b: BossBody) -> void: garage.paint_tank(b, i), CrusherGarage.TANK_BOX)
		tank.contact_damage = 0
		tank.dormant = true
		tanks.append(tank)
	_exit_garage(FIRST_MOVE)


func arena() -> Rect2:
	var bounds := map_rect()
	if squads_game:
		var squads := present_squads()
		if not squads.is_empty():
			var all := squad_map_shared(squads[0])
			for squad in squads:
				all = all.merge(squad_map_shared(squad))
			bounds = Rect2(to_local_pos(all.position), all.size)
	return bounds.grow(-ARENA_INSET)


## Picked from the run's seed, so it's the same spot on every squad's copy.
func garage_door() -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Global.run_seed, wave_index, "crusher garage"])
	return CrusherGarage.random_door(garage_area(), GARAGE_TOP_GAP / garage_zoom(), rng)


## In a squads game the part every squad's map shares, so every squad can shoot
## the tanks.
func garage_area() -> Rect2:
	var map := map_rect()
	if squads_game:
		var stride := map.size * (1.0 - Squads.MAP_OVERLAP)
		var shared := Rect2(to_local_pos(map.position + stride), map.size - stride)
		return shared.grow_individual(-GARAGE_SHARED_INSET, 0.0, -GARAGE_SHARED_INSET, 0.0)
	return map.grow_individual(-GARAGE_SIDE_ROOM, 0.0, -GARAGE_SIDE_ROOM, 0.0)


## The arena's camera at its closest, as it is unless players spread out.
func garage_zoom() -> float:
	return 1.0


static func edge_distance(from: Vector2, dir: Vector2, rect: Rect2) -> float:
	var t := INF
	if dir.x > 0.001:
		t = minf(t, (rect.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (rect.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (rect.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (rect.position.y - from.y) / dir.y)
	return maxf(t, 0.0)


func room_ahead(from: Vector2, dir: Vector2) -> float:
	return minf(edge_distance(from, dir, arena()), CrusherGarage.ray_to_rect(from, dir, garage.blocked()))


func facing() -> Vector2:
	return Vector2.from_angle(heading)


func is_stalled() -> bool:
	return mode == Mode.STALL and not is_defeated()


func is_driving() -> bool:
	return mode in [Mode.CHARGE, Mode.BRAKE, Mode.ROAM, Mode.GARAGE_DRIVE, Mode.GARAGE_ENTER] \
		and not is_defeated()


func in_garage() -> bool:
	return mode == Mode.GARAGE and not is_defeated()


func shielded() -> bool:
	return garage_pending or mode in [Mode.GARAGE_DRIVE, Mode.GARAGE_ENTER, Mode.GARAGE]


func tank_open(i: int) -> bool:
	return in_garage() and tank_hp[i] > 0


func _door_down() -> bool:
	return mode == Mode.GARAGE or (mode == Mode.GARAGE_EXIT and elapsed < mode_end - _exit_rev())


func _top_speed() -> float:
	return (ENRAGED_TOP_SPEED if is_enraged() else TOP_SPEED) * slow_mult * pace


func boss_tick(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	if _slow_left <= 0.0:
		slow_mult = 1.0
	var before := body.global_position
	if is_defeated():
		speed = 0.0
		_wreck.play_sounds(elapsed - defeated_at)
		_check_wheels()
	elif is_authority:
		_host_think(delta)
	else:
		_follow_host(delta)
	# The wreck's flames rise up the screen.
	body.rotation = 0.0 if is_defeated() else heading
	# Brushing it while it's going fast counts as being run over, or the smaller
	# touch would land first and its hit cooldown would eat the run-over.
	var fast := is_driving() and speed >= HURT_SPEED
	body.contact_damage = _run_over_damage() if fast else 0
	_update_garage(delta)
	garage.ease_round(get_tree().get_nodes_in_group("enemies"))
	_update_presence()
	_lay_tracks(before, delta)
	if not is_defeated():
		_run_over()
	queue_redraw()


func _host_think(delta: float) -> void:
	for player in living_players():
		_positions[key_of(player)] = [to_shared_pos(player.global_position), elapsed,
			player.move_speed]
	for key in _positions.keys():
		if elapsed - float(_positions[key][1]) > POSITION_STALE:
			_positions.erase(key)

	# Unless it's mid-charge: it finishes that first (_stopped).
	if garage_pending and mode in [Mode.IDLE, Mode.REV, Mode.ROAM_REV, Mode.ROAM, Mode.STALL]:
		_go_to_garage()

	match mode:
		Mode.IDLE:
			if elapsed >= mode_end:
				_next_move()
		Mode.REV:
			if elapsed < mode_end - LOCK_TIME and target >= 0 and _positions.has(target):
				var at := to_local_pos(_positions[target][0])
				if at.distance_to(body.global_position) > 4.0:
					heading = rotate_toward(heading, body.global_position.angle_to_point(at),
						REV_TURN * delta)
				lane = minf(maxf(body.global_position.distance_to(at) + OVERSHOOT, MIN_CHARGE),
					room_ahead(body.global_position, facing()))
			if elapsed >= mode_end:
				if lane < MIN_LANE:
					# Its lane closed up (its target got behind something).
					_second = false
					_roam()
				else:
					_go()
		Mode.CHARGE:
			speed = minf(speed + ACCEL * slow_mult * pace * delta, _top_speed())
			_steer(delta)
			_drive(delta)
		Mode.BRAKE:
			speed = maxf(speed - BRAKE * delta, 0.0)
			_drive(delta)
			if speed <= 0.0 and mode == Mode.BRAKE:
				_stopped()
		Mode.STALL:
			if elapsed >= mode_end:
				_idle(RECOVER)
		Mode.ROAM_REV:
			if not path.is_empty():
				heading = rotate_toward(heading, body.global_position.angle_to_point(path[0]),
					REV_TURN * 0.5 * delta)
			if elapsed >= mode_end:
				mode = Mode.ROAM
				_leg_time = 0.0
		Mode.ROAM:
			if _follow_path(delta, ROAM_SPEED, ROAM_TURN, 20.0):
				mode = Mode.BRAKE
		Mode.GARAGE_DRIVE:
			if _follow_path(delta, GARAGE_DRIVE_SPEED, GARAGE_DRIVE_TURN, ENTER_SPEED):
				mode = Mode.GARAGE_ENTER
		Mode.GARAGE_ENTER:
			_drive_in(delta)
		Mode.GARAGE:
			if garage.door >= 1.0:
				heading = PI / 2.0
			_heal_acc += max_hp * HEAL_RATE * delta
			var whole := floori(_heal_acc)
			_heal_acc -= whole
			hp = mini(hp + whole, max_hp)
		Mode.GARAGE_EXIT:
			if elapsed >= mode_end:
				_go()
	var burn := _burn_time()
	_fire.lay(self, burn > 0.0 and is_driving() and speed >= HURT_SPEED,
		body.global_position - facing() * CrusherFire.REAR, burn)


func _burn_time() -> float:
	return CrusherFire.burn_time(float(hp) / maxf(max_hp, 1.0), is_enraged())


static func commit_dist() -> float:
	var sidestep := (HALF.y + FOOT_MARGIN) / PACE_SPEED
	return HALF.x + FOOT_MARGIN + sidestep * TOP_SPEED * DODGE_SLACK


## Never into a wall it wasn't already going to hit.
func _steer(delta: float) -> void:
	if target < 0 or not _positions.has(target):
		return
	var here := body.global_position
	var to := to_local_pos(_positions[target][0]) - here
	if to.dot(facing()) <= commit_dist():
		return
	var turn := (ENRAGED_CHARGE_TURN if is_enraged() else CHARGE_TURN) * slow_mult * pace
	var turned := rotate_toward(heading, to.angle(), turn * delta)
	var room_now := minf(room_ahead(here, facing()), _charge_left)
	if room_ahead(here, Vector2.from_angle(turned)) >= room_now:
		heading = turned


func _drive(delta: float) -> void:
	var step := speed * delta
	var room := room_ahead(body.global_position, facing())
	if step >= room:
		# Stopping just short, so it's not on the garage's edge
		# (CrusherGarage.inside).
		body.global_position += facing() * maxf(room - 0.5, 0.0)
		# Even if it had started braking: a charge that steered on its way can
		# run out just short of a wall.
		if speed >= CRASH_SPEED * minf(pace, 1.0):
			speed = 0.0
			mode = Mode.STALL
			mode_end = elapsed + STALL_TIME
			_second = false
			_after_roam = false
			lane = 0.0
		else:
			speed = 0.0
			_stopped()
		return
	body.global_position += facing() * step
	lane = maxf(lane - step, 0.0)
	if mode == Mode.CHARGE:
		_charge_left -= step
		if _charge_left <= 0.0:
			mode = Mode.BRAKE


func _go() -> void:
	mode = Mode.CHARGE
	_charge_left = lane


func _stopped() -> void:
	lane = 0.0
	if garage_pending:
		_go_to_garage()
		return
	if _after_roam:
		_after_roam = false
		_idle(ROAM_PAUSE)
		return
	if is_enraged() and not _second:
		_second = true
		if not _try_charge(DOUBLE_REV):
			_second = false
			_idle(ENRAGED_PAUSE)
	else:
		_second = false
		_idle(ENRAGED_PAUSE if is_enraged() else PAUSE)


func _idle(seconds: float) -> void:
	mode = Mode.IDLE
	mode_end = elapsed + seconds
	speed = 0.0


## A wild drive when it has room for a charge at nobody.
func _next_move() -> void:
	if garage_pending:
		_go_to_garage()
		return
	if _charges_to_roam <= 0 or not _try_charge(ENRAGED_REV if is_enraged() else REV_TIME):
		_roam()


func _target_order() -> Array:
	var here := body.global_position
	var keys := _positions.keys()
	var score := {}
	for key in keys:
		@warning_ignore("integer_division")
		var squad := int(key) / 16
		score[key] = float(_squad_last.get(squad, -1000.0)) * 1000.0 \
			+ float(_player_last.get(key, -1000.0)) \
			+ here.distance_to(to_local_pos(_positions[key][0])) * 0.0001
	keys.sort_custom(func(a: int, b: int) -> bool: return score[a] < score[b])
	return keys


func _can_charge(key: int, from: Vector2) -> bool:
	var to := to_local_pos(_positions[key][0]) - from
	var d := to.length()
	if d < CLOSE_RANGE:
		return false
	return room_ahead(from, to / d) >= maxf(MIN_CHARGE, d)


func _try_charge(seconds: float) -> bool:
	for key in _target_order():
		if _can_charge(key, body.global_position):
			_rev(key, seconds)
			return true
	return false


func _rev(key: int, seconds: float) -> void:
	target = key
	@warning_ignore("integer_division")
	var squad := target / 16
	_squad_last[squad] = elapsed
	_player_last[target] = elapsed
	if not _second:
		_charges_to_roam -= 1
	var target_speed := float(_positions[target][2]) if _positions[target].size() > 2 \
		else PACE_SPEED
	pace = clampf(target_speed / PACE_SPEED, PACE_MIN, PACE_MAX)
	mode = Mode.REV
	mode_end = elapsed + seconds
	lane = 0.0


func _roam() -> void:
	_charges_to_roam = randi_range(ROAM_EVERY_MIN, ROAM_EVERY_MAX)
	var order := _target_order()
	var next: Variant = to_local_pos(_positions[order[0]][0]) if not order.is_empty() else null
	path = plan_route(body.global_position, roam_spot(next), true)
	path_at = 0
	target = -1
	pace = 1.0
	speed = 0.0
	lane = 0.0
	_after_roam = true
	mode = Mode.ROAM_REV
	mode_end = elapsed + ROAM_REV


## A little chance thrown in, so it isn't predictable.
func roam_spot(next: Variant) -> Vector2:
	var area := arena().grow(-ROAM_INSET)
	var keep_off := garage.blocked().grow(20.0)
	var here := body.global_position
	var players: Array[Vector2] = []
	for key in _positions:
		players.append(to_local_pos(_positions[key][0]))
	var best := area.get_center()
	var best_score := -INF
	for i in ROAM_TRIES:
		var p := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		if keep_off.has_point(p):
			continue
		var score := randf() * 40.0
		var away := p.distance_to(here)
		if away < ROAM_MIN:
			score -= (ROAM_MIN - away) * 3.0
		for q in players:
			if p.distance_to(q) < CLOSE_RANGE + 20.0:
				score -= 400.0
		if next != null:
			var to: Vector2 = next - p
			var d := to.length()
			if d < CLOSE_RANGE + 60.0:
				score -= (CLOSE_RANGE + 60.0 - d) * 4.0
			if d > 1.0 and room_ahead(p, to / d) < maxf(MIN_CHARGE, d):
				score -= 300.0
			score -= absf(d - ROAM_RUNUP) * 0.5
			var turn := absf(angle_difference((here - next).angle(), (p - next).angle()))
			score += minf(turn, PI / 2.0) * 120.0
		if score > best_score:
			best_score = score
			best = p
	return best


func plan_route(from: Vector2, to: Vector2, swerve: bool) -> Array[Vector2]:
	var blocked := garage.blocked()
	var stops: Array[Vector2] = [from]
	stops.append_array(detour(from, to, blocked, blocked.grow(14.0)))
	stops.append(to)
	var area := arena().grow(-ROAM_INSET)
	var route: Array[Vector2] = []
	var side := 1.0 if randf() < 0.5 else -1.0
	for s in range(1, stops.size()):
		var a := stops[s - 1]
		var b := stops[s]
		if swerve:
			var legs := maxi(int(a.distance_to(b) / ROAM_LEG), 1)
			var across := (b - a).normalized().orthogonal()
			for k in range(1, legs):
				var p := a.lerp(b, float(k) / legs) + across * side * randf_range(ROAM_SWERVE_MIN, ROAM_SWERVE_MAX)
				p = CrusherGarage.push_out(p.clamp(area.position, area.end), blocked.grow(10.0))
				route.append(p)
				side = -side
		route.append(b)
	return route


static func detour(from: Vector2, to: Vector2, rect: Rect2, around: Rect2) -> Array[Vector2]:
	if not _crosses(from, to, rect):
		return []
	var corners: Array[Vector2] = [around.position, Vector2(around.end.x, around.position.y),
		around.end, Vector2(around.position.x, around.end.y)]
	var best: Array[Vector2] = []
	var best_len := INF
	for i in 4:
		var c := corners[i]
		if not _crosses(from, c, rect) and not _crosses(c, to, rect):
			var length := from.distance_to(c) + c.distance_to(to)
			if length < best_len:
				best_len = length
				best = [c]
		for j in [(i + 1) % 4, (i + 3) % 4]:
			var c2 := corners[j]
			if not _crosses(from, c, rect) and not _crosses(c2, to, rect):
				var length := from.distance_to(c) + c.distance_to(c2) + c2.distance_to(to)
				if length < best_len:
					best_len = length
					best = [c, c2]
	return best


static func _crosses(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return false
	return CrusherGarage.ray_to_rect(a, d / length, rect) < length


func _follow_path(delta: float, top: float, turn: float, arrive: float) -> bool:
	if path_at >= path.size():
		return true
	var here := body.global_position
	_leg_time += delta
	# A point it can't make in time is skipped, but never the last: that's where
	# it's going, the garage's door included.
	var stuck := _leg_time > ROAM_LEG_TIME and path_at < path.size() - 1
	if here.distance_to(path[path_at]) <= ROAM_REACH or stuck:
		path_at += 1
		_leg_time = 0.0
		if path_at >= path.size():
			return true
	var point := path[path_at]
	var want_dir := here.angle_to_point(point)
	var off := absf(angle_difference(heading, want_dir))
	heading = rotate_toward(heading, want_dir, turn * slow_mult * delta)
	var want := top * slow_mult * lerpf(0.4, 1.0, clampf(cos(off), 0.0, 1.0))
	var near := here.distance_to(point)
	if path_at == path.size() - 1:
		want = minf(want, sqrt(2.0 * BRAKE * near) + arrive)
	# Slow right down to turn onto it rather than circling it.
	if off > 1.0 and near < 90.0:
		want = minf(want, ROAM_CRAWL)
	speed = move_toward(speed, want, (ACCEL if speed < want else BRAKE) * delta)
	var next := here + facing() * speed * delta
	var area := arena()
	next = next.clamp(area.position, area.end)
	var blocked := garage.blocked()
	if not CrusherGarage.inside(blocked, here):
		next = CrusherGarage.push_out(next, blocked)
	body.global_position = next
	return false


func _go_to_garage() -> void:
	path = plan_route(body.global_position, garage.approach_spot(), false)
	path_at = 0
	_leg_time = 0.0
	target = -1
	pace = 1.0
	lane = 0.0
	_second = false
	_after_roam = false
	mode = Mode.GARAGE_DRIVE


func _drive_in(delta: float) -> void:
	heading = rotate_toward(heading, -PI / 2.0, ENTER_TURN * delta)
	speed = ENTER_SPEED
	body.global_position = body.global_position.move_toward(garage.park_spot(), ENTER_SPEED * delta)
	if body.global_position.is_equal_approx(garage.park_spot()):
		speed = 0.0
		heading = -PI / 2.0
		garage_pending = false
		_heal_acc = 0.0
		mode = Mode.GARAGE


func _exit_garage(seconds: float) -> void:
	body.global_position = garage.park_spot()
	heading = PI / 2.0
	speed = 0.0
	target = -1
	pace = 1.0
	_second = false
	_after_roam = false
	var room := room_ahead(garage.park_spot(), Vector2.DOWN)
	lane = minf(maxf(EXIT_LANE, MIN_CHARGE), room)
	mode = Mode.GARAGE_EXIT
	mode_end = elapsed + seconds


func _exit_rev() -> float:
	return BLAST_REV if garage_done > 0 else EXIT_REV


## The other tank, if it's still there, is good as new for next time.
func _blow_tank(i: int) -> void:
	tank_hp[i] = 0
	var other := 1 - i
	if tank_hp[other] > 0:
		tank_hp[other] = tank_max
	garage_done += 1
	emit_hazard("tank_blast", garage.tank_spot(i) + Vector2(0, -10), elapsed + ExplosionArt.DURATION + 0.3,
		{"tank": i})
	_exit_garage(BLAST_REV)


func _update_garage(delta: float) -> void:
	garage.tick(delta, _door_down(), elapsed)
	garage.healing = in_garage() and hp < max_hp
	for i in 2:
		garage.tank_frac[i] = float(tank_hp[i]) / maxf(tank_max, 1.0)
		garage.tank_dead[i] = tank_hp[i] <= 0
		garage.tank_open[i] = tank_open(i)
		var off := not tank_open(i) or is_defeated()
		if tanks[i].dormant != off:
			tanks[i].dormant = off


## Not the host: carry on from the host's last word, easing towards it.
func _follow_host(delta: float) -> void:
	if _host_at < 0.0:
		return
	var ahead := clampf(elapsed - _host_at, 0.0, 0.3)
	var goal := _host_pos
	if is_driving():
		goal += Vector2.from_angle(_host_heading) * speed * ahead
	body.global_position = body.global_position.lerp(goal, 1.0 - exp(-14.0 * delta))
	heading = lerp_angle(heading, _host_heading, 1.0 - exp(-15.0 * delta))


## It's still drawn off our map, so it's seen coming in from the edge.
func _update_presence() -> void:
	var map := map_rect()
	var hidden := in_garage() and garage.door >= 1.0
	body.visible = map.grow(SIZE.x).has_point(body.global_position) and not hidden
	var away := not map.grow(4.0).has_point(body.global_position)
	var out := away or is_defeated() or in_garage()
	if body.dormant != out:
		body.dormant = out


func _lay_tracks(before: Vector2, _delta: float) -> void:
	for i in range(_tracks.size() - 1, -1, -1):
		if elapsed - float(_tracks[i][2]) > TRACK_FADE:
			_tracks.remove_at(i)
	_since_track += before.distance_to(body.global_position)
	if _since_track >= TRACK_STEP and body.visible and not garage.shed_rect().has_point(body.global_position):
		_since_track = 0.0
		_tracks.append([body.global_position, heading, elapsed])
		if _tracks.size() > MAX_TRACKS:
			_tracks.pop_front()


func _truck_local(pos: Vector2) -> Vector2:
	return (pos - body.global_position).rotated(-heading)


func _under_truck(pos: Vector2, margin: float) -> bool:
	var p := _truck_local(pos)
	return absf(p.x) < HALF.x + margin and absf(p.y) < HALF.y + margin


func _run_over() -> void:
	if body.dormant or not is_driving() or speed < HURT_SPEED:
		return
	var damage := _run_over_damage()
	var tracker: Node = game.challenges if game else null
	for player in living_players():
		if _under_truck(player.global_position, FOOT_MARGIN):
			player.hurt_by(damage, player.global_position)
			_throw_aside(player)
			if tracker:
				tracker.run_over(player)
		elif tracker and _under_truck(player.global_position, FOOT_MARGIN + PLAYER_HALF):
			tracker.run_over(player)  # Brushing it at speed is its contact hit.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is BossBody or enemy.is_in_group("objective_structures") \
				or bool(enemy.get("is_mirror")) or not enemy.has_method("take_damage"):
			continue
		if _under_truck(enemy.global_position, FOOT_MARGIN):
			enemy.take_damage(CRUSH_DAMAGE, null, facing() * 40.0)


func _run_over_damage() -> int:
	return ENRAGED_RUN_OVER_DAMAGE if is_enraged() else RUN_OVER_DAMAGE


func _check_wheels() -> void:
	if game == null or game.challenges == null:
		return
	var t := elapsed - defeated_at
	if t > CrusherWreck.TIME:
		return
	var wheels := CrusherWreck.wheel_spots(t, body.global_position, heading, arena(),
		garage.blocked() if garage != null else Rect2())
	for player in living_players():
		if _bonked.has(player):
			continue
		for wheel: Array in wheels:
			if wheel[1] and player.global_position.distance_to(wheel[0]) <= WHEEL_BONK:
				_bonked[player] = true
				game.challenges.award(player, "spare_tire")
				break


func _throw_aside(player: Node2D) -> void:
	var p := _truck_local(player.global_position)
	var side := 1.0 if p.y >= 0.0 else -1.0
	p.y = side * (HALF.y + PLAYER_HALF * 0.5 + FLING)
	player.global_position = body.global_position + p.rotated(heading)
	if player is Player:
		player.stay_in_bounds()


## Out of its outline's nearest side: the base's circle doesn't fit a truck.
func _keep_players_out() -> void:
	if body == null:
		return
	var players := living_players()
	garage.keep_out(players, PLAYER_HALF * 0.5)
	if body.dormant:
		return
	var margin := PLAYER_HALF * 0.5
	for player in players:
		var p := _truck_local(player.global_position)
		var dx := HALF.x + margin - absf(p.x)
		var dy := HALF.y + margin - absf(p.y)
		if dx <= 0.0 or dy <= 0.0:
			continue
		if dx < dy:
			p.x = signf(p.x if p.x != 0.0 else 1.0) * (HALF.x + margin)
		else:
			p.y = signf(p.y if p.y != 0.0 else 1.0) * (HALF.y + margin)
		player.global_position = body.global_position + p.rotated(heading)
		if player is Player:
			player.stay_in_bounds()


func on_body_hit(hit_body: Node, amount: int, source: Node, at: Vector2, from_equipment: bool) -> void:
	if hit_body == body and shielded():
		body.flash = 0.0
		return
	super(hit_body, amount, source, at, from_equipment)


func hit_multiplier(hit_body: Node, _at: Vector2) -> float:
	return STALL_MULT if hit_body == body and is_stalled() else 1.0


func on_body_slow(_body: Node, mult: float, seconds: float) -> void:
	var m := boss_slow(mult)
	if _pending_slow.is_empty() or m < float(_pending_slow[0]):
		_pending_slow = [m, seconds]


func apply_damage(part: int, amount: int, _squad: int) -> void:
	if part > 0:
		var i := part - 1
		if i < 2 and tank_open(i):
			tank_hp[i] = maxi(tank_hp[i] - amount, 0)
			if tank_hp[i] == 0:
				_blow_tank(i)
		return
	if shielded():
		return
	if garage_done < GARAGE_MARKS.size():
		var mark := ceili(max_hp * GARAGE_MARKS[garage_done])
		if hp - amount <= mark:
			hp = mini(hp, mark)
			garage_pending = true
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
		var pos := {}
		var speeds := {}
		for player in living_players():
			pos[key_of(player)] = to_shared_pos(player.global_position)
			speeds[key_of(player)] = player.move_speed
		data["pos"] = pos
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
	var route := []
	for p in path:
		route.append(to_shared_pos(p))
	return {"hp": hp, "max": max_hp, "p": to_shared_pos(body.global_position), "h": heading,
		"v": speed, "m": mode, "end": mode_end, "lane": lane, "slow": slow_mult,
		"tk": tank_hp.duplicate(), "tkm": tank_max, "gd": garage_done, "gp": garage_pending,
		"route": route, "ra": path_at}


func apply_boss_state(state: Dictionary) -> void:
	hp = int(state.get("hp", hp))
	max_hp = int(state.get("max", max_hp))
	if state.has("p"):
		_host_pos = to_local_pos(state["p"])
		if _host_at < 0.0:
			body.global_position = _host_pos
		_host_at = elapsed
	_host_heading = float(state.get("h", _host_heading))
	speed = float(state.get("v", speed))
	mode = int(state.get("m", mode)) as Mode
	mode_end = float(state.get("end", mode_end))
	lane = float(state.get("lane", lane))
	slow_mult = float(state.get("slow", 1.0))
	_slow_left = 0.3 if slow_mult < 1.0 else 0.0
	var tk: Array = state.get("tk", [])
	if tk.size() == 2:
		tank_hp = [int(tk[0]), int(tk[1])]
	tank_max = int(state.get("tkm", tank_max))
	garage_done = int(state.get("gd", garage_done))
	garage_pending = bool(state.get("gp", garage_pending))
	if state.has("route"):
		path.clear()
		for p in state["route"]:
			path.append(to_local_pos(p))
		path_at = int(state.get("ra", 0))


func outcome() -> int:
	if is_defeated() and elapsed >= defeated_at + CrusherWreck.TIME:
		return Outcome.SUCCESS
	return Outcome.RUNNING


func bar_segments() -> Array:
	var color: Color = info["color"]
	if garage != null and garage.healing:
		color = color.lerp(HEAL_COLOR, 0.5 + 0.5 * sin(elapsed * 9.0))
	return [{"label": info["name"], "frac": float(hp) / maxf(max_hp, 1.0), "color": color, "dim": false}]


func bar_note() -> String:
	if is_defeated():
		return super.bar_note()
	if in_garage():
		return "IN ITS GARAGE: BLOW UP THE LAST PROPANE TANK!" if garage_done > 0 \
			else "IN ITS GARAGE: BLOW UP A PROPANE TANK!"
	if shielded():
		return "OFF TO ITS GARAGE!"
	if is_stalled():
		return "STALLED: let it have it!"
	return super.bar_note()


## So a squad sees it coming.
func markers() -> Array:
	if is_defeated() or body == null:
		return []
	if in_garage():
		var list := []
		for i in 2:
			if tank_open(i):
				list.append([garage.tank_body_spot(i), Color(1.0, 0.55, 0.2)])
		return list
	return [[body.global_position, info.get("color", Color.WHITE)]]


func hazard_tick(h: Dictionary, _delta: float) -> void:
	if CrusherFire.hazard_tick(self, h):
		return
	if h["kind"] == "tank_blast" and not h.get("played", false):
		h["played"] = true
		Global.play_sfx(BLAST_SOUND, BLAST_VOLUME)
		garage.tank_blew_at[int(h["tank"])] = float(h["born"])


func draw_hazard(h: Dictionary) -> void:
	if CrusherFire.draw(self, h):
		return
	if h["kind"] == "tank_blast":
		var t := elapsed - float(h["born"])
		var at: Vector2 = h["pos"]
		ExplosionArt.draw(self, at, t, TANK_BLAST_RADIUS)
		ExplosionArt.draw(self, at + Vector2(-14, -8), t - 0.12, TANK_BLAST_RADIUS * 0.6)
		ExplosionArt.draw(self, garage.door_at + Vector2(0, -12), t - 0.08, TANK_BLAST_RADIUS * 0.7)


func _draw() -> void:
	if garage != null:
		garage.draw_back(self)
	for mark: Array in _tracks:
		var fade := 1.0 - (elapsed - float(mark[2])) / TRACK_FADE
		var track_dir := Vector2.from_angle(float(mark[1]))
		var track_side := track_dir.orthogonal() * (HALF.y - 4.0)
		var back: Vector2 = mark[0] - track_dir * (HALF.x - 8.0)
		for s in [-1.0, 1.0]:
			draw_rect(Rect2((back + track_side * s).round() - Vector2(2, 2), Vector2(4, 4)),
				Color(0.18, 0.13, 0.08, 0.35 * fade))
	super._draw()
	if body == null or is_defeated():
		return
	var from := body.global_position
	var dir := facing()
	var side := dir.orthogonal() * HALF.y
	var exiting := mode == Mode.GARAGE_EXIT and garage.door < 0.5
	if (mode == Mode.REV or exiting) and lane > 0.0:
		var locked := elapsed >= mode_end - LOCK_TIME
		var flicker := 0.25 + 0.15 * sin(elapsed * (40.0 if locked else 18.0))
		var tip := from + dir * (HALF.x + lane)
		var start := from + dir * HALF.x
		draw_colored_polygon(PackedVector2Array([start + side, tip + side, tip - side, start - side]),
			Color(1.0, 0.25, 0.15, flicker))
		draw_line(start + side, tip + side, Color(1.0, 0.35, 0.2, 0.8), 1.0)
		draw_line(start - side, tip - side, Color(1.0, 0.35, 0.2, 0.8), 1.0)
		var step := 24.0
		var offset := fmod(elapsed * 60.0, step)
		var d := offset
		while d < lane - 6.0:
			var c := start + dir * d
			draw_polyline(PackedVector2Array([c - side * 0.6, c + dir * 8.0, c + side * 0.6]),
				Color(1.0, 0.85, 0.4, 0.7), 1.0)
			d += step
	elif mode == Mode.ROAM_REV or mode == Mode.ROAM:
		_draw_route(from)


func _draw_route(from: Vector2) -> void:
	if path_at >= path.size():
		return
	var points := PackedVector2Array([from])
	for i in range(path_at, path.size()):
		points.append(path[i])
	var curve := Curve2D.new()
	for i in points.size():
		var p := points[i]
		var handle := Vector2.ZERO
		if i > 0 and i < points.size() - 1:
			handle = (points[i + 1] - points[i - 1]) * 0.25
		curve.add_point(p, -handle, handle)
	var baked := curve.tessellate(4, 4)
	var strong := mode == Mode.ROAM_REV
	var alpha := (0.55 + 0.25 * sin(elapsed * 18.0)) if strong else 0.35
	var color := Color(1.0, 0.45, 0.2, alpha)
	var dash := 10.0
	var travelled := -fmod(elapsed * 80.0, dash * 2.0)
	for i in range(1, baked.size()):
		var a := baked[i - 1]
		var b := baked[i]
		var seg := a.distance_to(b)
		var t0 := 0.0
		while t0 < seg:
			var pos := travelled + t0
			var on := fposmod(pos, dash * 2.0) < dash
			var t1 := minf(seg, t0 + (dash - fposmod(pos, dash)))
			if on:
				draw_line(a.lerp(b, t0 / seg), a.lerp(b, t1 / seg), color, 3.0)
			t0 = t1 + 0.001
		travelled += seg
	draw_arc(points[points.size() - 1], 10.0, 0.0, TAU, 20, color, 2.0)


func _paint(b: BossBody) -> void:
	if is_defeated():
		var t := elapsed - defeated_at
		if t < CrusherWreck.SWAP:
			# Still whole (and flashing) under the first blast's flash.
			b.draw_set_transform(Vector2.ZERO, heading)
			paint_truck(b, b.age, Vector2.ZERO, true, false, false, 0.0, heading)
			b.draw_set_transform(Vector2.ZERO)
		CrusherWreck.draw(b, t, b.global_position, heading, arena(),
			garage.blocked() if garage != null else Rect2(), elapsed)
		return
	var rev := mode == Mode.REV or mode == Mode.ROAM_REV or mode == Mode.GARAGE_EXIT
	var shake := Vector2.ZERO
	if rev or is_stalled():
		shake = Vector2(roundf(sin(b.age * 70.0)), 0.0)
	paint_truck(b, b.age, shake, b.flash > 0.0, is_stalled(), rev or is_driving(), speed / TOP_SPEED, b.rotation)


static func paint_preview(c: CanvasItem, age: float) -> void:
	c.draw_set_transform(Vector2.ZERO, -PI / 2.0 + sin(age * 0.9) * 0.25)
	paint_truck(c, age, Vector2(roundf(sin(age * 50.0)), 0.0), false, false, true, 0.0)
	c.draw_set_transform(Vector2.ZERO)


static var _turned: Texture2D


static func _turned_art() -> Texture2D:
	if _turned == null:
		var image := TEXTURE.get_image()
		if image.is_compressed():
			image.decompress()
		image.rotate_90(CLOCKWISE)
		_turned = ImageTexture.create_from_image(image)
	return _turned


## The art is drawn facing up. `turned`: how far round `c` is on screen, so the
## shadow falls down and right whichever way the truck faces.
static func paint_truck(c: CanvasItem, age: float, shake: Vector2, flashing: bool, stalled: bool,
		revving: bool, _roll: float, turned := 0.0) -> void:
	var o := shake
	var art := _turned_art()
	var corner := o - art.get_size() / 2.0
	for layer: Array in SunShadows.from_above(SHADOW_REACH, ActThemeArt.shadow_ink()):
		c.draw_texture(art, corner + (layer[0] as Vector2).rotated(-turned), layer[1])
	if revving:
		for fy in [-1.0, 1.0]:
			var k := fmod(age * 3.0 + (0.5 if fy > 0 else 0.0), 1.0)
			c.draw_circle(o + Vector2(EXHAUST.x - 10.0 * k, fy * (EXHAUST.y + 4.0 * k)), 2.0 + 3.0 * k,
				Color(0.35, 0.35, 0.38, 0.6 * (1.0 - k)))
	c.draw_texture(art, corner, FLASH_TINT if flashing else Color.WHITE)
	if stalled:
		for i in 3:
			var k := fmod(age * 1.2 + i * 0.33, 1.0)
			c.draw_circle(o + Vector2(18.0 + 6.0 * k, -4.0 + i * 4.0 - 8.0 * k), 2.0 + 4.0 * k,
				Color(0.9, 0.9, 0.95, 0.55 * (1.0 - k)))
		for i in 4:
			var a := age * 4.0 + i * TAU / 4.0
			var p := (Vector2.from_angle(a) * Vector2(18, 12)).round()
			c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(1.0, 0.95, 0.4))
