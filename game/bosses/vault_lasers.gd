extends RefCounted
## Every squad's copy runs its own corridor round its own keypad, hurting only
## its own players, so none of it goes over the network.

const CORRIDOR_WIDTH := 64.0
const CORRIDOR_REACH := Vector2(160.0, 256.0)
## So there's room to walk round its far end and in: a player's centre gets 13 px
## from the edge and has to stay TOUCH clear of the beam's end, and this leaves a
## player's width spare.
const ENTRY_GAP := 48.0
const DAMAGE := 1
const TOUCH := 8.0
const WARN_FLASH := 6.0
const WARN_FLASH_END := 10.0

const ActTheme := preload("res://game/visuals/act_theme.gd")

## A warning is paler than a live beam, so the two are easy to tell apart.
const BEAM := Color(1.0, 0.0, 0.0)
const BEAM_GLOW := Color(1.0, 0.0, 0.0, 0.45)
const WARN := Color(1.0, 0.45, 0.45)
const POST := Color(0.25, 0.27, 0.3)
const POST_DARK := Color(0.12, 0.13, 0.15)

var vault: Node2D
var beams: Array = []
var active := false


func _init(owner_vault: Node2D) -> void:
	vault = owner_vault


func build(keypad: Vector2, out: Vector2, map: Rect2, back := 0.0) -> void:
	var side := out.orthogonal()
	var wall := keypad - out * back
	var room := room_out(wall, out, map)
	var reach := minf(randf_range(CORRIDOR_REACH.x, CORRIDOR_REACH.y), room - ENTRY_GAP)
	beams.clear()
	if reach <= 0.0:
		return
	for s in [-1.0, 1.0]:
		var start: Vector2 = wall + side * s * CORRIDOR_WIDTH / 2.0
		beams.append([start.clamp(map.position, map.end),
			(start + out * reach).clamp(map.position, map.end)])


static func room_out(from: Vector2, out: Vector2, map: Rect2) -> float:
	if out.x > 0.5:
		return map.end.x - from.x
	if out.x < -0.5:
		return from.x - map.position.x
	if out.y > 0.5:
		return map.end.y - from.y
	return from.y - map.position.y


func clear() -> void:
	beams.clear()
	active = false


func set_active(on: bool) -> void:
	active = on and not beams.is_empty()


func tick() -> void:
	if not active:
		return
	vault.laser_hurt(func(p: Vector2) -> bool:
		for beam: Array in beams:
			if touches(beam[0], beam[1], p):
				return true
		return false)


static func touches(a: Vector2, b: Vector2, pos: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(pos, a, b).distance_to(pos) <= TOUCH


static func line_across(through: Vector2, angle: float, rect: Rect2) -> PackedVector2Array:
	var dir := Vector2.from_angle(angle)
	var t0 := -INF
	var t1 := INF
	for axis in 2:
		var d := dir[axis]
		var lo := rect.position[axis] - through[axis]
		var hi := rect.end[axis] - through[axis]
		if absf(d) < 0.0001:
			if lo > 0.0 or hi < 0.0:
				return PackedVector2Array()
			continue
		t0 = maxf(t0, minf(lo / d, hi / d))
		t1 = minf(t1, maxf(lo / d, hi / d))
	if t0 > t1:
		return PackedVector2Array()
	return PackedVector2Array([through + dir * t0, through + dir * t1])


func draw(c: CanvasItem, now: float) -> void:
	if not active:
		return
	for beam: Array in beams:
		draw_beam(c, beam[0], beam[1], now)
		for end: Vector2 in beam:
			var box := Rect2(end - Vector2(3, 3), Vector2(6, 6))
			# The posts are steel, graded with the act's art; the beams are
			# light, left as they are.
			c.draw_rect(box, ActTheme.grade(POST))
			c.draw_rect(box, ActTheme.grade(POST_DARK), false, 1.0)
			c.draw_circle(end, 1.5, BEAM)


static func draw_beam(c: CanvasItem, a: Vector2, b: Vector2, now: float, width := 1.0) -> void:
	var glow := Color(BEAM_GLOW, BEAM_GLOW.a + 0.1 * sin(now * 20.0))
	c.draw_line(a, b, glow, width + 4.0)
	c.draw_line(a, b, BEAM, width)


static func draw_warning(c: CanvasItem, a: Vector2, b: Vector2, k: float, _left: float,
		now: float) -> void:
	var rate := lerpf(WARN_FLASH, WARN_FLASH_END, k)
	var lit := fposmod(now * rate, 1.0) < 0.5
	c.draw_line(a, b, Color(WARN, 0.25 if lit else 0.08), 3.0)
	c.draw_line(a, b, Color(WARN, 0.9 if lit else 0.25), 1.0)
