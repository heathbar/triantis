extends RefCounted
## The Crusher's trail (scripts/bosses/crusher.gd): it leaves a strip of acid
## pools down the middle of wherever it drives fast (charges and its wild
## drives). (It was fire until 2026-12-12; only the art changed, so the code
## still says fire, burn and scorch.)
## None while it has more than FIRE_FROM of its health; below LONG_BURN_BELOW
## it lasts LONG_BURN_MULT times as long (see burn_time).
## The acid lasts BURN_TIME (ENRAGED_BURN_TIME enraged), costing anyone
## standing in it DAMAGE (half a heart; the player's hit cooldown makes that
## half a heart a second), then dries to an etched stain fading over
## SCORCH_TIME. It doesn't hurt enemies.
##
## The strip is HALF_WIDTH x 2 wide, narrower than the truck, so a player who
## sidestepped a charge isn't standing in it.
##
## The trail is boss hazards (Boss.emit_hazard), so in a squads game the host
## lays it and every copy hurts its own players. Each TRAIL hazard is a
## straight stretch of road, "pos" to "pos" + "d", one every STEP pixels
## driven (fewer hazards to send than one per pool; a curving drive is laid
## as chords). It's wet until "out", then stained until its "end". (A ring of
## fire round its donuts went with the donuts, 2026-12-12.)
##
## Art (pixel-art/junkyard/acid_hd.py): a pool every SPACING pixels,
## assets/junkyard/boss/acid-pool-<shape><frame>.png (3 shapes x 3 frames of
## the surface shimmering, played at POOL_FPS), the junkyard tide's bubbles
## popping in them and the odd wisp of its vapour rising; dried, each leaves
## acid-stain-<shape>.png. Wet pools are drawn with nothing under them, so
## the pools of neighbouring stretches run together.
##
## FRAMES / draw_flame are real fire: the garage's burning tank wreck
## (crusher_garage.gd) uses them.

const TRAIL := "fire"

## Half the strip's width (pixels).
const HALF_WIDTH := 8.0
## Pixels of road per TRAIL hazard, and between flames drawn along it.
const STEP := 32.0
const SPACING := 12.0
## How far behind the truck's centre the fire starts (its rear axle).
const REAR := 27.0
const BURN_TIME := 5.0
const ENRAGED_BURN_TIME := 8.0
const DAMAGE := 1
## Seconds a pool takes to spread, and to dry up before it's gone.
const GROW := 0.15
const SHRINK := 0.5
const SCORCH_TIME := 8.0
## Health (fraction of its max) above which it lays no fire, and below which
## fire burns LONG_BURN_MULT times as long.
const FIRE_FROM := 0.75
const LONG_BURN_BELOW := 0.4
const LONG_BURN_MULT := 5.0

const FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/fire-trail-1.png"),
	preload("res://assets/misc/fire-trail-2.png"),
	preload("res://assets/misc/fire-trail-3.png"),
	preload("res://assets/misc/fire-trail-4.png"),
	preload("res://assets/misc/fire-trail-5.png"),
	preload("res://assets/misc/fire-trail-6.png"),
]
const FPS := 10.0

