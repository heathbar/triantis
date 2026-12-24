extends RefCounted
## The Crusher's end (scripts/bosses/crusher.gd): beaten, it blows up. A big
## blast and a few more going off round it (BLASTS) with sparks flying, its
## four wheels pop off and go tumbling away, bouncing to a stop where they lie
## (WHEELS), bits of panel fly (SCRAPS), and what's left (charred, the bed torn
## off the cab and knocked askew) burns, smoke rising, until the wave ends
## TIME after it died (Crusher.outcome waits for it; it's 1.8 s for the other
## bosses' bursts). The fire's only for show: it hurts nobody.
##
## It's all worked out from how long ago it died, where and which way it was
## facing, so every squad's copy shows the same thing with nothing more sent.
## draw() paints it on the truck's body (turned square to the screen once
## it's dead, so the flames and smoke rise up the screen); positions in the
## truck's own frame are x forward, y to its right, as the truck's art turned
## to face +x (Crusher._turned_art).
##
## Art (pixel-art/junkyard/crusher_wreck_hd.py, from the truck's own):
## crusher-wreck-front/back.png (the burnt-out body, split where the bed
## starts, both on the truck's 52x72 canvas facing up), crusher-wheel.png (a
## tyre lying on its side) and crusher-scrap-1..4.png. The flames are the
## real fire frames the garage's tank wreck burns with (CrusherFire.draw_flame),
## the smoke the junkyard tide's (tide-smoke-1c.png), darkened.

const ExplosionArt := preload("res://scripts/explosion_art.gd")
const CrusherFire := preload("res://scripts/bosses/crusher_fire.gd")
const CrusherGarage := preload("res://scripts/bosses/crusher_garage.gd")

const FRONT := preload("res://assets/junkyard/boss/crusher-wreck-front.png")
const BACK := preload("res://assets/junkyard/boss/crusher-wreck-back.png")
const WHEEL := preload("res://assets/junkyard/boss/crusher-wheel.png")
const SCRAP_ART: Array[Texture2D] = [
	preload("res://assets/junkyard/boss/crusher-scrap-1.png"),
	preload("res://assets/junkyard/boss/crusher-scrap-2.png"),
	preload("res://assets/junkyard/boss/crusher-scrap-3.png"),
	preload("res://assets/junkyard/boss/crusher-scrap-4.png"),
]
const SMOKE := preload("res://assets/junkyard/environment/tide-smoke-1c.png")
const BLAST_SOUND := preload("res://assets/meadow/enemies/bomber.wav")

## Seconds from its death to the end of the wave.
const TIME := 4.0
## Until this long after it died the truck is still whole (the crusher draws
## it, flashing) under the first blast's flash; then the fireball hides it
## turning into the wreck, and its wheels and scraps fly.
const SWAP := 0.06

## The blasts: [seconds after it died, where (truck frame), radius]. The first
## one's fireball hides the truck turning into the wreck.
const BLASTS := [
	[0.0, Vector2(0, 0), 72.0],
	[0.12, Vector2(20, -8), 42.0],
	[0.26, Vector2(-22, 10), 38.0],
	[0.45, Vector2(4, 16), 30.0],
]
## Sounds: [seconds after it died, volume]; a volume of 0 is the small blast
## sound (ExplosionArt.play_small_sound). One that's more than SOUND_LATE
## late (a copy that heard about the death late) is skipped.
const SOUNDS := [[0.0, 0.7], [0.12, 0.0], [0.26, 0.35], [0.45, 0.0]]
const SOUND_LATE := 0.3

