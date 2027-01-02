extends RefCounted
## They're drawn in while the Lighthouse vents, because that's where everyone is
## then. In a squads game the host moves them, in shared coordinates, and sends
## where they are with the boss's state. Leaps are worked out from when and where
## they started, so every copy plays them the same, and bites only its own
## players.

const ActTheme := preload("res://game/visuals/act_theme.gd")
const Fence := preload("res://game/bosses/lighthouse_fence.gd")
const CHEVRON := preload("res://assets/misc/charger_chevron.png")
const FIN_SIDE := preload("res://assets/ocean/boss/shark-fin-side.png")
const FIN_QDOWN := preload("res://assets/ocean/boss/shark-fin-qdown.png")
const FIN_QUP := preload("res://assets/ocean/boss/shark-fin-qup.png")
const FIN_EDOWN := preload("res://assets/ocean/boss/shark-fin-edown.png")
const FIN_EUP := preload("res://assets/ocean/boss/shark-fin-eup.png")
const LEAP_OPEN := preload("res://assets/ocean/boss/shark-leap-open.png")
const LEAP_SHUT := preload("res://assets/ocean/boss/shark-leap-shut.png")
const SharkBody := preload("res://game/bosses/lighthouse_shark_body.gd")
const HIT_FLASH_SHADER := preload("res://game/enemies/hit_flash.gdshader")
const HIT_FLASH_COLOR := Color(1, 0, 0)
const HIT_FLASH_HOLD := 0.1
const HIT_FLASH_FADE := 0.2
const HIT_FLASH_STRENGTH := 0.8

enum Mode { SWIM, TELL, LEAP, DIVE, GONE, DEAD }

const COUNT := 3
## About a leap or two of one player's fire: it's in the air, being shot at, for
## under 0.42 s each leap.
const HEALTH_SHARE := 0.005
const BODY_BOX := Vector2(46, 16)
const BODY_RADIUS := 16.0
const FALL_TIME := 0.25
const FLOAT_TIME := 1.6
const DEATH_TIME := FALL_TIME + FLOAT_TIME
const FLOAT_ROWS := Vector2i(15, 28)
## It hasn't heard of the hit yet.
const HIT_HOLD := 0.6
const BAR_WIDTH := 20.0
const BAR_ABOVE := 14.0
const SEA_INSET := 24.0

## Rushing is fast enough to cross most of the Campaign's room before a vent's
## over.
const ROAM_SPEED := 48.0
const RUSH_SPEED := 170.0
const CIRCLE_SPEED := 70.0
const ACCEL := 160.0
const TURN := 2.2
const RUSH_TURN := 3.6
const WIGGLE := 0.3
const WIGGLE_RATE := 2.4
const WANDER_MIN := 120.0
const WANDER_MAX := 420.0
const SPACING := 44.0
const KEEP_OUT := Fence.RADIUS + Fence.REACH + 6.0
const ORBIT_RADIUS := KEEP_OUT + 12.0
const LINGER := 2.5

const DETECT_RANGE := 80.0
const TELL_TIME := 0.65
const ENRAGED_TELL_TIME := 0.5
const AIM_LOCK := 0.25
const LEAP_TIME := 0.42
const OVERSHOOT := 26.0
const LEAP_MIN := 36.0
const LEAP_MAX := 120.0
const LEAP_HEIGHT := 16.0
const TOWER_CLEAR := 42.0
const BITE_REACH := 9.0
const BITE_FROM := 0.15
const BITE_DAMAGE := 2
const CHOMP_AT := 0.55
const DIVE_TIME := 0.9
const RISE_TIME := 0.3
const COOLDOWN := 2.6
const ENRAGED_COOLDOWN := 1.8
const ENRAGED_SPEED := 1.25
const SPLASH_TIME := 0.55
const LANE_HALF := BITE_REACH + 4.0
const LANE_COLOR := Color(1.0, 0.3, 0.2, 0.12)
const LANE_LOCKED_COLOR := Color(1.0, 0.3, 0.2, 0.22)
const CHEVRON_GAP := 22.0
const CHEVRON_SPEED := 90.0
const CHEVRON_LOCKED_SPEED := 220.0
const CHEVRON_FADE := 16.0
const BODY_OUTLINE := [Vector2(20, 0), Vector2(16, 3), Vector2(9, 5.5), Vector2(5, 6),
	Vector2(-1, 13), Vector2(-5, 12.5), Vector2(-3.5, 6), Vector2(-12, 4.2), Vector2(-21, 2.2),
	Vector2(-26, 1.4), Vector2(-32, 6), Vector2(-29, 0)]
