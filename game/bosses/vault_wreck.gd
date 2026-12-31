extends RefCounted
## The Vault's end (game/bosses/vault.gd): beaten, it overloads and blows
## apart. For BLOW_AT seconds it shudders and flashes, light leaking from its
## seams, little blasts popping on it (POPS). Then the big blast (BLASTS):
## its top blows off high into the air (the lid), its four walls blow out
## and fall flat (WALLS), its legs and scraps go flying (LEGS, SCRAPS), and
## what's left is its charred floor plate, smouldering. A hand-written note
## flies out of it with the blast and ends up filling the screen: that's
## game/ui/ending_note.gd, on the UI layer, which the Vault starts at the
## blast (NOTE_FROM). The wave ends TIME after it died (Vault.outcome waits),
## once the note's settled, and the run's end waits for the note to be put
## away.
##
## It's all worked out from how long ago it died, so every squad's copy
## shows the same thing with nothing more sent. It's always cut from the
## walker's south-facing standing frame (front on: the walls blow out
## towards the camera and away), whichever way it was facing. draw() paints
## on the walker's body (the art's ANCHOR on its centre); "cell" positions
## are in that 128-px frame.

const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")
const BLAST_SOUND := preload("res://assets/meadow/enemies/bomber.wav")
const ART := preload("res://assets/robot/boss/vault_stand_s.png")
const CELL := 128.0
const ANCHOR := Vector2(64, 76)

## Seconds from its death to the big blast.
const BLOW_AT := 1.0
## Seconds from its death to the end of the wave: the blast, then the note's
## flight to full screen, and a beat.
const TIME := BLOW_AT + EndingNote.FLY_TIME + 0.4
## Where the note flies out from (body coords: the top of the box).
const NOTE_FROM := Vector2(0, -34)

## The box in the art (cell px): its lid (the top, mortar and all) and its
## front, split at the seam LID_SEAM.
const BOX_LEFT := 30.0
const BOX_RIGHT := 98.0
const BOX_TOP := 10.0
const LID_SEAM := 47.0
const BOX_BOTTOM := 95.0

## Shudder before the blast: up to SHAKE px, flashing quicker and brighter.
const SHAKE := 2.0
const FLASH := Color(2.2, 1.9, 1.5)
const SEAM_LIGHT := Color(1.0, 0.86, 0.5)
## Little blasts on it before the big one: [seconds after it died, where
## (body coords), radius].
const POPS := [
	[0.12, Vector2(-20, -44), 14.0], [0.3, Vector2(22, -12), 16.0],
	[0.46, Vector2(-10, 6), 14.0], [0.6, Vector2(18, -52), 15.0],
	[0.72, Vector2(-26, -20), 16.0], [0.84, Vector2(6, -36), 18.0],
	[0.93, Vector2(24, 2), 15.0],
]
## The big blast and the ones just after it: [seconds after it died, where,
## radius]. The first one's fireball hides the box turning into pieces.
const BLASTS := [
	[BLOW_AT, Vector2(0, -26), 80.0], [BLOW_AT + 0.08, Vector2(-28, -8), 42.0],
	[BLOW_AT + 0.18, Vector2(26, -40), 38.0], [BLOW_AT + 0.3, Vector2(2, 10), 32.0],
]
## Sounds: [seconds after it died, volume]; a volume of 0 is the small blast
## sound. One more than SOUND_LATE late (a copy that heard late) is skipped.
const SOUNDS := [
	[0.12, 0.0], [0.3, 0.0], [0.46, 0.0], [0.6, 0.0], [0.72, 0.0], [0.84, 0.0],
	[BLOW_AT, 0.9], [BLOW_AT + 0.08, 0.0], [BLOW_AT + 0.18, 0.45], [BLOW_AT + 0.3, 0.0],
]
const SOUND_LATE := 0.3
## The blast's flash and shockwave ring: out to RING px over RING_TIME s.
const RING := 170.0
const RING_TIME := 0.5

