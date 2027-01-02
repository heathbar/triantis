extends "res://game/braid/tide_looks/tide_look.gd"

const FLAME_FRAMES := 8
const FLAME_FPS := 12.0
const FLAME_GAP := 9.0
const HEAT_GLOW := Color(1.0, 0.52, 0.14, 0.42)
const HEAT_DEPTH := 30.0
const SMOULDER_GLOW := Color(1.0, 0.36, 0.08, 0.5)
const SMOULDER_DEPTH := 120.0
## World-aligned so they stay put as the front moves on; the two layers pulse out
## of step, so they twinkle.
const EMBER_DEPTH := 110.0
const EMBER_PULSE := 2.3
const SPARK_HOT := Color(1.0, 0.78, 0.3)
const SPARK_DIM := Color(0.6, 0.14, 0.05)
const SPARK_LIFE := 0.8
const SPARK_RISE := 70.0
const SMOKE_LIFE := 2.8
const SMOKE_RISE := 16.0
const SMOKE_ALPHA := 0.7

var _ash: Texture2D
var _flames: Array[Texture2D] = []
var _smoke: Array[Texture2D] = []
var _embers: Array[Texture2D] = []
var _fronts: Array = []


func load_art() -> bool:
	var body := art("tide-body")
	if body.is_empty():
		return false
	_ash = body[0]
	_flames = art("tide-flame", 1)
	_flames.append_array(art("tide-flame", 2))
	_smoke = art("tide-smoke")
	_smoke.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() > b.get_width())
	_embers = art("tide-embers")
	return not _flames.is_empty()


func fill(points: PackedVector2Array) -> void:
	textured(points, _ash, BODY_TINT)


func front(edge: PackedVector2Array, forward: Vector2, key: int) -> void:
	_fronts.append([edge, forward, key])


## Flames nearest the bottom of the screen are drawn last, so they stand in
## front.
func finish() -> void:
	for f: Array in _fronts:
		band(f[0], f[1] * HEAT_DEPTH, HEAT_GLOW)
		band(f[0], -f[1] * SMOULDER_DEPTH, SMOULDER_GLOW)
		for i in _embers.size():
			var pulse := 0.6 + 0.4 * sin(time * EMBER_PULSE + i * PI) + 0.1 * sin(time * 7.3 + i)
			band(f[0], -f[1] * EMBER_DEPTH, Color(1, 1, 1, clampf(pulse, 0.0, 1.0)), _embers[i])
	var flames: Array[Vector4] = []
	var anchors := PackedVector2Array()
	var forwards := PackedVector2Array()
	var hashes := PackedInt32Array()
	for f: Array in _fronts:
		var edge: PackedVector2Array = f[0]
		var fwd: Vector2 = f[1]
		var key: int = f[2]
		# Flames rise up the screen: pulled back a little so their tips don't
		# reach far past the front onto grass that isn't burning.
		var back := -fwd * (absf(fwd.x) * 8.0 + maxf(0.0, -fwd.y) * 18.0)
		var j := 0
		for at: Vector2 in along(edge, FLAME_GAP):
			var h := hash_of(key * 4099 + j)
			var spot := at + back + fwd * (float(h % 5) - 2.0) * 1.5
			# y first, so they sort top to bottom.
			var sheet := 0 if (h >> 3) % 3 != 0 or _flames.size() < 2 else 1
			flames.append(Vector4(spot.y, spot.x, sheet, (h >> 6) % FLAME_FRAMES))
			# The grass the front has just passed is still burning down, thicker
			# in some stretches.
			var thick := 0.5 + 0.5 * sin(j * 0.45 + key * 1.7)
			if float((h >> 10) % 100) < 25.0 + 55.0 * thick:
				var behind := spot - fwd * (12.0 + float((h >> 11) % 8))
				flames.append(Vector4(behind.y, behind.x, sheet, (h >> 14) % FLAME_FRAMES))
			if float((h >> 17) % 100) < 10.0 + 40.0 * thick and _flames.size() > 1:
				var dying := spot - fwd * (26.0 + float((h >> 19) % 12))
				flames.append(Vector4(dying.y, dying.x, 1, (h >> 22) % FLAME_FRAMES))
			anchors.append(spot)
			forwards.append(fwd)
			hashes.append(h)
			j += 1
	_fronts.clear()
	flames.sort()
	var tick := int(time * FLAME_FPS)
	for e in flames:
		var tex := _flames[int(e.z)]
		var w := float(tex.get_width()) / FLAME_FRAMES
		var hgt := float(tex.get_height())
		var frame := (tick + int(e.w)) % FLAME_FRAMES
		tide.draw_texture_rect_region(tex, Rect2(floorf(e.y - w / 2.0), floorf(e.x - hgt + 2.0), w, hgt),
			Rect2(frame * w, 0.0, w, hgt))
	for i in anchors.size():
		var h := hashes[i]
		if (h >> 16) % 3 == 0:
			_spark(anchors[i], forwards[i], h)
		if (h >> 20) % 2 == 0:
			rising(_smoke, anchors[i], forwards[i], h, SMOKE_LIFE, SMOKE_RISE, SMOKE_ALPHA, 30.0)


func _spark(at: Vector2, fwd: Vector2, h: int) -> void:
	var life := SPARK_LIFE * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var age := phase * life
	var drift := (float((h >> 13) % 21) - 10.0) * age * 2.0
	var spot := at - fwd * speed * age + Vector2(drift + sin(age * 9.0 + h) * 2.0,
		-12.0 - age * SPARK_RISE)
	var c := SPARK_HOT.lerp(SPARK_DIM, phase)
	c.a = 1.0 - phase * phase
	tide.draw_rect(Rect2(spot.floor(), Vector2.ONE), c)