## Things it throws: they fly off along `out` (truck frame, turned by `turn`
## radians), `dist` px, the first hop lasting `hop` s (a bounce after it),
## spinning at `spin` (radians a second, slowing to a stop) and, while in the
## air, tumbling end over end at `tumble`.
## Wheels: [where (truck frame), turn, dist, hop, spin, tumble].
const WHEELS := [
	[Vector2(22, -20), -0.35, 95.0, 0.72, 13.0, 15.0],
	[Vector2(22, 20), 0.3, 120.0, 0.82, -11.0, 12.0],
	[Vector2(-24, -20), 0.3, 80.0, 0.64, -15.0, 17.0],
	[Vector2(-24, 20), -0.25, 105.0, 0.76, 12.0, 14.0],
]
## Scraps of panel: [art, where (truck frame), heading out (truck frame,
## radians), dist, hop, spin].
const SCRAPS := [
	[0, Vector2(26, 0), 0.2, 70.0, 0.5, 18.0],
	[1, Vector2(0, -22), -1.9, 55.0, 0.42, -14.0],
	[2, Vector2(30, 8), 0.9, 85.0, 0.55, 20.0],
	[3, Vector2(-32, 0), 3.0, 60.0, 0.48, -16.0],
	[0, Vector2(4, 20), 1.6, 48.0, 0.4, 12.0],
	[2, Vector2(-14, -18), -2.4, 66.0, 0.46, 15.0],
]
## Throws fall at GRAVITY px/s/s; a bounce is BOUNCE of the hop it follows
## (BOUNCE^2 as high); then it slides SLIDE s more to a stop.
const GRAVITY := 520.0
const BOUNCE := 0.4
const SLIDE := 0.35
## How close to the arena's edge or the garage a throw can land.
const THROW_MARGIN := 12.0

## The bed's jolt as it tears off the cab: back BED_SHOVE px and twisted
## BED_TWIST radians, over BED_TIME s.
const BED_SHOVE := 7.0
const BED_TWIST := 0.14
const BED_TIME := 0.25
## The whole wreck jumps WRECK_HOP px as the first blast goes off.
const WRECK_HOP := 6.0
## Its shadow, on screen (as the truck's: Crusher.SHADOW_OFFSET).
const SHADOW := Vector2(3, 4)
## The scorch it leaves on the ground (an oval, px across) and how dark.
const SCORCH := Vector2(96, 70)
const SCORCH_ALPHA := 0.4

## Flames on the wreck: [where (in its art, 52x72, facing up), size, seconds
## after it died that it catches]. Those at y >= ART_TEAR are on the bed.
const FLAMES := [
	[Vector2(26, 12), 1.5, 0.25], [Vector2(17, 18), 1.15, 0.35], [Vector2(35, 15), 1.25, 0.3],
	[Vector2(22, 37), 1.0, 0.45], [Vector2(32, 32), 1.2, 0.4], [Vector2(26, 47), 0.9, 0.55],
	[Vector2(19, 59), 1.05, 0.5], [Vector2(33, 64), 0.95, 0.6],
]
const ART_SIZE := Vector2(52, 72)
const ART_TEAR := 48.0
## A flame grows to full over FLAME_GROW s once it catches.
const FLAME_GROW := 0.5
## Smoke columns: [where (art), seconds after it died that it starts]. A
## puff every SMOKE_EVERY s, rising SMOKE_RISE px/s and drifting SMOKE_DRIFT,
## for SMOKE_LIFE s.
const SMOKES := [[Vector2(26, 14), 0.45], [Vector2(28, 36), 0.6], [Vector2(25, 60), 0.75]]
const SMOKE_EVERY := 0.3
const SMOKE_RISE := 26.0
const SMOKE_DRIFT := 7.0
const SMOKE_LIFE := 2.0
const SMOKE_COLOR := Color(0.15, 0.14, 0.14, 0.78)
## Sparks from the first blast: SPARKS of them, out to SPARK_REACH px over
## SPARK_TIME s.
const SPARKS := 18
const SPARK_REACH := 70.0
const SPARK_TIME := 0.55

## How many of SOUNDS have been played (or skipped).
var _sounds_done := 0


## Every copy, every frame once it's dead: the blasts' sounds as they go off.
func play_sounds(t: float) -> void:
	while _sounds_done < SOUNDS.size() and t >= float(SOUNDS[_sounds_done][0]):
		var sound: Array = SOUNDS[_sounds_done]
		_sounds_done += 1
		if t - float(sound[0]) > SOUND_LATE:
			continue
		if float(sound[1]) > 0.0:
			Global.play_sfx(BLAST_SOUND, float(sound[1]))
		else:
			ExplosionArt.play_small_sound()


