extends "res://scripts/braid/tide_looks/tide_look.gd"
## The robot act's tide: digital corruption (art: pixel-art/robot/tide_hd.py).
## Behind the front the floor is derezzed to dead space (tide-body: a dim
## wireframe grid) with static flickering over it (tide-layer a, jumped
## about every tick) and a scan band rolling down it (tide-layer b). The
## front tears: its edge jumps in stepped rows, blocks of corrupted pixels
## (torn out of tide-glitch, the act's own art corrupted) flicker along it,
## split into red and cyan, and pixels float up off it as they derez.

## Ticks a second: everything glitchy changes on a tick, not smoothly.
const TICK_RATE := 12.0
## The edge jumps in rows this tall.
const TEAR_ROW := 20.0
## The faint glow of the signal on the floor ahead.
const GLOW := Color(0.3, 0.85, 1.0, 0.2)
const GLOW_DEPTH := 26.0
## The edge's scan line, and the red one it splits from.
const EDGE := Color(0.55, 0.95, 1.0, 0.9)
const EDGE_SPLIT := Color(1.0, 0.25, 0.45, 0.6)
## How fast the scan band rolls down (px/s).
const SCAN_SPEED := 46.0
## A band of corruption (the glitch art, jumping about every tick) behind
## the front, fading out over this depth, and a thinner one tearing ahead.
const CORRUPT_DEPTH := 56.0
const CORRUPT := Color(1, 1, 1, 0.85)
const TEAR_DEPTH := 14.0
const TEAR := Color(1, 1, 1, 0.5)
## Corrupted blocks: up to BLOCKS per BLOCK_GAP along the front. They're
## only worked out once a tick (they only change on a tick), then redrawn.
const BLOCK_GAP := 9.0
const BLOCKS := 2
## Derezzing pixels floating up off the front.
const DEREZ_LIFE := 1.3
const DEREZ_RISE := 26.0
const BLOCK_TINTS: Array[Color] = [Color(0.55, 1.0, 1.0), Color(1.0, 0.45, 0.85), Color.WHITE, Color.WHITE]
const DEREZ_COLORS: Array[Color] = [Color(0.55, 0.95, 1.0), Color(1, 1, 1), Color(1.0, 0.35, 0.7)]

var _void: Texture2D
var _layers: Array[Texture2D] = []
var _glitch: Texture2D
var _fronts: Array = []
var _tick := 0
## This tick's blocks (see _block): where, what part of the glitch art, tint.
var _blocks_tick := -1
var _block_rects := PackedVector4Array()
var _block_srcs := PackedVector4Array()
var _block_tints := PackedColorArray()


func load_art() -> bool:
	var body := art("tide-body")
	var glitch := art("tide-glitch")
	if body.is_empty() or glitch.is_empty():
		return false
	_void = body[0]
	_glitch = glitch[0]
	_layers = art("tide-layer")
	return true


func begin(t: float, front_speed: float) -> void:
	super(t, front_speed)
	_tick = int(time * TICK_RATE)


func edge_steps() -> int:
	return 36


## Mostly still, but rows of it jump out or in for a tick or two.
func bulge(y: float) -> float:
	var row := floori(y / TEAR_ROW)
	var h := hash_of(row * 92821 + (_tick >> 1) * 68917)
	if h % 4 != 0:
		return sin(y * 0.05) * 2.0
	return float((h >> 4) % 25) - 12.0


func fill(points: PackedVector2Array) -> void:
	textured(points, _void, BODY_TINT)
	if _layers.size() > 0:
		var jump := Vector2(hash_of(_tick) % 128, hash_of(_tick + 7) % 128)
		textured(points, _layers[0], Color(1, 1, 1, 0.55), jump)
	if _layers.size() > 1:
		textured(points, _layers[1], Color.WHITE, Vector2(0.0, time * SCAN_SPEED))


func front(edge: PackedVector2Array, forward: Vector2, key: int) -> void:
	_fronts.append([edge, forward, key])


