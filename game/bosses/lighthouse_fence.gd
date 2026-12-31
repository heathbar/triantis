extends RefCounted
## The Lighthouse's shield (game/bosses/lighthouse.gd): a ring of LOGS
## mooring logs standing in the water round it, RADIUS out (past its rocks
## and dock). The logs never move round the ring: the ones in front of it
## (within its shield arc of where it faces) rise out of the water and the
## rest sink, so as it turns, logs come up at one end of the shield while
## logs at the other end go down. All of them sink while it vents or reels.
##
## A log at least UP of the way out of the water stops shots, piercing ones
## too (it's a collision shape on `body`, a BossBody that blocks_shots and
## whose hits the Lighthouse throws away) and stops players: a player
## inside the ring behind a rising log, or pressing against one from
## outside, is pushed straight out from the Lighthouse at PUSH_SPEED until
## they're clear of the ring (push()).
## Enemies ignore the logs.
##
## Each copy of the game raises its own logs from the shared facing, so
## nothing here is sent between squads.

const BossBody := preload("res://game/bosses/boss_body.gd")
## The log, standing on end (cut out of the user's assets/ocean/boss/log.png).
const LOG_TEXTURE := preload("res://assets/ocean/boss/fence-log.png")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")

const LOGS := 24
## From the Lighthouse's centre to the foot of each log.
const RADIUS := 88.0
## A log's half width, for shots and players.
const REACH := 12.0
## How much of a player has to clear a log (less than Boss.PLAYER_HALF: the
## logs are round, so their sprite can overlap a little).
const PLAYER_REACH := 9.0
## Seconds for a log to rise all the way (or sink).
const RISE_TIME := 0.3
## Pixels of log above the water when it's all the way up.
const SHOW := 30.0
## How far up a log has to be to block anything.
const UP := 0.5
const PUSH_SPEED := 320.0
## Its BossBody's part number (the Lighthouse's own body is 0).
const PART := 1

## How far out of the water each log is, 0..1.
var heights := PackedFloat32Array()
## The logs' collision shapes, as a BossBody (null until setup()).
var body: BossBody
var _shapes: Array[CollisionShape2D] = []


func _init() -> void:
	heights.resize(LOGS)


## Puts the logs' collision body in `boss` round `centre` (world position,
## which is also `boss`'s local position: bosses sit at the origin).
func setup(boss: Node, centre: Vector2) -> void:
	body = BossBody.new()
	body.boss = boss
	body.part = PART
	body.radius = 1.0  # Blasts reach for the Lighthouse itself, not the ring.
	body.contact_damage = 0
	body.blocks_shots = true  # Even piercing ones (the Mage's orbs) stop at a log.
	body.position = centre
	boss.add_child(body)
	# Its own round shape is replaced by one per log.
	var own := body.get_node_or_null("CollisionShape2D")
	if own:
		own.free()
	for i in LOGS:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = REACH
		shape.shape = circle
		shape.position = offset(i)
		shape.disabled = true
		body.add_child(shape)
		_shapes.append(shape)


static func log_angle(i: int) -> float:
	return i * TAU / LOGS


## Log `i`'s foot, from the centre.
static func offset(i: int) -> Vector2:
	return Vector2.from_angle(log_angle(i)) * RADIUS


## The log nearest the direction `angle` (radians).
static func nearest(angle: float) -> int:
	return posmod(roundi(angle / (TAU / LOGS)), LOGS)


func is_up(i: int) -> bool:
	return heights[i] >= UP


## Hits coming from direction `angle` are blocked.
func shields(angle: float) -> bool:
	return is_up(nearest(angle))


## Raises the logs within `arc` of `facing` (all sink unless `raised`).
func tick(delta: float, facing: float, arc: float, raised: bool) -> void:
	var step := delta / RISE_TIME
	for i in LOGS:
		var want := 0.0
		if raised and absf(wrapf(log_angle(i) - facing, -PI, PI)) <= arc + 0.001:
			want = 1.0
		heights[i] = move_toward(heights[i], want, step)
		if i < _shapes.size():
			var off := not is_up(i)
			if _shapes[i].disabled != off:
				_shapes[i].set_deferred("disabled", off)


