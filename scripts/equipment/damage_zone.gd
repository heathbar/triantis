extends Deployable
## A patch of ground that hurts enemies standing in it, every `tick` seconds.
## Used by two items (scripts/equipment.gd):
##   Spike Trap    - a square `size` pixels across: steady damage each tick,
##                   and enemies on it move at `slow` x their speed.
##   Corrosive Goo - wider, starts weak but each tick an enemy stays in it
##                   does `ramp` more damage to it (it builds back up from
##                   nothing if the enemy leaves).

const ActTheme := preload("res://scripts/act_theme.gd")
const TideLook := preload("res://scripts/braid/tide_looks/tide_look.gd")
const OozeLook := preload("res://scripts/braid/tide_looks/ooze_look.gd")

const SPIKE_COLOR := Color(0.75, 0.75, 0.8)
## The plain goo, if the junkyard's tide art is missing.
const GOO_COLOR := Color(0.45, 0.9, 0.15)
## The hazard sign in the middle of the goo.
const GOO_TEXTURE := preload("res://assets/weapons/equipment/corrosive.png")
## The goo is the junkyard tide's ooze, whatever act is on (art and numbers:
## ooze_look.gd's body, minus the front's lip): a disc of this many sides,
## its rim wobbling in by up to GOO_WOBBLE px, with a thin dark edge.
const GOO_SIDES := 48
const GOO_WOBBLE := 2.0
const GOO_RIM := Color(0.1, 0.2, 0.03, 0.75)
## Popping bubbles: about one per this much area (px^2), and some of them
## give off vapour.
const GOO_BUBBLE_AREA := 420.0
const GOO_MAX_BUBBLES := 40
## Seconds an enemy stays slowed after stepping off the spikes.
const SLOW_LINGER := 0.25

var _tick_timer := 0.0
## Enemy instance id -> ticks it's spent inside in a row (goo).
var _exposure := {}
var _anim := 0.0
## Goo: bubble spots (unit disc) and hashes, for the look.
var _bubbles := []
## Goo: the junkyard tide's art (see _load_goo_art); empty if it's missing.
var _sludge: Texture2D
var _layers: Array = []
var _pops: Array = []
var _vapour: Array = []


func _ready() -> void:
	super()
	for i in GOO_MAX_BUBBLES:
		_bubbles.append([Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.85,
			randi() & 0x7fffffff])
	if kind == "corrosive_goo":
		_load_goo_art()


func _load_goo_art() -> void:
	var body := ActTheme.theme_environment_options("junkyard", "tide-body")
	if body.is_empty():
		return
	_sludge = body[0]
	_layers = ActTheme.theme_environment_options("junkyard", "tide-layer")
	_pops = ActTheme.theme_environment_options("junkyard", "tide-bubble")
	_vapour = ActTheme.theme_environment_options("junkyard", "tide-smoke").duplicate()
	_vapour.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() > b.get_width())


func _ghost_tick(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _tick(delta: float) -> void:
	_anim += delta
	if stats.has("slow"):
		for enemy in _enemies_inside():
			if enemy.has_method("apply_slow"):
				enemy.apply_slow(stats["slow"], SLOW_LINGER)
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = stats["tick"]
		_hurt()
	queue_redraw()


func _hurt() -> void:
	var ramp := int(stats.get("ramp", 0))
	var still_inside := {}
	for enemy in _enemies_inside():
		var id := enemy.get_instance_id()
		var ticks: int = _exposure.get(id, 0)
		still_inside[id] = ticks + 1
		BossBody.deal(enemy, int(stats["damage"]) + ramp * ticks, credit(), Vector2.ZERO,
			global_position, true)
	_exposure = still_inside


## Enemies touching the zone: the square (spikes) or the circle (goo).
func _enemies_inside() -> Array[Node2D]:
	if not stats.has("size"):
		return enemies_within(global_position, stats["radius"])
	var half: float = stats["size"] / 2.0
	var found: Array[Node2D] = []
	for enemy in enemies_within(global_position, INF):
		var reach := half + half_extent(enemy)
		var offset := enemy.global_position - global_position
		if absf(offset.x) <= reach and absf(offset.y) <= reach:
			found.append(enemy)
	return found


func _draw() -> void:
	if kind == "corrosive_goo":
		_draw_goo(stats.get("radius", 0.0))
	else:
		_draw_spikes(stats.get("size", 0.0) / 2.0)


func _draw_spikes(half: float) -> void:
	var square := Rect2(-half, -half, half * 2.0, half * 2.0)
	draw_rect(square, Color(0.2, 0.18, 0.15, 0.55))
	draw_rect(square, Color(0.1, 0.1, 0.1, 0.8), false, 1.0)
	# A grid of little spikes, every other row shifted half a step.
	var count := maxi(int(half * 2.0 / 14.0), 1)
	var step := half * 2.0 / count
	for row in count:
		for col in count:
			var at := Vector2(-half + (col + 0.5) * step, -half + (row + 0.5) * step)
			if row % 2 == 1:
				at.x += step / 4.0
			else:
				at.x -= step / 4.0
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-3, 2), at + Vector2(3, 2), at + Vector2(0, -4),
			]), SPIKE_COLOR)
	draw_time_ring(half * sqrt(2.0) + 2.0, Color(1, 1, 1, 0.5), 1.0)