const BODY_ALPHA := 0.4


## Positions are shared coordinates.
class Shark:
	var id := 0
	var hp := 1
	var pos := Vector2.ZERO
	var heading := 0.0
	var speed := 0.0
	var mode := 0
	var since := 0.0
	var aim := 0.0
	var reach := 0.0
	var from := Vector2.ZERO
	var ready_at := 0.0
	var waypoint := Vector2.ZERO
	var waypoint_until := 0.0
	var prey := -1
	## So they don't all wiggle together.
	var phase := 0.0
	var born := -100.0
	var shown := Vector2.ZERO
	var heard_at := -1.0
	var bitten := {}
	var fell := -1.0
	var hit_at := -100.0
	var body: Node2D


var lh: Node2D
var sharks: Array[Shark] = []
var max_hp := 36
var _water: Node2D
var _air: Node2D
var _flash: Node2D
var _next_id := 0
var _pending_hits := {}
var _drawn_until := -100.0
var _was_drawn := false
var _foam := Color.WHITE
var _ink := Color.BLACK


func setup(boss: Node2D) -> void:
	lh = boss
	_water = _layer(-4, _draw_water)
	_air = _layer(2, _draw_air)
	# Over the sharks in the air: same z, added after.
	_flash = _layer(2, _draw_flash)
	var flash := ShaderMaterial.new()
	flash.shader = HIT_FLASH_SHADER
	flash.set_shader_parameter("flash_color", HIT_FLASH_COLOR)
	flash.set_shader_parameter("flash_amount", HIT_FLASH_STRENGTH)
	_flash.material = flash
	_foam = ActTheme.grade(Color(0.86, 0.95, 1.0))
	_ink = ActTheme.shadow_ink()
	if lh.is_authority:
		for i in COUNT:
			sharks.append(_new_shark())


func _new_shark() -> Shark:
	var sea := sea_rect()
	var taken: Array = []
	for key in lh._positions:
		taken.append(lh._positions[key][0])
	for p in lh.living_players():
		taken.append(lh.to_shared_pos(p.global_position))
	for other in sharks:
		if _alive(other):
			taken.append(other.pos)
	var s := Shark.new()
	s.id = _next_id
	_next_id += 1
	s.hp = max_hp
	s.pos = _spawn_point(sea, taken)
	s.heading = randf() * TAU - PI
	s.speed = ROAM_SPEED
	s.phase = randf() * TAU
	s.born = lh.elapsed
	s.since = lh.elapsed
	s.shown = s.pos
	s.ready_at = lh.elapsed + randf_range(0.5, 2.0)
	s.waypoint = _wander_point(s, sea)
	s.waypoint_until = lh.elapsed + 12.0
	return s


static func _alive(s: Shark) -> bool:
	return s.mode != Mode.DEAD and s.mode != Mode.GONE


func _find(id: int) -> Shark:
	for s in sharks:
		if s.id == id:
			return s
	return null


