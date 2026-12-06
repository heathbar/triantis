extends "res://scripts/braid/tide_looks/tide_look.gd"
## The ocean's tide: a wave breaking along the lane (art:
## pixel-art/ocean/tide_hd.py). Behind the front the calm, clear sea of the
## act's ground is rough open water (tide-body) churning with foam and
## glints (tide-layer a, b sliding across it); the front is the wave's crest
## (tide-front frames laid along it as a ribbon: white water churning
## behind, the white foaming lip on the edge, the wave's glassy face dropping
## away ahead with foam at its foot), throwing up spray and mist.

## The crest ribbon runs this far behind the front edge (where its lip
## sits: tide_hd.py's LIP_ROW) and this far ahead of it.
const CREST_BACK := 34.0
const CREST_AHEAD := 38.0
const CREST_FPS := 8.0
## How fast the foam runs along the crest (px/s): the wave peeling.
const CREST_PEEL := 14.0
## How fast the foam and glint layers slide across the water (px/s).
const FOAM_DRIFT := Vector2(-7.0, 4.0)
const GLINT_DRIFT := Vector2(5.0, -3.0)
## White water: the foam layer churning behind the crest, fading out
## over this depth.
const WHITEWATER_DEPTH := 110.0
const WHITEWATER := Color(1, 1, 1, 0.9)
## The sand just ahead of the wave is wet: darker, fading out over this.
const WET := Color(0.02, 0.08, 0.2, 0.35)
const WET_DEPTH := 40.0
## Spray: droplets thrown up off the crest every SPRAY_GAP along it.
const SPRAY_GAP := 7.0
const SPRAY_LIFE := 0.9
const SPRAY := Color(0.9, 0.97, 1.0)
## Mist rising off the crest.
const MIST_LIFE := 2.0
const MIST_RISE := 14.0
const MIST_ALPHA := 0.45

var _water: Texture2D
var _layers: Array[Texture2D] = []
var _crest: Array[Texture2D] = []
var _mist: Array[Texture2D] = []
var _fronts: Array = []


func load_art() -> bool:
	var body := art("tide-body")
	_crest = art("tide-front")
	if body.is_empty() or _crest.is_empty():
		return false
	_water = body[0]
	_layers = art("tide-layer")
	_mist = art("tide-smoke")
	_mist.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() > b.get_width())
	return true


## A slow, rolling swell.
func bulge(y: float) -> float:
	return sin(y * 0.028 + time * 1.4) * 8.0 + sin(y * 0.083 - time * 2.1) * 3.0


func fill(points: PackedVector2Array) -> void:
	textured(points, _water, BODY_TINT)
	for i in _layers.size():
		var drift := FOAM_DRIFT if i == 0 else GLINT_DRIFT
		var alpha := 0.7 if i == 0 else 0.3 + 0.25 * sin(time * 3.1)
		textured(points, _layers[i], Color(1, 1, 1, alpha), drift * time)


func front(edge: PackedVector2Array, forward: Vector2, key: int) -> void:
	_fronts.append([edge, forward, key])


## Wet sand, then the crests on top of every fill, then spray and mist.
func finish() -> void:
	for f: Array in _fronts:
		band(f[0], f[1] * WET_DEPTH, WET)
	if not _layers.is_empty():
		for f: Array in _fronts:
			band(f[0], -f[1] * WHITEWATER_DEPTH, WHITEWATER, _layers[0], FOAM_DRIFT * time * 2.0)
	var frame := _crest[int(time * CREST_FPS) % _crest.size()]
	for f: Array in _fronts:
		ribbon(f[0], f[1], CREST_BACK, CREST_AHEAD, frame, time * CREST_PEEL)
	for f: Array in _fronts:
		var fwd: Vector2 = f[1]
		var key: int = f[2]
		var j := 0
		for at: Vector2 in along(f[0], SPRAY_GAP):
			var h := hash_of(key * 7919 + j)
			_droplet(at, fwd, h)
			if (h >> 9) % 3 == 0:
				rising(_mist, at, fwd, h, MIST_LIFE, MIST_RISE, MIST_ALPHA, 6.0)
			j += 1
	_fronts.clear()


## A drop of spray thrown up and ahead off the crest at `at`, falling back.
func _droplet(at: Vector2, fwd: Vector2, h: int) -> void:
	var life := SPRAY_LIFE * (0.6 + 0.8 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var throw := 10.0 + float((h >> 12) % 24)          # how far ahead it lands
	var up := 14.0 + float((h >> 17) % 18)             # how high it goes
	var spot := at + fwd * (throw * phase - 2.0) + Vector2(0.0, -up * 4.0 * phase * (1.0 - phase))
	var c := SPRAY
	c.a = 0.9 * (1.0 - phase * phase)
	tide.draw_rect(Rect2(spot.floor(), Vector2.ONE * (2.0 if (h >> 22) % 5 == 0 else 1.0)), c)