## Paints it all on `c` (the truck's body, unturned, at `at` in the boss's
## coordinates), `t` seconds after it died facing `heading` (the truck itself,
## for the first SWAP, is the crusher's to draw). Throws stay in
## `area` and out of `blocked` (the garage). `now` is the boss's clock, for
## the flames' flicker.
static func draw(c: CanvasItem, t: float, at: Vector2, heading: float, area: Rect2, blocked: Rect2,
		now: float) -> void:
	# The scorch on the ground, darkening in as the first blast clears.
	var scorch := clampf(t / 0.3, 0.0, 1.0) * SCORCH_ALPHA
	c.draw_set_transform(Vector2.ZERO, heading, SCORCH / SCORCH.x)
	c.draw_circle(Vector2.ZERO, SCORCH.x / 2.0, Color(0.06, 0.05, 0.05, scorch * 0.6))
	c.draw_circle(Vector2.ZERO, SCORCH.x / 2.0 * 0.7, Color(0.06, 0.05, 0.05, scorch))
	c.draw_set_transform(Vector2.ZERO)
	if t >= SWAP:
		_draw_wreck(c, t - SWAP, at, heading, area, blocked, now)
	# Sparks and the blasts on top of it all.
	if t < SPARK_TIME:
		var u := t / SPARK_TIME
		for i in SPARKS:
			var a := i * TAU / SPARKS + sin(i * 4.1) * 0.3
			var reach := SPARK_REACH * (0.55 + 0.45 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
			var p := Vector2.from_angle(a) * reach * (1.0 - pow(1.0 - u, 2.0)) + Vector2(0, 30.0 * u * u)
			var col := Color(1.0, 0.85 - 0.4 * u, 0.35 - 0.3 * u, 1.0 - u)
			c.draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), col)
	for b: Array in BLASTS:
		ExplosionArt.draw(c, (b[1] as Vector2).rotated(heading), t - float(b[0]), float(b[2]))


## The wreck, its throws, fire and smoke, `t` s after it became the wreck.
static func _draw_wreck(c: CanvasItem, t: float, at: Vector2, heading: float, area: Rect2,
		blocked: Rect2, now: float) -> void:
	var turn := heading + PI / 2.0  # The art faces up.
	# The wreck: shadows, then the two halves.
	var hop := WRECK_HOP * sin(PI * clampf(t / 0.3, 0.0, 1.0))
	var lift := Vector2(0, -roundf(hop))
	var k := 1.0 - pow(1.0 - clampf((t - 0.05) / BED_TIME, 0.0, 1.0), 3.0)
	var bed_shift := Vector2(-BED_SHOVE * k, 0).rotated(heading)
	var bed_turn := BED_TWIST * k
	var shade := Color(0, 0, 0, 0.22)
	for pass_ in 2:
		var off := SHADOW * (0.6 if pass_ == 0 else 1.2)
		var tint := shade if pass_ == 0 else Color(shade, shade.a * 0.6)
		_draw_half(c, FRONT, off, turn, Vector2.ZERO, 0.0, tint)
		_draw_half(c, BACK, off + bed_shift, turn, bed_pivot(heading), bed_turn, tint)
	_draw_half(c, BACK, lift + bed_shift, turn, bed_pivot(heading), bed_turn, Color.WHITE)
	_draw_half(c, FRONT, lift, turn, Vector2.ZERO, 0.0, Color.WHITE)
	# Wheels and scraps, flying and landed.
	for w: Array in WHEELS:
		var spot: Vector2 = (w[0] as Vector2).rotated(heading)
		var out: Vector2 = (w[0] as Vector2).normalized().rotated(heading + float(w[1]))
		_draw_throw(c, WHEEL, t, at, spot, out, float(w[2]), float(w[3]), float(w[4]), float(w[5]),
			area, blocked)
	for s: Array in SCRAPS:
		var spot: Vector2 = (s[1] as Vector2).rotated(heading)
		var out := Vector2.from_angle(heading + float(s[2]))
		_draw_throw(c, SCRAP_ART[int(s[0])], t, at, spot, out, float(s[3]), float(s[4]), float(s[5]),
			float(s[5]) * 0.8, area, blocked)
	# Fire on it, back to front so the nearer flames stand over the ones behind.
	var flames := []
	for i in FLAMES.size():
		var f: Array = FLAMES[i]
		var grow := clampf((t - float(f[2])) / FLAME_GROW, 0.0, 1.0)
		if grow <= 0.0:
			continue
		var base := art_point(f[0], heading, bed_shift, bed_turn) + lift
		flames.append([base, float(f[1]) * (0.35 + 0.65 * grow), i])
	flames.sort_custom(func(p: Array, q: Array) -> bool: return (p[0] as Vector2).y < (q[0] as Vector2).y)
	for f: Array in flames:
		CrusherFire.draw_flame(c, (f[0] as Vector2).round(), float(f[1]), now, int(f[2]) * 0.37)
	# Smoke over the fire.
	for sm: Array in SMOKES:
		var base := art_point(sm[0], heading, bed_shift, bed_turn) + Vector2(0, -14)
		_draw_smoke(c, base, t - float(sm[1]), float(sm[1]) * 7.0)


