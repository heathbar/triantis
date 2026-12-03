extends RefCounted
## A mortar shell dropping onto its target: the fireball (assets/misc/
## fireball-a..d, from fireball.png), ball first with its flames trailing up
## behind it, flickering through FRAMES. Used for everything the bosses drop
## from the sky: the Lighthouse's and the Vault's shells, the Crusher's
## rocks, the Tyrants modifier's mortars (braid_boss_mortars.gd) and the
## enraged bosses' barrage (boss_rampage.gd).
##
## It falls straight down from above the top of the screen at FALL_SPEED,
## so it shows up only for the last moment before it lands. A short warning
## that leaves too little time to fall the screen's height at that speed
## gets a faster fall, so it still starts off screen.

## The flicker: the ball stays put while the flames sway side to side,
## stretch and shrink, and the loose sparks at the tip drift up.
const FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/fireball-a.png"),
	preload("res://assets/misc/fireball-b.png"),
	preload("res://assets/misc/fireball-c.png"),
	preload("res://assets/misc/fireball-d.png"),
]
## Seconds per frame.
const FRAME_TIME := 0.07
## Where the ball's centre is in the frames (pixels from their top-left).
const BALL := Vector2(10, 34)
const FALL_SPEED := 360.0


## Draws the shell (on `c`) landing on `at` in `left` seconds, out of a
## `warning` seconds from firing to landing.
static func draw(c: CanvasItem, at: Vector2, left: float, warning: float) -> void:
	if left <= 0.0:
		return
	# The screen's top edge and height, in c's coordinates.
	var to_local := c.get_global_transform_with_canvas().affine_inverse()
	var screen := c.get_viewport_rect()
	var on_screen := c.get_global_transform_with_canvas() * at
	var top := (to_local * Vector2(on_screen.x, screen.position.y)).y
	var height := (to_local * Vector2(on_screen.x, screen.end.y)).y - top
	var below := FRAMES[0].get_height() - BALL.y  # (rows of the art under the ball's centre)
	var speed := maxf(FALL_SPEED, (height + FRAMES[0].get_height()) / maxf(warning, 0.01))
	var ball := Vector2(at.x, at.y - left * speed).round()
	if ball.y + below <= top:
		return  # (still above the screen)
	var step := int(Time.get_ticks_msec() / (FRAME_TIME * 1000.0)) + int(at.x + at.y)
	c.draw_texture(FRAMES[posmod(step, FRAMES.size())], ball - BALL)