## Pieces it throws, all from the art: [region (cell px), tint, heading out
## (radians, screen: 0 right, PI/2 down), dist, hop, spin, how it turns in
## the air ("tumble": end over end; "topple": falls flat, squashing to
## TOPPLE_FLAT of its height)]. In draw order: behind first.
## The lid goes high (a long hop) and is drawn over everything; the walls
## are back, left, right, front (the back wall's the front's art, darkened:
## it's never seen; the side walls are strips of the front's edges).
const LID := [Rect2(28, 4, 72, 44), Color.WHITE, -1.25, 130.0, 1.55, 4.5, "tumble"]
const WALLS := [
	[Rect2(BOX_LEFT, LID_SEAM, 68, 48), Color(0.5, 0.5, 0.55), -PI / 2.0 - 0.15, 80.0, 0.8, -0.8, "topple"],
	[Rect2(BOX_LEFT, LID_SEAM, 14, 48), Color(0.75, 0.75, 0.8), PI + 0.1, 90.0, 0.7, -1.5, "topple"],
	[Rect2(BOX_RIGHT - 14, LID_SEAM, 14, 48), Color(0.75, 0.75, 0.8), -0.08, 90.0, 0.72, 1.4, "topple"],
	[Rect2(BOX_LEFT, LID_SEAM, 68, 48), Color.WHITE, PI / 2.0 + 0.05, 70.0, 0.62, 0.5, "topple"],
]
const LEGS := [
	[Rect2(2, 38, 30, 40), Color.WHITE, PI + 0.55, 100.0, 0.6, -11.0, "tumble"],
	[Rect2(2, 78, 30, 46), Color.WHITE, PI - 0.35, 80.0, 0.5, 13.0, "tumble"],
	[Rect2(96, 38, 30, 40), Color.WHITE, -0.55, 105.0, 0.62, 12.0, "tumble"],
	[Rect2(96, 78, 30, 46), Color.WHITE, 0.4, 85.0, 0.52, -14.0, "tumble"],
]
## Scraps: little squares of its front, SCRAP px, flung every which way.
const SCRAPS := 10
const SCRAP := 8.0
const TOPPLE_FLAT := 0.5
## Throws fall at GRAVITY px/s/s; a bounce is BOUNCE of the hop it follows;
## then it slides SLIDE s more to a stop.
const GRAVITY := 520.0
const BOUNCE := 0.35
const SLIDE := 0.3
## How thick they are, so how far off the shadow of one lying on the ground
## falls (px): this much of their size, but never more than THICKEST.
const THICKNESS := 0.25
const THICKEST := 4.0
## How close to the map's edge a throw can land.
const THROW_MARGIN := 12.0

## What's left: its floor plate (body coords), charred, embers glowing on it,
## smoke rising; and a scorch on the ground round it.
const PLATE := Rect2(-34, -14, 68, 34)
const PLATE_COLOR := Color(0.14, 0.13, 0.14)
const PLATE_EDGE := Color(0.3, 0.28, 0.29)
const EMBER := Color(1.0, 0.5, 0.15)
const EMBERS := [Vector2(-22, -4), Vector2(-6, 8), Vector2(12, -8), Vector2(24, 10), Vector2(2, -2),
	Vector2(-16, 12)]
const SCORCH := Vector2(176, 112)
const SCORCH_ALPHA := 0.65
const SMOKE := preload("res://assets/junkyard/environment/tide-smoke-1c.png")
const SMOKES := [[Vector2(-14, -4), 0.0], [Vector2(12, 4), 0.15], [Vector2(0, -10), 0.3]]
const SMOKE_EVERY := 0.25
const SMOKE_RISE := 30.0
const SMOKE_LIFE := 1.8
const SMOKE_COLOR := Color(0.15, 0.14, 0.14, 0.65)
## Sparks from the blast: SPARKS of them, out to SPARK_REACH px over SPARK_TIME s.
const SPARKS := 24
const SPARK_REACH := 110.0
const SPARK_TIME := 0.6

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


## Paints it on `c` (the walker's body, at `at` in the boss's coordinates),
## `t` seconds after it died. Throws land inside `area` (the boss's
## coordinates). `age` is the body's clock, for flicker.
static func draw(c: CanvasItem, t: float, at: Vector2, area: Rect2, age: float) -> void:
	if t < BLOW_AT:
		_draw_overload(c, t, age)
	else:
		_draw_wreck(c, t - BLOW_AT, at, area, age)
	for p: Array in POPS:
		ExplosionArt.draw(c, p[1], t - float(p[0]), float(p[2]))
	for b: Array in BLASTS:
		ExplosionArt.draw(c, b[1], t - float(b[0]), float(b[2]))