## The risen log a hit at `at` (world) landed on, or -1.
func log_hit(centre: Vector2, at: Vector2) -> int:
	var k := nearest(centre.angle_to_point(at))
	for j in [k, posmod(k - 1, LOGS), posmod(k + 1, LOGS)]:
		if is_up(j) and (centre + offset(j)).distance_to(at) <= REACH + 6.0:
			return j
	return -1


## A player at `off` from the centre (`r` its length) is behind or against
## a risen log.
func _blocks(off: Vector2, r: float) -> bool:
	var k := nearest(off.angle())
	if r < RADIUS and is_up(k):
		return true
	for j in [k, posmod(k - 1, LOGS), posmod(k + 1, LOGS)]:
		if is_up(j) and off.distance_to(offset(j)) < REACH + PLAYER_REACH:
			return true
	return false


## Pushes `players` (Node2Ds) behind or against a risen log out from
## `centre`, until they're clear of the ring.
func push(players: Array, centre: Vector2, delta: float) -> void:
	var clear := RADIUS + REACH + PLAYER_REACH
	for p: Node2D in players:
		var off := p.global_position - centre
		var r := off.length()
		if r >= clear or r < 0.01 or not _blocks(off, r):
			continue
		p.global_position = centre + off / r * minf(r + PUSH_SPEED * delta, clear)
		if p.has_method("stay_in_bounds"):
			p.stay_in_bounds()


# --- Drawing ------------------------------------------------------------------------

## Draws the logs above the water on `c` round `centre` (in c's
## coordinates): the back row (north of the centre: drawn over players,
## who can only be beyond them) or the front row (under players), each from
## the back forwards.
func draw(c: CanvasItem, centre: Vector2, back: bool, tint := Color.WHITE) -> void:
	var order: Array[int] = []
	for i in LOGS:
		if heights[i] > 0.0 and (offset(i).y < -0.5) == back:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return offset(a).y < offset(b).y)
	for i in order:
		draw_log(c, (centre + offset(i)).round(), heights[i], tint)


## The logs' shadows: under the Lighthouse, the players and every log.
func draw_shadows(c: CanvasItem, centre: Vector2) -> void:
	for i in LOGS:
		draw_log_shadow(c, (centre + offset(i)).round(), heights[i])


## One log's, `h` of the way out of the water: fainter the lower it is.
static func draw_log_shadow(c: CanvasItem, foot: Vector2, h: float) -> void:
	if h <= 0.0:
		return
	var cast := SunShadows.actor_shadow(Vector2i(LOG_TEXTURE.get_width(), int(SHOW)))
	c.draw_texture(cast[0], foot + cast[1], Color(ActTheme.shadow_ink(), h))


## One log `h` of the way out of the water with its foot at `foot`, and
## foam round it (churning while it moves).
static func draw_log(c: CanvasItem, foot: Vector2, h: float, tint := Color.WHITE) -> void:
	var show := roundi(SHOW * clampf(h, 0.0, 1.0))
	if show <= 0:
		return
	var w := LOG_TEXTURE.get_width()
	c.draw_texture_rect_region(LOG_TEXTURE, Rect2(foot + Vector2(-floori(w / 2.0), -show),
		Vector2(w, show)), Rect2(0, 0, w, show), tint)
	var churn := 4.0 * h * (1.0 - h)
	_ellipse(c, foot + Vector2(0, -1), Vector2(w * 0.6 + 3.0 * churn, 2.5 + churn),
		ActTheme.grade(Color(0.85, 0.95, 1.0, (0.35 + 0.45 * churn) * tint.a)))


static func _ellipse(c: CanvasItem, at: Vector2, half: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(at + Vector2.from_angle(i * TAU / 12.0) * half)
	c.draw_colored_polygon(pts, color)
