extends Deployable
## A patch of ground that hurts enemies standing in it, every `tick` seconds.
## Used by two items (game/equipment/equipment.gd):
##   Spike Trap    - a square `size` pixels across: steady damage each tick,
##                   and enemies on it move at `slow` x their speed.
##   Corrosive Goo - wider, starts weak but each tick an enemy stays in it
##                   does `ramp` more damage to it (it builds back up from
##                   nothing if the enemy leaves).

const ModArt := preload("res://game/class_mods/mod_art.gd")

const SPIKE_COLOR := Color(0.75, 0.75, 0.8)
## Both lie on the ground: under walls, players and enemies, over the floor
## and its decals (walls are at 0, so walls cut cleanly through the goo).
const GROUND_Z := -7
## The hazard sign in the middle of the goo.
const GOO_TEXTURE := preload("res://assets/weapons/equipment/corrosive.png")

## Corrosive Goo: a see-through film of toxic yellow acid (not the junkyard
## tide's lime ooze) splashed on the floor, with a bright rim on the hurt
## circle and a dark line just inside it. The bits on it are art from
## pixel-art/class-mod-fx/build.py (acid_*).
const ACID_FILM := Color(0.9, 0.92, 0.22, 0.14)
## A wetter band just inside the rim, where the film is deepest.
const ACID_BAND := Color(0.9, 0.92, 0.22, 0.16)
const ACID_BAND_WIDTH := 4.0
const ACID_RIM := Color(0.97, 0.98, 0.52, 0.9)
const ACID_RIM_DARK := Color(0.36, 0.37, 0.06, 0.55)
## The rim: this many sides, wobbling in by up to GOO_WOBBLE px, with splash
## fingers poking out (one per GOO_FINGER_EVERY px of rim, 4..14 of them,
## up to GOO_FINGER_REACH px) and droplets flung past them.
const GOO_SIDES := 72
const GOO_WOBBLE := 2.0
const GOO_FINGER_EVERY := 36.0
const GOO_FINGER_REACH := 7.0
## Popping bubbles: about one per this much area (px^2), and some of them
## give off fumes. Seconds per bubble (swell, pop, spatter).
const GOO_BUBBLE_AREA := 420.0
const GOO_MAX_BUBBLES := 40
const BUBBLE_LIFE := 1.1
const FUME_LIFE := 1.4
## Etched floor: a patch per this much area, eaten in over the goo's first
## 70% of time, staying ETCH_LINGER s after it's gone.
const ETCH_AREA := 650.0
const ETCH_MAX := 30
const ETCH_LINGER := 1.6
## Glossy slicks drifting on the film.
const SHEEN_AREA := 2400.0
## The goo fades out over its last this many seconds.
const GOO_FADE := 0.6
## Enemies that have soaked this many ticks or more fizz harder, up to
## SOAK_MAX_BUBBLES bubbles round their feet.
const SOAK_FIZZ := 2
const SOAK_MAX_BUBBLES := 5
## Seconds an enemy stays slowed after stepping off the spikes.
const SLOW_LINGER := 0.25

var _tick_timer := 0.0
## Enemy instance id -> ticks it's spent inside in a row (goo).
var _exposure := {}
## Goo: [enemy, ticks] for enemies soaking in it, for the fizz.
var _soaked: Array = []
var _anim := 0.0
## Goo: bubble spots (unit disc) and hashes, for the look.
var _bubbles := []
## Goo look, made once: the rim outline, droplets [pos, variant, angle],
## etched patches [pos, variant, appears at (0..1 of its time), flip], and
## sheen slicks [pos, variant, phase].
var _edge := PackedVector2Array()
var _drops: Array = []
var _etches: Array = []
var _sheens: Array = []


func _ready() -> void:
	super()
	for i in GOO_MAX_BUBBLES:
		_bubbles.append([Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.85,
			randi() & 0x7fffffff])
	z_index = GROUND_Z
	if kind == "corrosive_goo":
		_shape_goo(stats.get("radius", 0.0))