## Where the bed turns about as it tears off (the middle of the tear).
static func bed_pivot(heading: float) -> Vector2:
	return Vector2(-(ART_TEAR - ART_SIZE.y / 2.0), 0).rotated(heading)


## A point in the wreck's art, where it is now (on the bed, if it's on the bed).
static func art_point(p: Vector2, heading: float, bed_shift: Vector2, bed_turn: float) -> Vector2:
	var v := (p - ART_SIZE / 2.0).rotated(heading + PI / 2.0)
	if p.y >= ART_TEAR:
		var pivot := bed_pivot(heading)
		v = pivot + (v - pivot).rotated(bed_turn) + bed_shift
	return v


## One half of the wreck, its art turned `turn`, then twisted `twist` about
## `pivot` and moved `off`.
static func _draw_half(c: CanvasItem, tex: Texture2D, off: Vector2, turn: float, pivot: Vector2,
		twist: float, tint: Color) -> void:
	var xf := Transform2D(twist, pivot + off) * Transform2D(0.0, -pivot) * Transform2D(turn, Vector2.ZERO)
	c.draw_set_transform_matrix(xf)
	c.draw_texture(tex, -(tex.get_size() / 2.0).floor(), tint)
	c.draw_set_transform(Vector2.ZERO)


## Something it threw, `t` s after: off from `spot` (from the truck, at `at`)
## along `out` (a unit vector; mirrored off the arena's edge or the garage
## if that's in the way), `dist` px (less if there's no room any way),
## hopping, bouncing and sliding to a stop.
static func _draw_throw(c: CanvasItem, tex: Texture2D, t: float, at: Vector2, spot: Vector2, out: Vector2,
		dist: float, hop: float, spin: float, tumble: float, area: Rect2, blocked: Rect2) -> void:
	var state := throw_state(t, at, spot, out, dist, hop, area, blocked)
	var ground: Vector2 = state[0]
	var height: float = state[1]
	var u: float = state[2]
	var hop2 := hop * BOUNCE
	var total := hop + hop2 + SLIDE
	# Its shadow, fainter and smaller the higher it is.
	var sh := clampf(1.0 - height / 60.0, 0.3, 1.0)
	var size := tex.get_size()
	c.draw_set_transform(ground + Vector2(2, 3), 0.0, Vector2(1.0, 0.5) * sh)
	c.draw_circle(Vector2.ZERO, maxf(size.x, size.y) * 0.45, Color(0, 0, 0, 0.25 * sh))
	c.draw_set_transform(Vector2.ZERO)
	# It spins, slowing to a stop as it lands, and tumbles while it's up.
	var angle := spin * total * (1.0 - pow(1.0 - u, 2.0)) * 0.5
	var flat := clampf((t - hop - hop2) / 0.15, 0.0, 1.0)
	var squash := lerpf(0.3 + 0.7 * absf(cos(tumble * t)), 1.0, flat)
	c.draw_set_transform((ground + Vector2(0, -height)).round(), angle, Vector2(squash, 1.0))
	c.draw_texture(tex, -(size / 2.0).floor())
	c.draw_set_transform(Vector2.ZERO)