## Shuddering, flashing, light leaking out of its seams.
static func _draw_overload(c: CanvasItem, t: float, age: float) -> void:
	var k := t / BLOW_AT
	var shake := Vector2(sin(age * 57.0), cos(age * 43.0)) * SHAKE * (0.3 + 0.7 * k)
	shake = shake.round()
	var pulse := 0.5 + 0.5 * sin(t * (10.0 + 40.0 * k))
	var tint := Color.WHITE.lerp(FLASH, pulse * (0.2 + 0.8 * k))
	c.draw_texture_rect_region(ART, Rect2(-ANCHOR + shake, Vector2(CELL, CELL)),
		Rect2(0, 0, CELL, CELL), tint)
	# Light through the seams: round the lid, and down the box's edges.
	var a := clampf((t - 0.15) / (BLOW_AT - 0.15), 0.0, 1.0)
	if a <= 0.0:
		return
	var left := BOX_LEFT - ANCHOR.x
	var right := BOX_RIGHT - ANCHOR.x
	var seam := LID_SEAM - ANCHOR.y
	var top := BOX_TOP + 4.0 - ANCHOR.y
	var bottom := BOX_BOTTOM - 2.0 - ANCHOR.y
	var lines := [[Vector2(left, seam), Vector2(right, seam)],
		[Vector2(left, top), Vector2(left, bottom)], [Vector2(right, top), Vector2(right, bottom)]]
	for l: Array in lines:
		var p: Vector2 = (l[0] as Vector2) + shake
		var q: Vector2 = (l[1] as Vector2) + shake
		c.draw_line(p, q, Color(SEAM_LIGHT, 0.3 * a * (0.6 + 0.4 * pulse)), 5.0)
		c.draw_line(p, q, Color(SEAM_LIGHT.lightened(0.6), a), 1.0)


## After the blast (`t` seconds since it): the plate left behind, the pieces
## flying and landed, smoke, sparks, the flash and the ring.
static func _draw_wreck(c: CanvasItem, t: float, at: Vector2, area: Rect2, age: float) -> void:
	# The scorch on the ground and the floor plate it stood on.
	var scorch := clampf(t / 0.3, 0.0, 1.0) * SCORCH_ALPHA
	c.draw_set_transform(Vector2(0, 4), 0.0, SCORCH / SCORCH.x)
	ExplosionArt.draw_scorch(c, SCORCH.x, scorch)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(PLATE, PLATE_COLOR)
	c.draw_rect(PLATE, PLATE_EDGE, false, 1.0)
	for i in EMBERS.size():
		var glow := 0.55 + 0.45 * sin(age * (5.0 + i) + i * 1.7)
		var fade := clampf(1.0 - (t - 1.5) / 2.0, 0.35, 1.0)
		c.draw_rect(Rect2((EMBERS[i] as Vector2) - Vector2.ONE, Vector2(2, 2)), Color(EMBER, glow * fade))
	# Pieces: the back and side walls, the legs, the front wall, scraps,
	# then the lid (up high, over it all).
	var pieces: Array = WALLS.slice(0, 3)
	pieces.append_array(LEGS)
	pieces.append(WALLS[3])
	for p: Array in pieces:
		var region: Rect2 = p[0]
		var spot := region.get_center() - ANCHOR
		var out := Vector2.from_angle(float(p[2]))
		_draw_piece(c, t, at, area, region, p[1], spot, out, float(p[3]), float(p[4]), float(p[5]),
			str(p[6]) == "topple")
	for i in SCRAPS:
		var r := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var r2 := fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var region := Rect2(BOX_LEFT + r * (BOX_RIGHT - BOX_LEFT - SCRAP),
			BOX_TOP + r2 * (BOX_BOTTOM - BOX_TOP - SCRAP), SCRAP, SCRAP)
		var out := Vector2.from_angle(i * TAU / SCRAPS + r2)
		_draw_piece(c, t, at, area, region, Color.WHITE, region.get_center() - ANCHOR, out,
			60.0 + 70.0 * r, 0.4 + 0.3 * r2, 16.0 * (r - 0.5) * 2.0, false)
	_draw_piece(c, t, at, area, LID[0], LID[1], (LID[0] as Rect2).get_center() - ANCHOR,
		Vector2.from_angle(float(LID[2])), float(LID[3]), float(LID[4]), float(LID[5]), false)
	# Smoke rising off the plate.
	for sm: Array in SMOKES:
		_draw_smoke(c, sm[0], t - float(sm[1]), float(sm[1]) * 7.0)
	# Sparks, the flash and the ring.
	if t < SPARK_TIME:
		var u := t / SPARK_TIME
		for i in SPARKS:
			var a := i * TAU / SPARKS + sin(i * 4.1) * 0.3
			var reach := SPARK_REACH * (0.5 + 0.5 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
			var p := Vector2(0, -26) + Vector2.from_angle(a) * reach * (1.0 - pow(1.0 - u, 2.0)) \
				+ Vector2(0, 40.0 * u * u)
			c.draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)),
				Color(1.0, 0.9 - 0.4 * u, 0.45 - 0.35 * u, 1.0 - u))
	if t < 0.25:
		var f := t / 0.25
		c.draw_circle(Vector2(0, -26), 30.0 + 70.0 * f, Color(1.0, 0.97, 0.85, 0.75 * (1.0 - f)))
	if t < RING_TIME:
		var k := t / RING_TIME
		var reach := lerpf(30.0, RING, 1.0 - pow(1.0 - k, 2.0))
		c.draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.62))
		c.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 64, Color(1.0, 0.9, 0.7, 0.85 * (1.0 - k)), 3.0)
		c.draw_set_transform(Vector2.ZERO)