## Lays out the goo's splash once: a wobbly rim with splash fingers,
## droplets past them, etched patches and sheen slicks.
func _shape_goo(radius: float) -> void:
	if radius <= 0.0:
		return
	var fingers := []
	for i in clampi(int(TAU * radius / GOO_FINGER_EVERY), 4, 14):
		fingers.append([randf() * TAU, randf_range(3.0, GOO_FINGER_REACH), randf_range(0.04, 0.09)])
	var phase := randf() * TAU
	for i in GOO_SIDES:
		var angle := TAU * i / GOO_SIDES
		var r := radius - GOO_WOBBLE * (0.5 + 0.5 * sin(angle * 7.0 + phase))
		for f: Array in fingers:
			var off: float = absf(wrapf(angle - f[0], -PI, PI)) / f[2]
			if off < 1.0:
				r = maxf(r, radius + f[1] * (1.0 - off * off))
		_edge.append(Vector2.from_angle(angle) * r)
	# Droplets: one or two past each finger, a few loose round the rim.
	for f: Array in fingers:
		for j in randi_range(1, 2):
			var a: float = f[0] + randf_range(-0.05, 0.05)
			var d: float = radius + f[1] + randf_range(3.0, 9.0) + j * 4.0
			_drops.append([Vector2.from_angle(a) * d, randi() % 4, a])
	for i in int(radius / 12.0):
		var a := randf() * TAU
		_drops.append([Vector2.from_angle(a) * (radius + randf_range(2.0, 6.0)), randi() % 3, a])
	var area := PI * radius * radius
	for i in clampi(int(area / ETCH_AREA), 4, ETCH_MAX):
		_etches.append([Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius * 0.88,
			randi() % 4, randf() * 0.7, randf() < 0.5])
	for i in clampi(int(area / SHEEN_AREA), 2, 8):
		_sheens.append([Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius * 0.75,
			randi() % 3, randf() * TAU])


