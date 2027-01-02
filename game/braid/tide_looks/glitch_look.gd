extends "res://game/braid/tide_looks/tide_look.gd"

## Everything glitchy changes on a tick, not smoothly.
const TICK_RATE := 12.0
const TEAR_ROW := 20.0
const GLOW := Color(0.3, 0.85, 1.0, 0.2)
const GLOW_DEPTH := 26.0
const EDGE := Color(0.55, 0.95, 1.0, 0.9)
const EDGE_SPLIT := Color(1.0, 0.25, 0.45, 0.6)
const SCAN_SPEED := 46.0
const CORRUPT_DEPTH := 56.0
const CORRUPT := Color(1, 1, 1, 0.85)
const TEAR_DEPTH := 14.0
const TEAR := Color(1, 1, 1, 0.5)
## Only worked out once a tick, since they only change then.
const BLOCK_GAP := 9.0
const BLOCKS := 2
const DEREZ_LIFE := 1.3
const DEREZ_RISE := 26.0
const BLOCK_TINTS: Array[Color] = [Color(0.55, 1.0, 1.0), Color(1.0, 0.45, 0.85), Color.WHITE, Color.WHITE]
const DEREZ_COLORS: Array[Color] = [Color(0.55, 0.95, 1.0), Color(1, 1, 1), Color(1.0, 0.35, 0.7)]

var _void: Texture2D
var _layers: Array[Texture2D] = []
var _glitch: Texture2D
var _fronts: Array = []
var _tick := 0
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


## Always a horizontal slice, whichever way the lane runs: like a torn video
## line.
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
		_add_block(rect.position + Vector2(2, 0), size, src, Color(1.0, 0.2, 0.4, 0.55))
		_add_block(rect.position - Vector2(2, 0), size, src, Color(0.2, 0.9, 1.0, 0.55))
	_add_block(rect.position, size, src, BLOCK_TINTS[(g >> 11) % BLOCK_TINTS.size()])


func _add_block(at: Vector2, size: Vector2, src: Vector4, tint: Color) -> void:
	_block_rects.append(Vector4(at.x, at.y, size.x, size.y))
	_block_srcs.append(src)
	_block_tints.append(tint)


## It stays put along the lane as the front moves on.
func _derez(at: Vector2, fwd: Vector2, h: int) -> void:
	var life := DEREZ_LIFE * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var age := phase * life
	var spot := at - fwd * (4.0 + float((h >> 12) % 30) + speed * age) + Vector2(0.0, -age * DEREZ_RISE)
	var c := DEREZ_COLORS[(h >> 18) % DEREZ_COLORS.size()]
	c.a = floorf((1.0 - phase) * 4.0) / 4.0
	var px := 1.0 + float((h >> 21) % 3)
	tide.draw_rect(Rect2(spot.floor(), Vector2(px, px)), c)
