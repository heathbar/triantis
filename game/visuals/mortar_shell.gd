extends RefCounted
## A short warning leaves too little time to fall the screen's height at
## FALL_SPEED, so it gets a faster fall and still starts off screen.

const FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/fireball-a.png"),
	preload("res://assets/misc/fireball-b.png"),
	preload("res://assets/misc/fireball-c.png"),
	preload("res://assets/misc/fireball-d.png"),
]
const FRAME_TIME := 0.07
const BALL := Vector2(10, 34)
const FALL_SPEED := 360.0


static func draw(c: CanvasItem, at: Vector2, left: float, warning: float) -> void:
	if left <= 0.0:
		return
	var to_local := c.get_global_transform_with_canvas().affine_inverse()
	var screen := c.get_viewport_rect()
	var on_screen := c.get_global_transform_with_canvas() * at
	var top := (to_local * Vector2(on_screen.x, screen.position.y)).y
	var height := (to_local * Vector2(on_screen.x, screen.end.y)).y - top
	var below := FRAMES[0].get_height() - BALL.y
	var speed := maxf(FALL_SPEED, (height + FRAMES[0].get_height()) / maxf(warning, 0.01))
	var ball := Vector2(at.x, at.y - left * speed).round()
	if ball.y + below <= top:
		return
	var step := int(Time.get_ticks_msec() / (FRAME_TIME * 1000.0)) + int(at.x + at.y)
	c.draw_texture(FRAMES[posmod(step, FRAMES.size())], ball - BALL)