## Where something it threw is `t` s after (see _draw_throw):
## [the spot on the ground under it (from the truck at `at`), its height
## above the ground, how far through its flight it is (0..1; 1 = lying still)].
static func throw_state(t: float, at: Vector2, spot: Vector2, out: Vector2, dist: float, hop: float,
		area: Rect2, blocked: Rect2) -> Array:
	var from := at + spot
	# Against a wall (or the garage), it goes off the other way instead.
	var best_room := -INF
	var best_out := out
	for way: Vector2 in [out, Vector2(-out.x, out.y), Vector2(out.x, -out.y), -out]:
		var r := _room(from, way, area, blocked) - THROW_MARGIN
		if r >= dist:
			best_out = way
			best_room = r
			break
		if r > best_room:
			best_room = r
			best_out = way
	out = best_out
	dist = clampf(minf(dist, best_room), 0.0, dist)
	var hop2 := hop * BOUNCE
	var total := hop + hop2 + SLIDE
	var u := clampf(t / total, 0.0, 1.0)
	var travel := dist * (1.0 - pow(1.0 - u, 2.0))
	var height := 0.0
	if t < hop:
		height = GRAVITY * 0.5 * t * (hop - t)
	elif t < hop + hop2:
		var b := t - hop
		height = GRAVITY * 0.5 * b * (hop2 - b)
	return [spot + out * travel, height, u]


## The wheels `t` s after it died (the truck at `at`, facing `heading`), in
## the world: [where on the ground, still moving] for each one that's flown
## off yet (the Spare Tire challenge).
static func wheel_spots(t: float, at: Vector2, heading: float, area: Rect2, blocked: Rect2) -> Array:
	var out := []
	var since := t - SWAP
	if since < 0.0:
		return out
	for w: Array in WHEELS:
		var spot: Vector2 = (w[0] as Vector2).rotated(heading)
		var dir: Vector2 = (w[0] as Vector2).normalized().rotated(heading + float(w[1]))
		var state := throw_state(since, at, spot, dir, float(w[2]), float(w[3]), area, blocked)
		out.append([at + (state[0] as Vector2), float(state[2]) < 1.0])
	return out


## How far from `from` along `dir` before the arena's edge or the garage.
static func _room(from: Vector2, dir: Vector2, area: Rect2, blocked: Rect2) -> float:
	var room := INF
	if dir.x > 0.001:
		room = minf(room, (area.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		room = minf(room, (area.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		room = minf(room, (area.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		room = minf(room, (area.position.y - from.y) / dir.y)
	if blocked.has_area() and not blocked.has_point(from):
		room = minf(room, CrusherGarage.ray_to_rect(from, dir, blocked))
	return maxf(room, 0.0)


## A smoke column from `base`, `t` s after it started; `seed` staggers it.
static func _draw_smoke(c: CanvasItem, base: Vector2, t: float, seed_: float) -> void:
	if t <= 0.0:
		return
	var first := maxi(0, int(floorf((t - SMOKE_LIFE) / SMOKE_EVERY)) + 1)
	var last := int(floorf(t / SMOKE_EVERY))
	var size := SMOKE.get_size()
	for n in range(first, last + 1):
		var age := t - n * SMOKE_EVERY
		if age < 0.0 or age >= SMOKE_LIFE:
			continue
		var k := age / SMOKE_LIFE
		var sway := sin(n * 1.7 + seed_) * 4.0
		var p := base + Vector2(SMOKE_DRIFT * age + sway * k, -SMOKE_RISE * age)
		var s := 0.8 + 1.6 * k
		var col := Color(SMOKE_COLOR, SMOKE_COLOR.a * (1.0 - k) * minf(age / 0.2, 1.0))
		c.draw_set_transform(p.round(), 0.0, Vector2(s, s))
		c.draw_texture(SMOKE, -(size / 2.0).floor(), col)
	c.draw_set_transform(Vector2.ZERO)
