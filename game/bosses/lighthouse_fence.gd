extends RefCounted
## While the Lighthouse aims, the logs stay where they are: it can turn faster
## than they could travel, so logs rise at one end of the shield while others
## sink at the other. Once its lamp is loose the whole ring goes round with it
## (`turn`). Each copy of the game raises its own logs from the shared facing, so
## nothing here is sent between squads.

const BossBody := preload("res://game/bosses/boss_body.gd")
const LOG_TEXTURE := preload("res://assets/ocean/boss/fence-log.png")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")

const LOGS := 24
const RADIUS := 88.0
const REACH := 12.0
## Less than Boss.PLAYER_HALF: the logs are round, so their sprite can overlap a
## little.
const PLAYER_REACH := 9.0
const RISE_TIME := 0.3
const SHOW := 30.0
const UP := 0.5
const PUSH_SPEED := 320.0
const PART := 1

var heights := PackedFloat32Array()
var turn := 0.0:
	set(value):
		if turn == value:
			return
		turn = value
		for i in _shapes.size():
			_shapes[i].position = at(i)
var body: BossBody
var _shapes: Array[CollisionShape2D] = []


func _init() -> void:
	heights.resize(LOGS)


## Bosses sit at the origin, so the world position is also `boss`'s local
## position.
func setup(boss: Node, centre: Vector2) -> void:
	body = BossBody.new()
	body.boss = boss
	body.part = PART
	body.radius = 1.0  # Blasts reach for the Lighthouse itself, not the ring.
	body.contact_damage = 0
	body.blocks_shots = true  # Even piercing ones (the Mage's orbs) stop at a log.
	body.position = centre
	boss.add_child(body)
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


static func offset(i: int) -> Vector2:
	return Vector2.from_angle(log_angle(i)) * RADIUS


func at(i: int) -> Vector2:
	return offset(i).rotated(turn)


func nearest(angle: float) -> int:
	return posmod(roundi((angle - turn) / (TAU / LOGS)), LOGS)


func is_up(i: int) -> bool:
	return heights[i] >= UP


func shields(angle: float) -> bool:
	return is_up(nearest(angle))


func tick(delta: float, facing: float, arc: float, raised: bool) -> void:
	var step := delta / RISE_TIME
	for i in LOGS:
		var want := 0.0
		if raised and absf(wrapf(log_angle(i) + turn - facing, -PI, PI)) <= arc + 0.001:
			want = 1.0
		heights[i] = move_toward(heights[i], want, step)
		if i < _shapes.size():
			var off := not is_up(i)
			if _shapes[i].disabled != off:
				_shapes[i].set_deferred("disabled", off)


func log_hit(centre: Vector2, spot: Vector2) -> int:
	var k := nearest(centre.angle_to_point(spot))
	for j in [k, posmod(k - 1, LOGS), posmod(k + 1, LOGS)]:
		if is_up(j) and (centre + at(j)).distance_to(spot) <= REACH + 6.0:
			return j
	return -1


func _blocks(off: Vector2, r: float) -> bool:
	var k := nearest(off.angle())
	if r < RADIUS and is_up(k):
		return true
	for j in [k, posmod(k - 1, LOGS), posmod(k + 1, LOGS)]:
		if is_up(j) and off.distance_to(at(j)) < REACH + PLAYER_REACH:
			return true
	return false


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


## The back row is drawn over players, who can only be beyond it.
func draw(c: CanvasItem, centre: Vector2, back: bool, tint := Color.WHITE) -> void:
	var order: Array[int] = []
	for i in LOGS:
		if heights[i] > 0.0 and (at(i).y < -0.5) == back:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return at(a).y < at(b).y)
	for i in order:
		draw_log(c, (centre + at(i)).round(), heights[i], tint)


## Under the Lighthouse, the players and every log.
func draw_shadows(c: CanvasItem, centre: Vector2) -> void:
	for i in LOGS:
		draw_log_shadow(c, (centre + at(i)).round(), heights[i])


static func draw_log_shadow(c: CanvasItem, foot: Vector2, h: float) -> void:
	if h <= 0.0:
		return
	var cast := SunShadows.actor_shadow(Vector2i(LOG_TEXTURE.get_width(), int(SHOW)))
	c.draw_texture(cast[0], foot + cast[1], Color(ActTheme.shadow_ink(), h))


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