func _draw_goo(radius: float) -> void:
	if _sludge == null:
		_draw_plain_goo(radius)
	else:
		_draw_ooze(radius)
	draw_centered(GOO_TEXTURE)
	draw_time_ring(radius + 2.0, Color(1, 1, 1, 0.5), 1.0)


## The tide's ooze body in a disc: sludge, the pulsing bubble layer and the
## creeping swirls, all laid on world-aligned like the tide's (so goo
## dropped in the junkyard tide lines up with it), then bubbles swelling and
## popping, and vapour rising off some of them.
func _draw_ooze(radius: float) -> void:
	var disc := PackedVector2Array()
	for i in GOO_SIDES:
		var angle := TAU * i / GOO_SIDES
		var wobble := GOO_WOBBLE * (0.5 + 0.5 * sin(angle * 5.0 + _anim * 0.7))
		disc.append(Vector2.from_angle(angle) * (radius - wobble))
	var world := disc.duplicate()
	for i in world.size():
		world[i] += global_position
	_ooze_layer(disc, world, _sludge, TideLook.BODY_TINT)
	if _layers.size() > 0:
		var pulse := 0.55 + 0.45 * sin(_anim * OozeLook.BUBBLE_PULSE)
		_ooze_layer(disc, world, _layers[0], Color(1, 1, 1, pulse), Vector2(0.0, -2.0) * _anim)
	if _layers.size() > 1:
		_ooze_layer(disc, world, _layers[1], Color(1, 1, 1, 0.7), OozeLook.SWIRL_DRIFT * _anim)
	var closed := disc.duplicate()
	closed.append(disc[0])
	draw_polyline(closed, GOO_RIM, 1.0)
	var count := clampi(int(PI * radius * radius / GOO_BUBBLE_AREA), 4, _bubbles.size())
	for i in count:
		var at: Vector2 = _bubbles[i][0] * radius
		var h: int = _bubbles[i][1]
		_pop(at, h)
		if (h >> 9) % 4 == 0:
			_rise(at, h)


func _ooze_layer(disc: PackedVector2Array, world: PackedVector2Array, texture: Texture2D,
		color: Color, shift := Vector2.ZERO) -> void:
	draw_colored_polygon(disc, color, TideLook.world_uvs(world, texture, shift), texture)


## A bubble swelling and popping at `at` (as the tide's, ooze_look.gd's _pop).
func _pop(at: Vector2, h: int) -> void:
	if _pops.is_empty():
		return
	var life := OozeLook.BUBBLE_LIFE * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(_anim / life + float((h >> 7) % 100) / 100.0, 1.0)
	if phase >= OozeLook.BUBBLE_SHOW:
		return
	var tex: Texture2D = _pops[mini(int(phase / OozeLook.BUBBLE_SHOW * _pops.size()), _pops.size() - 1)]
	draw_texture(tex, (at - tex.get_size() / 2.0).floor())


## Vapour rising off `at` and thinning out (as the tide's, tide_look.gd's
## rising, without the drift a moving front gives it).
func _rise(at: Vector2, h: int) -> void:
	if _vapour.is_empty():
		return
	var life := OozeLook.VAPOUR_LIFE * (0.8 + 0.4 * float((h >> 2) % 10) / 10.0)
	var phase := fposmod(_anim / life + float((h >> 5) % 100) / 100.0, 1.0)
	var age := phase * life
	var tex: Texture2D = _vapour[clampi(int((1.0 - phase) * _vapour.size()), 0, _vapour.size() - 1)]
	var spot := at + Vector2(sin(age * 1.6 + h) * 3.0, -4.0 - age * OozeLook.VAPOUR_RISE)
	var color := Color(1, 1, 1, OozeLook.VAPOUR_ALPHA * minf(phase * 5.0, 1.0) * (1.0 - phase))
	draw_texture(tex, (spot - tex.get_size() / 2.0).floor(), color)


## The old drawn look: a see-through green pool with bubbles.
func _draw_plain_goo(radius: float) -> void:
	var color := GOO_COLOR
	color.a = 0.35
	draw_circle(Vector2.ZERO, radius, color)
	color.a = 0.25
	draw_circle(Vector2(radius * 0.2, -radius * 0.15), radius * 0.6, color)
	for i in 9:
		var b: Array = _bubbles[i]
		var size := 2.0 + 1.6 * sin(_anim * 3.0 + float(b[1] % 628) / 100.0)
		var bubble := GOO_COLOR.lightened(0.3)
		bubble.a = 0.6
		draw_circle(b[0] * radius, maxf(size, 1.0), bubble)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(0.25, 0.6, 0.05, 0.8), 1.0)