func _layer(z: int, painter: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.z_as_relative = false
	layer.z_index = z
	layer.draw.connect(painter)
	lh.add_child(layer)
	return layer


func sea_rect() -> Rect2:
	var bounds: Rect2 = lh.map_rect()
	if lh.squads_game:
		var squads: Array = lh.present_squads()
		if not squads.is_empty():
			bounds = lh.squad_map_shared(squads[0])
			for squad in squads:
				bounds = bounds.merge(lh.squad_map_shared(squad))
	return bounds.grow(-SEA_INSET)


func tower() -> Vector2:
	return lh.to_shared_pos(lh.body.global_position)


func is_drawn() -> bool:
	return lh.elapsed < _drawn_until and not lh.is_defeated()


func tick(delta: float) -> void:
	if lh.is_venting() or lh.is_breaking():
		_drawn_until = lh.elapsed + LINGER
	var drawn := is_drawn()
	if lh.is_authority and _was_drawn and not drawn:
		for s in sharks:
			if _alive(s):
				s.waypoint = _wander_point(s, sea_rect(), true)
				s.waypoint_until = lh.elapsed + 12.0
	_was_drawn = drawn
	for s in sharks.duplicate():
		if lh.is_authority:
			_think(s, delta)
			s.shown = s.pos
		else:
			_follow(s, delta)
		_bite(s)
		_place_body(s)
	if lh.is_authority:
		for s in sharks.duplicate():
			if s.mode == Mode.DEAD and lh.elapsed - s.since >= DEATH_TIME:
				_drop(s)
	_water.queue_redraw()
	_air.queue_redraw()
	_flash.queue_redraw()


func _drop(s: Shark) -> void:
	sharks.erase(s)
	if is_instance_valid(s.body):
		s.body.queue_free()
	s.body = null


func _think(s: Shark, delta: float) -> void:
	var now: float = lh.elapsed
	match s.mode:
		Mode.SWIM:
			_swim(s, delta)
			if now >= s.ready_at and not lh.is_defeated():
				var key := _prey_near(s.pos)
				if key >= 0:
					s.prey = key
					s.mode = Mode.TELL
					s.since = now
					_take_aim(s)
		Mode.TELL:
			if now - s.since < tell_time() - AIM_LOCK:
				_take_aim(s)
			s.heading = rotate_toward(s.heading, s.aim, 10.0 * delta)
			s.speed = move_toward(s.speed, 0.0, ACCEL * 2.0 * delta)
			if now - s.since >= tell_time():
				s.mode = Mode.LEAP
				s.since = now
				s.from = s.pos
				s.heading = s.aim
		Mode.LEAP:
			var k := (now - s.since) / LEAP_TIME
			s.pos = leap_point(s, k)
			if k >= 1.0:
				s.mode = Mode.DIVE
				s.since = now
				s.speed = ROAM_SPEED * 0.5
		Mode.DIVE:
			s.pos += Vector2.from_angle(s.heading) * s.speed * delta
			_keep_in(s)
			if now - s.since >= DIVE_TIME:
				if lh.is_defeated():
					s.mode = Mode.GONE
				else:
					s.mode = Mode.SWIM
					s.since = now
					s.ready_at = now + (ENRAGED_COOLDOWN if lh.is_enraged() else COOLDOWN)
					s.waypoint = _wander_point(s, sea_rect())
					s.waypoint_until = now + 12.0
	if lh.is_defeated() and s.mode == Mode.SWIM:
		# The fight's over: they dive and don't come back up.
		s.mode = Mode.DIVE
		s.since = now


func tell_time() -> float:
	return ENRAGED_TELL_TIME if lh.is_enraged() else TELL_TIME


func _take_aim(s: Shark) -> void:
	if not lh._positions.has(s.prey):
		return
	var at: Vector2 = lh._positions[s.prey][0]
	if at.distance_to(s.pos) > 0.5:
		s.aim = s.pos.angle_to_point(at)
	s.reach = leap_reach(s.pos, Vector2.from_angle(s.aim), s.pos.distance_to(at), tower(), sea_rect())


static func leap_reach(from: Vector2, dir: Vector2, dist: float, centre: Vector2, sea: Rect2) -> float:
	var reach := clampf(dist + OVERSHOOT, LEAP_MIN, LEAP_MAX)
	var f := from - centre
	var b := f.dot(dir)
	var c := f.length_squared() - TOWER_CLEAR * TOWER_CLEAR
	var disc := b * b - c
	if c > 0.0 and disc > 0.0:
		var t := -b - sqrt(disc)
		if t > 0.0:
			reach = minf(reach, t)
	return minf(reach, _edge_distance(from, dir, sea))


static func _edge_distance(from: Vector2, dir: Vector2, rect: Rect2) -> float:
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


static func leap_point(s: Shark, k: float) -> Vector2:
	return s.from + Vector2.from_angle(s.aim) * s.reach * clampf(k, 0.0, 1.0)


func _prey_near(at: Vector2) -> int:
	var best := -1
	var best_d := DETECT_RANGE
	for key in lh._positions:
		var d := at.distance_to(lh._positions[key][0])
		if d <= best_d:
			best_d = d
			best = key
	return best


func _swim(s: Shark, delta: float) -> void:
	var now: float = lh.elapsed
	var sea := sea_rect()
	var centre := tower()
	var speed := ROAM_SPEED
	var turn := TURN
	var want: Vector2
	if is_drawn():
		want = orbit_heading(s.pos, centre)
		speed = RUSH_SPEED if s.pos.distance_to(centre) > ORBIT_RADIUS + 50.0 else CIRCLE_SPEED
		turn = RUSH_TURN
	else:
		if s.pos.distance_to(s.waypoint) < 24.0 or now >= s.waypoint_until:
			s.waypoint = _wander_point(s, sea)
			s.waypoint_until = now + 12.0
		want = _around_tower(s.pos, s.pos.direction_to(s.waypoint), centre)
	if lh.is_enraged():
		speed *= ENRAGED_SPEED
	for other in sharks:
		if other != s and _alive(other):
			var off := s.pos - other.pos
			var d := off.length()
			if d > 0.01 and d < SPACING:
				want += off / d * (1.0 - d / SPACING) * 1.2
	if want.length_squared() > 0.0001:
		var swing := WIGGLE * sin(now * WIGGLE_RATE + s.phase)
		s.heading = rotate_toward(s.heading, want.angle() + swing, turn * delta)
	s.speed = move_toward(s.speed, speed, ACCEL * delta)
	s.pos += Vector2.from_angle(s.heading) * s.speed * delta
	if _keep_in(s):
		s.waypoint = _wander_point(s, sea)


## All the same way round.
static func orbit_heading(at: Vector2, centre: Vector2) -> Vector2:
	var off := at - centre
	var r := off.length()
	if r < 0.01:
		return Vector2.RIGHT
	var out := off / r
	if r > ORBIT_RADIUS + 60.0:
		return -out
	var along := out.orthogonal()
	return (along + out * clampf((ORBIT_RADIUS - r) / 30.0, -1.0, 1.0)).normalized()


static func _around_tower(at: Vector2, want: Vector2, centre: Vector2) -> Vector2:
	var to_c := centre - at
	var dist := to_c.length()
	var near := KEEP_OUT + 50.0
	if dist < 0.01 or dist >= near:
		return want
	var inward := to_c / dist
	if want.dot(inward) <= 0.0:
		return want
	var tangent := inward.orthogonal()
	if tangent.dot(want) < 0.0:
		tangent = -tangent
	return want.lerp(tangent, clampf((near - dist) / 50.0, 0.0, 1.0)).normalized()


func _keep_in(s: Shark) -> bool:
	var centre := tower()
	var off := s.pos - centre
	if off.length() < KEEP_OUT:
		s.pos = centre + (off.normalized() if off.length() > 0.01 else Vector2.RIGHT) * KEEP_OUT
	var sea := sea_rect()
	var clamped := s.pos.clamp(sea.position, sea.end)
	if clamped != s.pos:
		s.pos = clamped
		return true
	return false


func _wander_point(s: Shark, sea: Rect2, away := false) -> Vector2:
	var centre := tower()
	var best := sea.get_center()
	var best_score := -INF
	for i in 24:
		var p := Vector2(randf_range(sea.position.x, sea.end.x), randf_range(sea.position.y, sea.end.y))
		var d := p.distance_to(s.pos)
		var score := 0.0
		if p.distance_to(centre) < KEEP_OUT + 30.0:
			score -= 1000.0
		if Geometry2D.get_closest_point_to_segment(centre, s.pos, p).distance_to(centre) < KEEP_OUT + 10.0:
			score -= 300.0
		if away and p.distance_to(centre) < s.pos.distance_to(centre) + WANDER_MIN * 0.5:
			score -= 200.0
		if d < WANDER_MIN:
			score -= WANDER_MIN - d
		elif d > WANDER_MAX:
			score -= d - WANDER_MAX
		if score >= 0.0:
			return p
		if score > best_score:
			best_score = score
			best = p
	return best


func _spawn_point(sea: Rect2, taken: Array) -> Vector2:
	var centre := tower()
	var best := sea.get_center()
	var best_score := -INF
	for i in 24:
		var p := Vector2(randf_range(sea.position.x, sea.end.x), randf_range(sea.position.y, sea.end.y))
		var score := p.distance_to(centre) - KEEP_OUT - 60.0
		for t: Vector2 in taken:
			score = minf(score, p.distance_to(t) - 160.0)
		if score >= 0.0:
			return p
		if score > best_score:
			best_score = score
			best = p
	return best


func _follow(s: Shark, delta: float) -> void:
	if s.heard_at < 0.0:
		return
	if s.mode == Mode.LEAP:
		s.shown = leap_point(s, (lh.elapsed - s.since) / LEAP_TIME)
		return
	var goal := s.pos
	if s.mode == Mode.SWIM or s.mode == Mode.DIVE:
		goal += Vector2.from_angle(s.heading) * s.speed * clampf(lh.elapsed - s.heard_at, 0.0, 0.3)
	s.shown = s.shown.lerp(goal, 1.0 - exp(-12.0 * delta))


func _bite(s: Shark) -> void:
	if s.mode != Mode.LEAP or s.hp <= 0:
		if not s.bitten.is_empty():
			s.bitten = {}
		return
	var k: float = (lh.elapsed - s.since) / LEAP_TIME
	if k < BITE_FROM or k > 1.0:
		return
	var at: Vector2 = lh.to_local_pos(s.shown)
	for player in lh.living_players():
		var key: int = lh.key_of(player)
		if s.bitten.has(key):
			continue
		if player.global_position.distance_to(at) <= BITE_REACH + Boss.PLAYER_HALF:
			s.bitten[key] = true
			player.hurt_by(BITE_DAMAGE, at)


func _place_body(s: Shark) -> void:
	var out: bool = s.mode == Mode.LEAP and s.hp > 0 and not lh.is_defeated()
	if s.body != null and not is_instance_valid(s.body):
		s.body = null  # Cleared away with the wave's enemies.
	if s.body == null:
		if not out:
			return
		s.body = _make_body(s)
	if out:
		var k := clampf((lh.elapsed - s.since) / LEAP_TIME, 0.0, 1.0)
		s.body.position = lh.to_local_pos(s.shown) - Vector2(0, _height(k))
		var tilt := _tilt(k)
		s.body.rotation = tilt if cos(s.aim) >= 0.0 else -tilt
	if s.body.dormant == out:
		s.body.dormant = not out


func _make_body(s: Shark) -> Node2D:
	var b := SharkBody.new()
	b.boss = lh
	b.sharks = self
	b.shark_id = s.id
	b.part = -1
	b.radius = BODY_RADIUS
	b.box_size = BODY_BOX
	b.contact_damage = 0
	b.dormant = true
	b.position = lh.to_local_pos(s.shown)
	lh.add_child(b)
	return b


func on_hit(id: int, amount: int, source: Node) -> void:
	var s := _find(id)
	if s == null or not _alive(s) or s.hp <= 0:
		return
	s.hit_at = lh.elapsed
	if is_instance_valid(source) and source is Player:
		DamageStats.credit(source, mini(amount, s.hp))
		# Sharks can only be hit mid-leap.
		if amount >= s.hp and lh.game.challenges:
			lh.game.challenges.shark_killed(source)
	if lh.is_authority:
		hurt(s, amount)
	else:
		# Shown straight away; the host has the last word.
		s.hp = maxi(s.hp - amount, 0)
		_pending_hits[id] = _pending_hits.get(id, 0) + amount


func hurt(s: Shark, amount: int) -> void:
	if not _alive(s):
		return
	s.hp = maxi(s.hp - amount, 0)
	if s.hp == 0:
		_kill(s)


func _kill(s: Shark) -> void:
	var now: float = lh.elapsed
	s.fell = -1.0
	if s.mode == Mode.LEAP:
		s.fell = clampf((now - s.since) / LEAP_TIME, 0.0, 1.0)
		s.pos = leap_point(s, s.fell)
		s.shown = s.pos
	s.mode = Mode.DEAD
	s.since = now
	s.speed = 0.0
	s.prey = -1
	if not lh.is_defeated():
		sharks.append(_new_shark())


func take_hits() -> Array:
	var out := []
	for id in _pending_hits:
		out.append_array([id, _pending_hits[id]])
	_pending_hits = {}
	return out


func receive_hits(list: Array) -> void:
	for i in range(0, list.size() - 1, 2):
		var s := _find(int(list[i]))
		if s:
			hurt(s, int(list[i + 1]))


func state() -> Array:
	var list := []
	for s in sharks:
		list.append([s.pos.x, s.pos.y, s.heading, s.speed, s.mode, s.since, s.aim, s.reach,
			s.from.x, s.from.y, s.born, s.id, s.hp, s.fell])
	return list


## Matched up by id: a killed one's replacement is a new shark, and one the host
## has dropped goes.
func apply(list: Array) -> void:
	var known := {}
	for s in sharks:
		known[s.id] = s
	var heard: Array[Shark] = []
	for a: Array in list:
		if a.size() < 14:
			continue
		var s: Shark = known.get(int(a[11]))
		if s == null:
			s = Shark.new()
			s.id = int(a[11])
			s.hp = int(a[12])
			s.phase = randf() * TAU
			s.shown = Vector2(a[0], a[1])
		known.erase(s.id)
		heard.append(s)
		var hp := int(a[12])
		if hp < s.hp:
			s.hit_at = lh.elapsed  # Someone else's hit: it flashes here too.
		# Not back up just after one of our hits: the host hasn't heard yet.
		if hp < s.hp or lh.elapsed - s.hit_at > HIT_HOLD:
			s.hp = hp
		s.fell = float(a[13])
		s.pos = Vector2(a[0], a[1])
		s.heading = float(a[2])
		s.speed = float(a[3])
		s.mode = int(a[4])
		s.since = float(a[5])
		s.aim = float(a[6])
		s.reach = float(a[7])
		s.from = Vector2(a[8], a[9])
		s.born = float(a[10])
		s.heard_at = lh.elapsed
	for id in known:
		_drop(known[id])
	sharks = heard


func _draw_water() -> void:
	var c := _water
	var now: float = lh.elapsed
	for s in sharks:
		var at: Vector2 = lh.to_local_pos(s.shown).round()
		var t := now - s.since
		match s.mode:
			Mode.SWIM:
				var rise := clampf((now - s.born) / RISE_TIME, 0.0, 1.0)
				_paint_body(c, at, s.heading, rise)
				_paint_wake(c, at, s.heading, s.speed, now + s.phase, rise)
				_paint_fin(c, at, s.heading, rise, 0.0)
			Mode.TELL:
				var locked := t >= tell_time() - AIM_LOCK
				_paint_lane(c, at, s.aim, s.reach, t, locked)
				_paint_body(c, at, s.heading, 1.0)
				_paint_churn(c, at, now)
				_paint_fin(c, at, s.heading, 1.0, signf(sin(now * 60.0)))
			Mode.LEAP:
				var k := clampf(t / LEAP_TIME, 0.0, 1.0)
				_paint_splash(c, lh.to_local_pos(s.from).round(), t, 1.0)
				var lift := _height(k) / LEAP_HEIGHT
				_ellipse(c, at + Vector2(0, 1), Vector2(14.0 - 5.0 * lift, 3.0 - lift), Color(_ink, 0.35 - 0.12 * lift))
			Mode.DIVE:
				_paint_splash(c, at, t, 1.2)
				if t >= DIVE_TIME - RISE_TIME:
					var rise := (t - (DIVE_TIME - RISE_TIME)) / RISE_TIME
					_paint_body(c, at, s.heading, rise)
					_paint_fin(c, at, s.heading, rise, 0.0)
			Mode.DEAD:
				var down := t - (FALL_TIME if s.fell >= 0.0 else 0.0)
				_paint_splash(c, at, down, 1.4)
				if down >= 0.0:
					_paint_floating(c, at, s.aim, down, now + s.phase)


func _draw_air() -> void:
	for s in sharks:
		_paint_air(_air, s, Color.WHITE)
		if s.mode == Mode.LEAP and s.hp > 0 and s.hp < max_hp:
			var k := clampf((lh.elapsed - s.since) / LEAP_TIME, 0.0, 1.0)
			var at: Vector2 = lh.to_local_pos(s.shown) - Vector2(0, _height(k) + BAR_ABOVE)
			_paint_bar(_air, at.round(), float(s.hp) / max_hp)


func _draw_flash() -> void:
	for s in sharks:
		var t: float = lh.elapsed - s.hit_at
		if t < 0.0 or t >= HIT_FLASH_HOLD + HIT_FLASH_FADE:
			continue
		var fade := 1.0 - maxf(t - HIT_FLASH_HOLD, 0.0) / HIT_FLASH_FADE
		_paint_air(_flash, s, Color(1.0, 1.0, 1.0, fade))


func _paint_air(c: CanvasItem, s: Shark, tint: Color) -> void:
	var t: float = lh.elapsed - s.since
	var right := cos(s.aim) >= 0.0
	var tex: Texture2D
	var k: float
	var height: float
	var flip := 1.0
	if s.mode == Mode.LEAP:
		k = clampf(t / LEAP_TIME, 0.0, 1.0)
		height = _height(k)
		tex = LEAP_OPEN if k < CHOMP_AT else LEAP_SHUT
	elif s.mode == Mode.DEAD and s.fell >= 0.0 and t < FALL_TIME:
		var f := t / FALL_TIME
		k = s.fell
		height = _height(k) * (1.0 - f * f)
		tex = LEAP_SHUT
		flip = cos(PI * f)
	else:
		return
	var at: Vector2 = lh.to_local_pos(s.shown) - Vector2(0, height)
	var tilt := _tilt(k)
	c.draw_set_transform(at.round(), tilt if right else -tilt, Vector2(1.0 if right else -1.0, flip))
	c.draw_texture(tex, -(tex.get_size() / 2.0).floor(), tint)
	c.draw_set_transform(Vector2.ZERO)


static func _height(k: float) -> float:
	return LEAP_HEIGHT * 4.0 * k * (1.0 - k)


static func _tilt(k: float) -> float:
	return lerpf(-0.55, 0.45, k)


func _paint_floating(c: CanvasItem, at: Vector2, aim: float, t: float, bob: float) -> void:
	var sink := clampf((t - 0.5) / (FLOAT_TIME - 0.5), 0.0, 1.0)
	var size := LEAP_SHUT.get_size()
	var show := roundi((FLOAT_ROWS.y - FLOAT_ROWS.x) * (1.0 - sink))
	if show <= 0:
		return
	var foot := (at + Vector2(0, roundf(0.6 * sin(bob * 3.0)))).round()
	c.draw_set_transform(foot, 0.0, Vector2(1.0 if cos(aim) >= 0.0 else -1.0, -1.0))
	c.draw_texture_rect_region(LEAP_SHUT, Rect2(Vector2(-floorf(size.x / 2.0), 0), Vector2(size.x, show)),
		Rect2(0, FLOAT_ROWS.y - show, size.x, show), Color(1, 1, 1, 1.0 - 0.6 * sink))
	c.draw_set_transform(Vector2.ZERO)
	_ellipse(c, foot, Vector2(size.x * 0.4, 2.0), Color(_foam, 0.45 * (1.0 - sink)))


func _paint_bar(c: CanvasItem, at: Vector2, frac: float) -> void:
	var top := at - Vector2(roundf(BAR_WIDTH / 2.0), 1)
	c.draw_rect(Rect2(top - Vector2.ONE, Vector2(BAR_WIDTH + 2.0, 4)), Color.BLACK)
	c.draw_rect(Rect2(top, Vector2(BAR_WIDTH, 2)), Color(0.25, 0.08, 0.08))
	var fill := Color(1, 0.3, 0.25).lerp(Color(0.35, 1, 0.4), frac)
	c.draw_rect(Rect2(top, Vector2(maxf(roundf(BAR_WIDTH * frac), 1.0), 2)), fill)


static func _fin_texture(heading: float) -> Texture2D:
	var x := absf(cos(heading))
	var down := sin(heading) > 0.0
	if x > 0.82:
		return FIN_SIDE
	if x > 0.34:
		return FIN_QDOWN if down else FIN_QUP
	return FIN_EDOWN if down else FIN_EUP


func _paint_fin(c: CanvasItem, at: Vector2, heading: float, rise: float, shake: float) -> void:
	var tex := _fin_texture(heading)
	var size := tex.get_size()
	var show := roundi(size.y * clampf(rise, 0.0, 1.0))
	if show <= 0:
		return
	var foot := at + Vector2(shake, 1)
	c.draw_set_transform(foot, 0.0, Vector2(-1.0 if cos(heading) < 0.0 else 1.0, 1.0))
	c.draw_texture_rect_region(tex, Rect2(Vector2(-floorf(size.x / 2.0), -show), Vector2(size.x, show)),
		Rect2(0, 0, size.x, show))
	c.draw_set_transform(Vector2.ZERO)
	_ellipse(c, foot + Vector2(0, -1), Vector2(maxf(size.x * 0.45, 3.0), 1.5), Color(_foam, 0.5 * rise))


func _paint_body(c: CanvasItem, at: Vector2, heading: float, rise: float) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in BODY_OUTLINE:
		pts.append(at + v.rotated(heading))
	for i in range(BODY_OUTLINE.size() - 2, 0, -1):
		var v: Vector2 = BODY_OUTLINE[i]
		pts.append(at + Vector2(v.x, -v.y).rotated(heading))
	c.draw_colored_polygon(pts, Color(_ink, BODY_ALPHA * rise))


func _paint_wake(c: CanvasItem, at: Vector2, heading: float, speed: float, t: float, rise: float) -> void:
	var back := Vector2.from_angle(heading + PI)
	var side := back.orthogonal()
	var strength := clampf(speed / ROAM_SPEED, 0.3, 1.6) * rise
	var n := 6 + roundi(strength * 3.0)
	for i in n:
		var d := 4.0 + i * 2.6
		var spread := 3.0 + i * 1.2 + 0.6 * sin(t * 9.0 + i * 1.7)
		var a := (1.0 - float(i) / n) * 0.85 * minf(strength, 1.0)
		var dot := Vector2(2, 1) if i < 3 else Vector2.ONE
		for sgn in [-1.0, 1.0]:
			var p: Vector2 = (at + back * d + side * sgn * spread).round()
			c.draw_rect(Rect2(p, dot), Color(_foam, a))


func _paint_churn(c: CanvasItem, at: Vector2, now: float) -> void:
	for i in 10:
		var a := i * TAU / 10.0 + now * 5.0
		var r := 7.0 + 2.0 * sin(now * 23.0 + i * 2.3)
		var p := (at + Vector2(cos(a) * r, sin(a) * r * 0.5)).round()
		c.draw_rect(Rect2(p, Vector2.ONE), Color(_foam, 0.75))
	_ellipse(c, at, Vector2(9.0, 3.5), Color(_foam, 0.22))


func _paint_lane(c: CanvasItem, at: Vector2, aim: float, length: float, t: float, locked: bool) -> void:
	var half := LANE_HALF
	c.draw_set_transform(at, aim)
	var wash := PackedVector2Array([
		Vector2(0.0, -half), Vector2(length - half, -half), Vector2(length, 0.0),
		Vector2(length - half, half), Vector2(0.0, half), Vector2(half, 0.0),
	])
	c.draw_colored_polygon(wash, LANE_LOCKED_COLOR if locked else LANE_COLOR)
	var speed := CHEVRON_LOCKED_SPEED if locked else CHEVRON_SPEED
	var size := Vector2(CHEVRON.get_size())
	var x := fposmod(t * speed, CHEVRON_GAP)
	while x < length:
		var fade := clampf(minf(x, length - x) / CHEVRON_FADE, 0.0, 1.0)
		if fade > 0.0:
			c.draw_texture(CHEVRON, Vector2(roundf(x - size.x / 2.0), -floorf(size.y / 2.0)),
				Color(1.0, 1.0, 1.0, fade))
		x += CHEVRON_GAP
	c.draw_set_transform(Vector2.ZERO)


func _paint_splash(c: CanvasItem, at: Vector2, t: float, size: float) -> void:
	if t < 0.0 or t > SPLASH_TIME:
		return
	var k := t / SPLASH_TIME
	var fade := 1.0 - k
	var r := (5.0 + 13.0 * k) * size
	var ring := PackedVector2Array()
	for i in 17:
		var a := i * TAU / 16.0
		ring.append(at + Vector2(cos(a) * r, sin(a) * r * 0.45))
	c.draw_polyline(ring, Color(_foam, 0.7 * fade), 1.0)
	for i in 9:
		var dir := Vector2.from_angle(i * TAU / 9.0 + 0.5 * sin(i * 3.7))
		var out := (3.0 + 15.0 * k) * size
		var up := 12.0 * size * 4.0 * k * (1.0 - k)
		var p := (at + Vector2(dir.x * out, dir.y * out * 0.45 - up)).round()
		c.draw_rect(Rect2(p, Vector2.ONE), Color(_foam, 0.9 * fade))
	_ellipse(c, at, Vector2(6.0, 2.5) * size, Color(_foam, 0.4 * fade))


static func _ellipse(c: CanvasItem, at: Vector2, half: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(at + Vector2.from_angle(i * TAU / 12.0) * half)
	c.draw_colored_polygon(pts, color)