## Acid pools: shape * POOL_SHAPE_FRAMES + frame.
const POOL_SHAPE_FRAMES := 3
const POOLS: Array[Texture2D] = [
	preload("res://assets/junkyard/boss/acid-pool-1a.png"),
	preload("res://assets/junkyard/boss/acid-pool-1b.png"),
	preload("res://assets/junkyard/boss/acid-pool-1c.png"),
	preload("res://assets/junkyard/boss/acid-pool-2a.png"),
	preload("res://assets/junkyard/boss/acid-pool-2b.png"),
	preload("res://assets/junkyard/boss/acid-pool-2c.png"),
	preload("res://assets/junkyard/boss/acid-pool-3a.png"),
	preload("res://assets/junkyard/boss/acid-pool-3b.png"),
	preload("res://assets/junkyard/boss/acid-pool-3c.png"),
]
const STAINS: Array[Texture2D] = [
	preload("res://assets/junkyard/boss/acid-stain-1.png"),
	preload("res://assets/junkyard/boss/acid-stain-2.png"),
	preload("res://assets/junkyard/boss/acid-stain-3.png"),
]
const BUBBLES: Array[Texture2D] = [
	preload("res://assets/junkyard/environment/tide-bubble-1a.png"),
	preload("res://assets/junkyard/environment/tide-bubble-1b.png"),
	preload("res://assets/junkyard/environment/tide-bubble-1c.png"),
	preload("res://assets/junkyard/environment/tide-bubble-1d.png"),
	preload("res://assets/junkyard/environment/tide-bubble-1e.png"),
	preload("res://assets/junkyard/environment/tide-bubble-1f.png"),
]
const VAPOUR := preload("res://assets/junkyard/environment/tide-smoke-1c.png")
const POOL_FPS := 4.0
## Each pool blows a bubble every BUBBLE_EVERY seconds (BUBBLE_TIME to swell
## and pop); VAPOUR_SHARE of the pools give off a wisp every VAPOUR_EVERY
## seconds, rising VAPOUR_RISE pixels over VAPOUR_TIME.
const BUBBLE_EVERY := 1.7
const BUBBLE_TIME := 0.6
const VAPOUR_SHARE := 0.3
const VAPOUR_EVERY := 2.4
const VAPOUR_TIME := 1.2
const VAPOUR_RISE := 10.0

## Host: where the stretch of road being laid started, or null.
var _from: Variant = null


## Seconds new fire burns, with the truck at `health` (fraction of its max):
## 0 (no fire) above FIRE_FROM.
static func burn_time(health: float, enraged: bool) -> float:
	if health > FIRE_FROM:
		return 0.0
	var seconds := ENRAGED_BURN_TIME if enraged else BURN_TIME
	return seconds * LONG_BURN_MULT if health < LONG_BURN_BELOW else seconds


## Host, every frame: lays fire behind the truck while `burning` (it's
## charging fast); `rear` is where the fire starts.
func lay(boss: Boss, burning: bool, rear: Vector2, seconds: float) -> void:
	if burning:
		if _from == null:
			_from = rear
		elif rear.distance_to(_from) >= STEP:
			_emit_trail(boss, _from, rear, seconds)
			_from = rear
	elif _from != null:
		if rear.distance_to(_from) >= 4.0:
			_emit_trail(boss, _from, rear, seconds)
		_from = null


static func _emit_trail(boss: Boss, from: Vector2, to: Vector2, seconds: float) -> void:
	var out := boss.elapsed + seconds
	boss.emit_hazard(TRAIL, from, out + SCORCH_TIME, {"d": to - from, "out": out})


## Plays out hazard `h` if it's fire (true), else leaves it to the boss.
static func hazard_tick(boss: Boss, h: Dictionary) -> bool:
	var kind: String = h["kind"]
	if kind != TRAIL:
		return false
	var now := boss.elapsed
	# Burning: once lit, until it has mostly died down.
	if now >= float(h["out"]) - SHRINK * 0.5:
		return true
	var reach := HALF_WIDTH + Boss.PLAYER_HALF * 0.5
	var at: Vector2 = h["pos"]
	var to: Vector2 = at + h["d"]
	boss.hurt_players(func(p: Vector2) -> bool:
		return p.distance_to(Geometry2D.get_closest_point_to_segment(p, at, to)) <= reach,
		DAMAGE)
	return true