## A piece of the art (`region`, cell px), `t` s after the blast: off from
## `spot` (body coords) along `out`, `dist` px (less if the map's edge is
## nearer), hopping, bouncing and sliding to a stop, spinning at `spin`
## (slowing as it lands). A `topple` piece falls flat (a wall); the rest
## tumble end over end while they're up.
static func _draw_piece(c: CanvasItem, t: float, at: Vector2, area: Rect2, region: Rect2,
		tint: Color, spot: Vector2, out: Vector2, dist: float, hop: float, spin: float,
		topple: bool) -> void:
	var room := _room(at + spot, out, area) - THROW_MARGIN
	dist = clampf(minf(dist, room), 0.0, dist)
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
	var ground := spot + out * travel
	var size := region.size
	var angle := spin * total * (1.0 - pow(1.0 - u, 2.0)) * 0.5
	var squash := Vector2.ONE
	if topple:
		squash.y = lerpf(1.0, TOPPLE_FLAT, clampf(t / hop, 0.0, 1.0))
	else:
		var flat := clampf((t - hop - hop2) / 0.15, 0.0, 1.0)
		squash.y = lerpf(0.35 + 0.65 * absf(cos(spin * 1.3 * t)), 1.0, flat)
	# Its shadow: its own shape, farther off and fainter the higher it is.
	var thick := minf(minf(size.x, size.y) * THICKNESS, THICKEST)
	c.draw_set_transform((ground + Vector2.ONE * thick + SunShadows.SLANT * height).round(), angle, squash)
	c.draw_texture_rect_region(ART, Rect2(-size / 2.0, size), region,
		Color(ActTheme.shadow_ink(), 0.6 * clampf(1.0 - height / 100.0, 0.4, 1.0)))
	c.draw_set_transform((ground + Vector2(0, -height)).round(), angle, squash)
	c.draw_texture_rect_region(ART, Rect2(-size / 2.0, size), region, tint)
	c.draw_set_transform(Vector2.ZERO)


## How far from `from` along `dir` before the edge of `area`.
static func _room(from: Vector2, dir: Vector2, area: Rect2) -> float:
	var room := INF
	if dir.x > 0.001:
		room = minf(room, (area.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		room = minf(room, (area.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		room = minf(room, (area.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		room = minf(room, (area.position.y - from.y) / dir.y)
	return maxf(room, 0.0)


## A smoke column from `base`, `t` s after it started; `seed_` staggers it.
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
		var sway := sin(n * 1.7 + seed_) * 5.0
		var p := base + Vector2(sway * k, -SMOKE_RISE * age)
		var s := 0.8 + 1.8 * k
		var col := Color(SMOKE_COLOR, SMOKE_COLOR.a * (1.0 - k) * minf(age / 0.2, 1.0))
		c.draw_set_transform(p.round(), 0.0, Vector2(s, s))
		c.draw_texture(SMOKE, -(size / 2.0).floor(), col)
	c.draw_set_transform(Vector2.ZERO)
