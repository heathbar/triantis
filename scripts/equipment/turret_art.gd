extends RefCounted
## The Turret's art (pixel-art/equipment/turret.py): a sentry gun on a
## folding tripod, seen from the game's 3/4 camera. It can't just be turned
## flat, so the sheet holds FRAMES frames side by side, frame k aimed at
## screen angle k * TAU / FRAMES (0 = right, PI / 2 = down). Drawn for the
## Engineer's Turret (scripts/equipment/turret.gd), Siege's gun turret
## (scripts/siege/siege_defense.gd) and the tutorial.

const SHEET := preload("res://assets/weapons/equipment/turret.png")
const FRAMES := 32
const FRAME_SIZE := Vector2(51, 48)
## Where the gun turns (the middle of its head), the same pixel in every
## frame. The tripod stands FEET px below it.
const PIVOT := Vector2(23, 17)
const FEET := 16.0
## The muzzle is TIP px out along the barrel, which the camera squashes to
## SQUASH of its length up and down the screen (sin 38 degrees, its tilt),
## and LIFT px below the pivot.
const TIP := 23.24
const SQUASH := 0.6157
const LIFT := 0.44


## The frame drawn for aim `aim` (radians, screen).
static func frame(aim: float) -> int:
	return posmod(roundi(aim / TAU * FRAMES), FRAMES)


## Draws the turret on `canvas`, its pivot at `at`, aimed at `aim`.
static func draw(canvas: CanvasItem, at: Vector2, aim: float) -> void:
	canvas.draw_texture_rect_region(SHEET, Rect2((at - PIVOT).round(), FRAME_SIZE),
		Rect2(Vector2(frame(aim) * FRAME_SIZE.x, 0.0), FRAME_SIZE))


## The muzzle of the frame drawn for `aim`, from the pivot (shots start here).
static func muzzle(aim: float) -> Vector2:
	var a := frame(aim) * TAU / FRAMES
	var t := atan2(sin(a) / SQUASH, cos(a))
	return Vector2(cos(t), sin(t) * SQUASH) * TIP + Vector2(0.0, LIFT)
