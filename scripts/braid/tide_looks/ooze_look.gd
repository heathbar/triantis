extends "res://scripts/braid/tide_looks/tide_look.gd"
## The junkyard's tide: toxic green ooze (art: pixel-art/junkyard/tide_hd.py).
## Behind the front, glossy sludge (tide-body) with bubbles swelling and
## sinking (tide-layer a, pulsing) and lighter swirls creeping across it
## (tide-layer b); the front is a bulging lip (tide-front frames laid along
## it as a ribbon: the lip, its dark meniscus, drips and a corroded stain
## ahead) under a sickly glow, in slow gloopy lobes. Bubbles swell and pop
## in the ooze near the front (tide-bubble frames) and toxic vapour rises.

## The lip ribbon runs this far behind the front edge (where its crest
## sits: tide_hd.py's LIP_ROW) and this far ahead of it.
const LIP_BACK := 22.0
const LIP_AHEAD := 18.0
const LIP_FPS := 6.0
## The sickly glow on the ground ahead.
const GLOW := Color(0.55, 1.0, 0.15, 0.34)
const GLOW_DEPTH := 36.0
## How fast the swirls creep (px/s), and how fast the bubble layer pulses.
const SWIRL_DRIFT := Vector2(-3.0, 2.0)
const BUBBLE_PULSE := 1.7
## Popping bubbles: one per BUBBLE_GAP along the front, somewhere up to
## BUBBLE_DEPTH behind it, each a loop of BUBBLE_LIFE (most of it unseen).
const BUBBLE_GAP := 9.0
const BUBBLE_DEPTH := 90.0
const BUBBLE_LIFE := 2.2
## The frames play over the first BUBBLE_SHOW of the loop.
const BUBBLE_SHOW := 0.45
## Toxic vapour rising.
const VAPOUR_LIFE := 3.2
const VAPOUR_RISE := 10.0
const VAPOUR_ALPHA := 0.55

var _sludge: Texture2D
var _layers: Array[Texture2D] = []
var _lip: Array[Texture2D] = []
var _bubble: Array[Texture2D] = []
var _vapour: Array[Texture2D] = []
var _fronts: Array = []


func load_art() -> bool:
	var body := art("tide-body")
	_lip = art("tide-front")
	if body.is_empty() or _lip.is_empty():
		return false
	_sludge = body[0]
	_layers = art("tide-layer")
	_bubble = art("tide-bubble")
	_vapour = art("tide-smoke")
	_vapour.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() > b.get_width())
	return true


## Slow, heavy lobes.
func bulge(y: float) -> float:
	return sin(y * 0.022 + time * 0.7) * 10.0 + sin(y * 0.07 + time * 1.2) * 4.0


func fill(points: PackedVector2Array) -> void:
	textured(points, _sludge, BODY_TINT)
	if _layers.size() > 0:
		var pulse := 0.55 + 0.45 * sin(time * BUBBLE_PULSE)
		textured(points, _layers[0], Color(1, 1, 1, pulse), Vector2(0.0, -2.0) * time)
	if _layers.size() > 1:
		textured(points, _layers[1], Color(1, 1, 1, 0.7), SWIRL_DRIFT * time)


func front(edge: PackedVector2Array, forward: Vector2, key: int) -> void:
	_fronts.append([edge, forward, key])


func finish() -> void:
	for f: Array in _fronts:
		band(f[0], f[1] * GLOW_DEPTH, GLOW)
	var frame := _lip[int(time * LIP_FPS) % _lip.size()]
	for f: Array in _fronts:
		ribbon(f[0], f[1], LIP_BACK, LIP_AHEAD, frame)
	for f: Array in _fronts:
		var fwd: Vector2 = f[1]
		var key: int = f[2]
		var j := 0
		for at: Vector2 in along(f[0], BUBBLE_GAP):
			var h := hash_of(key * 6151 + j)
			_pop(at, fwd, h)
			if (h >> 9) % 4 == 0:
				rising(_vapour, at - fwd * 10.0, fwd, h, VAPOUR_LIFE, VAPOUR_RISE, VAPOUR_ALPHA, 4.0)
			j += 1
	_fronts.clear()


## A bubble swelling and popping in the ooze behind front point `at` (it
## stays put as the front moves on).
func _pop(at: Vector2, fwd: Vector2, h: int) -> void:
	if _bubble.is_empty():
		return
	var life := BUBBLE_LIFE * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	if phase >= BUBBLE_SHOW:
		return
	var age := phase * life
	var depth := 6.0 + float((h >> 14) % int(BUBBLE_DEPTH))
	var spot := at - fwd * (depth + speed * age) + fwd.orthogonal() * float((h >> 20) % 7 - 3)
	var tex := _bubble[mini(int(phase / BUBBLE_SHOW * _bubble.size()), _bubble.size() - 1)]
	tide.draw_texture(tex, (spot - tex.get_size() / 2.0).floor())