## Goo: leaves its etched floor behind for a moment as it goes.
func expire() -> void:
	if kind == "corrosive_goo" and not is_queued_for_deletion() and get_parent():
		var linger := EtchLinger.new()
		linger.etches = _etches_now()
		linger.position = position
		linger.z_index = z_index
		get_parent().add_child(linger)
	super()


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
	_soaked.clear()
	for enemy in _enemies_inside():
		var id := enemy.get_instance_id()
		var ticks: int = _exposure.get(id, 0)
		still_inside[id] = ticks + 1
		if ticks + 1 >= SOAK_FIZZ:
			_soaked.append([enemy, ticks + 1])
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
	if _edge.is_empty():
		return
	var fade := clampf((duration - _age) / GOO_FADE, 0.0, 1.0) if duration > 0.0 else 1.0
	# The floor eaten away underneath, seen through the film.
	_draw_etches(_etches_now(), fade)
	var film := ACID_FILM
	film.a *= fade
	draw_colored_polygon(_edge, film)
	var band := PackedVector2Array()
	var inner := PackedVector2Array()
	for p in _edge:
		var dist := maxf(p.length(), 1.0)
		band.append(p * maxf(1.0 - (ACID_BAND_WIDTH / 2.0) / dist, 0.0))
		inner.append(p * maxf(1.0 - 2.0 / dist, 0.0))
	band.append(band[0])
	inner.append(inner[0])
	var band_color := ACID_BAND
	band_color.a *= fade
	draw_polyline(band, band_color, ACID_BAND_WIDTH)
	var rim_dark := ACID_RIM_DARK
	rim_dark.a *= fade
	draw_polyline(inner, rim_dark, 1.0)
	var closed := _edge.duplicate()
	closed.append(_edge[0])
	var rim := ACID_RIM
	rim.a *= fade
	draw_polyline(closed, rim, 1.0)
	var tint := Color(1, 1, 1, fade)
	var drops := ModArt.frames("acid_drop")
	if drops.size() == 4:
		for d: Array in _drops:
			draw_set_transform(d[0], d[2], Vector2.ONE)
			var tex: Texture2D = drops[d[1]]
			draw_texture(tex, -(tex.get_size() / 2.0).floor(), tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sheens := ModArt.frames("acid_sheen")
	if sheens.size() == 3:
		for sh: Array in _sheens:
			var ph: float = sh[2]
			var at: Vector2 = sh[0] + Vector2(sin(_anim * 0.3 + ph), cos(_anim * 0.23 + ph)) * 3.0
			var glint := Color(1, 1, 1, fade * (0.55 + 0.45 * sin(_anim * 0.8 + ph)))
			var tex: Texture2D = sheens[sh[1]]
			draw_texture(tex, (at - tex.get_size() / 2.0).floor(), glint)
	var count := clampi(int(PI * radius * radius / GOO_BUBBLE_AREA), 4, _bubbles.size())
	for i in count:
		var at: Vector2 = _bubbles[i][0] * radius
		var h: int = _bubbles[i][1]
		_pop(at, h, tint)
		if (h >> 9) % 4 == 0:
			_fume(at, h, tint)
	_draw_soak_fizz(tint)
	draw_centered(GOO_TEXTURE, Vector2.ZERO, tint)
	draw_time_ring(radius + 2.0, Color(1, 1, 1, 0.5 * fade), 1.0)


## Etched patches showing so far: [pos, variant, strength 0..1, flip].
func _etches_now() -> Array:
	var spent := 1.0 - time_left_fraction()
	var out := []
	for e: Array in _etches:
		var k := clampf((spent - e[2]) / 0.15, 0.0, 1.0)
		if k > 0.0:
			out.append([e[0], e[1], k, e[3]])
	return out


func _draw_etches(etches: Array, alpha: float) -> void:
	EtchLinger.draw_etches(self, etches, alpha)


## A bubble swelling and popping at `at`, `h` its hash (picks its timing).
func _pop(at: Vector2, h: int, tint: Color, life := BUBBLE_LIFE) -> void:
	var art := ModArt.frames("acid_bubble")
	if art.is_empty():
		return
	life *= 0.7 + 0.6 * float((h >> 3) % 10) / 10.0
	var phase := fposmod(_anim / life + float((h >> 7) % 100) / 100.0, 1.0)
	# Rests a while between bubbles.
	if phase >= 0.7:
		return
	var tex: Texture2D = art[mini(int(phase / 0.7 * art.size()), art.size() - 1)]
	draw_texture(tex, (at - tex.get_size() / 2.0).floor(), tint)


## A wisp of fume rising off `at` and thinning out.
func _fume(at: Vector2, h: int, tint: Color) -> void:
	var art := ModArt.frames("acid_fume")
	if art.is_empty():
		return
	var life := FUME_LIFE * (0.8 + 0.4 * float((h >> 2) % 10) / 10.0)
	var phase := fposmod(_anim / life + float((h >> 5) % 100) / 100.0, 1.0)
	var tex: Texture2D = art[mini(int(phase * art.size()), art.size() - 1)]
	var spot := at + Vector2(sin(phase * 5.0 + h) * 1.5, -phase * 8.0)
	var size := tex.get_size()
	draw_texture(tex, (spot - Vector2(size.x / 2.0, size.y)).floor(),
		Color(1, 1, 1, tint.a * minf(phase * 5.0, 1.0) * (1.0 - phase * 0.6)))


## Enemies that have soaked in it a while fizz round their feet, harder
## the longer they stay (it hurts them more each tick).
func _draw_soak_fizz(tint: Color) -> void:
	var radius: float = stats.get("radius", 0.0)
	for s: Array in _soaked:
		# Check before typing it: a freed enemy can't be assigned to a Node2D.
		if not is_instance_valid(s[0]):
			continue
		var enemy: Node2D = s[0]
		var half := half_extent(enemy)
		var feet := to_local(enemy.global_position) + Vector2(0.0, half * 0.6)
		if feet.length() > radius + half:
			continue
		var n := mini(int(s[1]) - SOAK_FIZZ + 2, SOAK_MAX_BUBBLES)
		var enemy_seed := enemy.get_instance_id()
		for i in n:
			var a := TAU * i / n + float(enemy_seed % 97)
			var at := feet + Vector2(cos(a) * half * 0.9, sin(a) * half * 0.4)
			var h := (enemy_seed * 31 + i * 977) & 0x7fffffff
			_pop(at, h, tint, BUBBLE_LIFE * 0.5)
			if i % 2 == 0:
				_fume(at, h, tint)


## What a Corrosive Goo leaves for a moment when it goes: the eaten floor,
## fading away.
class EtchLinger extends Node2D:
	var etches: Array = []
	var _left := ETCH_LINGER

	func _process(delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		draw_etches(self, etches, _left / ETCH_LINGER)

	## Draws etched patches ([pos, variant, strength, flip]) on `item`.
	static func draw_etches(item: CanvasItem, list: Array, alpha: float) -> void:
		var art := ModArt.frames("acid_etch")
		if art.size() < 4:
			return
		for e: Array in list:
			var tex: Texture2D = art[e[1]]
			var size := tex.get_size()
			var rect := Rect2((e[0] - size / 2.0).floor(), size)
			if e[3]:
				rect = Rect2(rect.position + Vector2(size.x, 0.0), Vector2(-size.x, size.y))
			item.draw_texture_rect(tex, rect, false, Color(1, 1, 1, alpha * e[2]))
