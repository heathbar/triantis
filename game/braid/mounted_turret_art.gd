extends RefCounted
## Seen from the game's 3/4 camera, the gun can't just be turned flat, so its
## sheet has a frame for every angle.

const GUN := preload("res://assets/misc/mounted-turret.png")
const BASE := preload("res://assets/misc/mounted-turret-base.png")
const FRAMES := 32
const GUN_SIZE := Vector2(75, 52)
const GUN_DECK := Vector2(36, 29)
const GUN_HEIGHT := 9.0
const BASE_SIZE := Vector2(44, 44)
## The camera squashes the barrels to SQUASH of their length up and down the
## screen (sin 38 degrees, its tilt).
const TIP := 30.6
const SQUASH := 0.6157
const MUZZLE_HEIGHT := 9.22
const BARREL_GAP := 3.0
const FLASH := Color(1.0, 0.88, 0.45)


static func frame(aim: float) -> int:
	return posmod(roundi(aim / TAU * FRAMES), FRAMES)


static func draw(canvas: CanvasItem, at: Vector2, facing: Vector2, aim: float) -> void:
	var b := posmod(roundi(facing.angle() / (PI / 2.0)), 4)
	canvas.draw_texture_rect_region(BASE, Rect2((at - BASE_SIZE / 2.0).round(), BASE_SIZE),
		Rect2(Vector2(b * BASE_SIZE.x, 0.0), BASE_SIZE))
	canvas.draw_texture_rect_region(GUN, Rect2((at - GUN_DECK).round(), GUN_SIZE),
		Rect2(Vector2(frame(aim) * GUN_SIZE.x, 0.0), GUN_SIZE))


static func muzzle(aim: float, side := 0) -> Vector2:
	var a := frame(aim) * TAU / FRAMES
	var t := atan2(sin(a) / SQUASH, cos(a))
	var along := Vector2(cos(t), sin(t) * SQUASH)
	var across := Vector2(-sin(t), cos(t) * SQUASH)
	return along * TIP + across * BARREL_GAP * side + Vector2(0.0, -MUZZLE_HEIGHT)


static func draw_flash(canvas: CanvasItem, at: Vector2, aim: float, side: int) -> void:
	var tip := at + muzzle(aim, side)
	canvas.draw_circle(tip, 3.0, Color(FLASH, 0.85))
	canvas.draw_circle(tip, 1.5, Color.WHITE)