func finish() -> void:
	var jump := Vector2(hash_of(_tick * 3) % 128, hash_of(_tick * 3 + 1) % 128)
	for f: Array in _fronts:
		band(f[0], f[1] * GLOW_DEPTH, GLOW)
		band(f[0], -f[1] * CORRUPT_DEPTH, CORRUPT, _glitch, jump)
		band(f[0], f[1] * TEAR_DEPTH, TEAR, _glitch, -jump)
	for f: Array in _fronts:
		var edge: PackedVector2Array = f[0]
		var fwd: Vector2 = f[1]
		var split := edge.duplicate()
		for i in split.size():
			split[i] -= fwd * 2.0
		tide.draw_polyline(split, EDGE_SPLIT, 1.0)
		tide.draw_polyline(edge, Color(EDGE, EDGE.a * (0.7 + 0.3 * float(_tick % 3) / 2.0)), 1.0)
	var rebuild := _blocks_tick != _tick
	if rebuild:
		_blocks_tick = _tick
		_block_rects.clear()
		_block_srcs.clear()
		_block_tints.clear()
	for f: Array in _fronts:
		var fwd: Vector2 = f[1]
		var key: int = f[2]
		var j := 0
		for at: Vector2 in along(f[0], BLOCK_GAP):
			var h := hash_of(key * 3571 + j)
			if rebuild:
				for b in BLOCKS:
					_block(at, fwd, hash_of(h + b * 977))
			if h % 2 == 0:
				_derez(at, fwd, h)
			j += 1
	_fronts.clear()
	for i in _block_rects.size():
		var r := _block_rects[i]
		var src := _block_srcs[i]
		tide.draw_texture_rect_region(_glitch, Rect2(r.x, r.y, r.z, r.w), Rect2(src.x, src.y, src.z, src.w),
			_block_tints[i])


## Adds this tick's block of corrupted pixels torn out of the glitch art
## near front point `at` (if it has one): a horizontal slice (like a torn
## video line, whichever way the lane runs), held a few ticks then replaced.
func _block(at: Vector2, fwd: Vector2, h: int) -> void:
	var hold := 1 + (h >> 8) % 4
	var epoch := floori(float(_tick + (h >> 4) % 4) / hold)
	var g := hash_of(h * 31 + epoch * 7919)
	if g % 3 == 0:
		return
	var size := Vector2(4 + g % 44, 1 + (g >> 5) % 8)
	var spot := at + fwd * (float((g >> 8) % 56) - 42.0) + fwd.orthogonal() * float((g >> 14) % 9 - 4)
	var rect := Rect2((spot - size / 2.0).floor(), size)
	var tex_size := _glitch.get_size()
	var src := Vector4(float((g >> 18) % int(tex_size.x - size.x)),
		float((g >> 24) % int(tex_size.y - size.y)), size.x, size.y)
	if (g >> 12) % 4 == 0:
		# Split into red and cyan, either side.
		_add_block(rect.position + Vector2(2, 0), size, src, Color(1.0, 0.2, 0.4, 0.55))
		_add_block(rect.position - Vector2(2, 0), size, src, Color(0.2, 0.9, 1.0, 0.55))
	_add_block(rect.position, size, src, BLOCK_TINTS[(g >> 11) % BLOCK_TINTS.size()])


func _add_block(at: Vector2, size: Vector2, src: Vector4, tint: Color) -> void:
	_block_rects.append(Vector4(at.x, at.y, size.x, size.y))
	_block_srcs.append(src)
	_block_tints.append(tint)


## A pixel floating up off the front at `at` as it derezzes (it stays put
## along the lane as the front moves on), blinking out in steps.
func _derez(at: Vector2, fwd: Vector2, h: int) -> void:
	var life := DEREZ_LIFE * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var age := phase * life
	var spot := at - fwd * (4.0 + float((h >> 12) % 30) + speed * age) + Vector2(0.0, -age * DEREZ_RISE)
	var c := DEREZ_COLORS[(h >> 18) % DEREZ_COLORS.size()]
	c.a = floorf((1.0 - phase) * 4.0) / 4.0
	var px := 1.0 + float((h >> 21) % 3)
	tide.draw_rect(Rect2(spot.floor(), Vector2(px, px)), c)
