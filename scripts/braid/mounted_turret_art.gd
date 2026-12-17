extends RefCounted
## The gun-port turret's art (pixel-art/equipment/turret.py): a steel deck
## that fills the port, and a twin heavy machine gun behind an armour shield
## on a pedestal in the middle of it. Drawn for scripts/braid/braid_turret.gd
## and the tutorial.
##
## Seen from the game's 3/4 camera, the gun can't just be turned flat: its
## sheet holds FRAMES frames side by side, frame k aimed at screen angle
## k * TAU / FRAMES (0 = right, PI / 2 = down). The deck has 4 frames, for a
## port facing right, down, left and up (its hazard stripes on the edge that
## faces the lane it fires into).

const GUN := preload("res://assets/misc/mounted-turret.png")
const BASE := preload("res://assets/misc/mounted-turret-base.png")
const FRAMES := 32
const GUN_SIZE := Vector2(75, 52)
## In every gun frame, the point on the deck under the gun's pivot (the
## middle of the port). The pivot is GUN_HEIGHT px above it.
const GUN_DECK := Vector2(36, 29)
const GUN_HEIGHT := 9.0
## Deck frames: the port's middle is in the middle of each.
const BASE_SIZE := Vector2(44, 44)
## The muzzles are TIP px out along the barrels, which the camera squashes
## to SQUASH of their length up and down the screen (sin 38 degrees, its
## tilt), MUZZLE_HEIGHT px above the deck, and BARREL_GAP px either side of
## the middle.
const TIP := 30.6
const SQUASH := 0.6157
const MUZZLE_HEIGHT := 9.22
const BARREL_GAP := 3.0
const FLASH := Color(1.0, 0.88, 0.45)


## The gun frame drawn for aim `aim` (radians, screen).
static func frame(aim: float) -> int:
	return posmod(roundi(aim / TAU * FRAMES), FRAMES)


## Draws the deck and gun on `canvas`, the port's middle at `at`, the port
## facing `facing` (Vector2.UP, DOWN, LEFT or RIGHT), the gun aimed at `aim`.
static func draw(canvas: CanvasItem, at: Vector2, facing: Vector2, aim: float) -> void:
	var b := posmod(roundi(facing.angle() / (PI / 2.0)), 4)
	canvas.draw_texture_rect_region(BASE, Rect2((at - BASE_SIZE / 2.0).round(), BASE_SIZE),
		Rect2(Vector2(b * BASE_SIZE.x, 0.0), BASE_SIZE))
	canvas.draw_texture_rect_region(GUN, Rect2((at - GUN_DECK).round(), GUN_SIZE),
		Rect2(Vector2(frame(aim) * GUN_SIZE.x, 0.0), GUN_SIZE))


## A muzzle of the frame drawn for `aim`, from the port's middle: `side`
## -1 or 1 for the left or right barrel (looking along the gun), 0 between.
static func muzzle(aim: float, side := 0) -> Vector2:
	var a := frame(aim) * TAU / FRAMES
	var t := atan2(sin(a) / SQUASH, cos(a))
	var along := Vector2(cos(t), sin(t) * SQUASH)
	var across := Vector2(-sin(t), cos(t) * SQUASH)
	return along * TIP + across * BARREL_GAP * side + Vector2(0.0, -MUZZLE_HEIGHT)


## A muzzle flash at barrel `side` (see muzzle), the port's middle at `at`.
static func draw_flash(canvas: CanvasItem, at: Vector2, aim: float, side: int) -> void:
	var tip := at + muzzle(aim, side)
	canvas.draw_circle(tip, 3.0, Color(FLASH, 0.85))
	canvas.draw_circle(tip, 1.5, Color.WHITE)
