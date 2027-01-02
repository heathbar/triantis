extends RefCounted

const FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/explosion-1.png"),
	preload("res://assets/misc/explosion-2.png"),
	preload("res://assets/misc/explosion-3.png"),
	preload("res://assets/misc/explosion-4.png"),
	preload("res://assets/misc/explosion-5.png"),
	preload("res://assets/misc/explosion-6.png"),
]
const SMALL_FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/small-explosion-1.png"),
	preload("res://assets/misc/small-explosion-2.png"),
	preload("res://assets/misc/small-explosion-3.png"),
	preload("res://assets/misc/small-explosion-4.png"),
	preload("res://assets/misc/small-explosion-5.png"),
	preload("res://assets/misc/small-explosion-6.png"),
]
const FRAME_TIMES: Array[float] = [0.06, 0.07, 0.1, 0.1, 0.12, 0.15]
const DURATION := 0.6
const SIZE := 150.0
const SMALL_SIZE := 42.0
const SMALL_MAX_RADIUS := 36.0

const SMALL_SOUND := preload("res://assets/misc/small-explosion-1.wav")
## Quieter than the bomber's blast: the clip is louder, and small blasts come
## often.
const SMALL_VOLUME := 0.2
## So a burst of bomblets doesn't stack up into a roar.
const SMALL_SOUND_GAP := 0.06

const SCORCH := Color(0.06, 0.05, 0.05)
const SCORCH_RINGS := 9

static var _last_small_sound_ms := -1000000


static func is_small(radius: float) -> bool:
	return radius <= SMALL_MAX_RADIUS


static func play_small_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_small_sound_ms < int(SMALL_SOUND_GAP * 1000.0):
		return
	_last_small_sound_ms = now
	Global.play_sfx(SMALL_SOUND, SMALL_VOLUME)


static func frame_at(t: float) -> int:
	if t < 0.0:
		return -1
	var end := 0.0
	for i in FRAME_TIMES.size():
		end += FRAME_TIMES[i]
		if t < end:
			return i
	return -1


static func draw(c: CanvasItem, at: Vector2, t: float, radius: float, modulate := Color.WHITE) -> void:
	var i := frame_at(t)
	if i < 0:
		return
	var small := is_small(radius)
	var tex := SMALL_FRAMES[i] if small else FRAMES[i]
	var k := radius * 2.0 / (SMALL_SIZE if small else SIZE)
	c.draw_set_transform(at, 0.0, Vector2(k, k))
	c.draw_texture(tex, -(tex.get_size() / 2.0).floor(), modulate)
	c.draw_set_transform(Vector2.ZERO)


static func draw_scorch(c: CanvasItem, across: float, dark: float) -> void:
	var each := 1.0 - pow(1.0 - dark, 1.0 / SCORCH_RINGS)
	for i in SCORCH_RINGS:
		c.draw_circle(Vector2.ZERO, across / 2.0 * (1.0 - 0.75 * i / (SCORCH_RINGS - 1.0)), Color(SCORCH, each))
