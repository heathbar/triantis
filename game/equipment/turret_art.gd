extends RefCounted
## Seen from the game's 3/4 camera, so it can't just be turned flat: each aim
## direction has its own frame.

const SHEET := preload("res://assets/weapons/equipment/turret.png")
const MINI_SHEET := preload("res://assets/weapons/equipment/mini_turret.png")
const MINI_TIP := 12.08
const FRAMES := 32
const PIVOT := Vector2(23, 17)
const FEET := 16.0
## The camera squashes the barrel to SQUASH of its length up and down the screen
## (sin 38 degrees, its tilt).
const TIP := 23.24
const SQUASH := 0.6157
const LIFT := 0.44


static func frame(aim: float) -> int:
	return posmod(roundi(aim / TAU * FRAMES), FRAMES)


static func draw(canvas: CanvasItem, at: Vector2, aim: float, sheet: Texture2D = SHEET) -> void:
	var size := sheet.get_size() / Vector2(FRAMES, 1)
	canvas.draw_texture_rect_region(sheet, Rect2((at - PIVOT).round(), size),
		Rect2(Vector2(frame(aim) * size.x, 0.0), size))


static func muzzle(aim: float, tip := TIP) -> Vector2:
	var a := frame(aim) * TAU / FRAMES
	var t := atan2(sin(a) / SQUASH, cos(a))
	return Vector2(cos(t), sin(t) * SQUASH) * tip + Vector2(0.0, LIFT)