## Draws hazard `h` if it's the trail (true), else leaves it to the boss.
static func draw(boss: Boss, h: Dictionary) -> bool:
	var kind: String = h["kind"]
	if kind != TRAIL:
		return false
	var now := boss.elapsed
	var out := float(h["out"])
	var born := float(h["born"])
	var spots := _flame_spots(h, now)
	# The stain shows as the pool dries up, then fades.
	var stain := clampf((now - (out - SHRINK)) / SHRINK, 0.0, 1.0) \
		* (1.0 - clampf((now - out) / SCORCH_TIME, 0.0, 1.0))
	if stain > 0.0:
		for f: Array in spots:
			_draw_centred(boss, STAINS[_shape(f[1])], f[0], 1.0, f[1], Color(1, 1, 1, stain))
	if now >= out:
		return true
	var spread := clampf((now - born) / GROW, 0.0, 1.0)
	var wet := clampf((out - now) / SHRINK, 0.0, 1.0)
	for f: Array in spots:
		var s := spread * lerpf(0.6, 1.0, wet)
		if s > 0.05:
			var frame := int(now * POOL_FPS + float(f[1]) * POOL_SHAPE_FRAMES) % POOL_SHAPE_FRAMES
			_draw_centred(boss, POOLS[_shape(f[1]) * POOL_SHAPE_FRAMES + frame], f[0], s, f[1],
				Color(1, 1, 1, wet))
	if spread < 1.0 or wet < 0.5:
		return true
	for f: Array in spots:
		var phase: float = f[1]
		var at: Vector2 = f[0]
		var t := fmod(now + phase * BUBBLE_EVERY, BUBBLE_EVERY)
		if t < BUBBLE_TIME:
			var bubble: Texture2D = BUBBLES[mini(int(t / BUBBLE_TIME * BUBBLES.size()), BUBBLES.size() - 1)]
			var off := Vector2((phase * 2.0 - 1.0) * 5.0, (fposmod(phase * 7.3, 1.0) * 2.0 - 1.0) * 2.0)
			boss.draw_texture(bubble, (at + off).round() - (bubble.get_size() / 2.0).floor())
		if fposmod(phase * 13.0, 1.0) < VAPOUR_SHARE:
			var k := fmod(now + phase * VAPOUR_EVERY, VAPOUR_EVERY) / VAPOUR_TIME
			if k < 1.0:
				_draw_centred(boss, VAPOUR, at + Vector2(0.0, -VAPOUR_RISE * k), 0.6 + 0.4 * k, 0.0,
					Color(1, 1, 1, 0.55 * (1.0 - k)))
	return true


## Which of the pool shapes a spot with `phase` gets.
static func _shape(phase: float) -> int:
	return int(phase * 97.0) % STAINS.size()


## `tex` centred on `at`, scaled by `s`, flipped for half the spots.
static func _draw_centred(c: CanvasItem, tex: Texture2D, at: Vector2, s: float, phase: float,
		tint: Color) -> void:
	var flip := -1.0 if fposmod(phase * 5.0, 1.0) < 0.5 else 1.0
	c.draw_set_transform(at.round(), 0.0, Vector2(s * flip, s))
	c.draw_texture(tex, -(tex.get_size() / 2.0).floor(), tint)
	c.draw_set_transform(Vector2.ZERO)


## [[middle, phase, laid at], ...] for each pool of hazard `h`, back to front
## (so lower pools overlap higher ones).
static func _flame_spots(h: Dictionary, _now: float) -> Array:
	var spots := []
	var at: Vector2 = h["pos"]
	var id := int(h["id"])
	var born := float(h["born"])
	var d: Vector2 = h["d"]
	var n := maxi(int(d.length() / SPACING), 1)
	for i in n:
		spots.append([(at + d * (i + 0.5) / n).round(), _phase(id, i), born])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	return spots


## A steady 0..1 per pool, so each shimmers and bubbles out of step with its
## neighbours (and gets its own shape).
static func _phase(id: int, i: int) -> float:
	return fposmod(sin(id * 12.9898 + i * 78.233) * 43758.5453, 1.0)


## One flame standing on `base`, at size `s` (0..1, growing from its base)
## (also the garage's burning tank wreck, crusher_garage.gd).
static func draw_flame(c: CanvasItem, base: Vector2, s: float, now: float, phase: float) -> void:
	var tex: Texture2D = FRAMES[int(now * FPS + phase * FRAMES.size()) % FRAMES.size()]
	c.draw_set_transform(base, 0.0, Vector2(s, s))
	c.draw_texture(tex, Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height()))
	c.draw_set_transform(Vector2.ZERO)
