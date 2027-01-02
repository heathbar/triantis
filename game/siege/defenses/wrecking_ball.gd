extends "res://game/siege/siege_defense.gd"

const BALL := 9.0
const BALL_UP := 9.0
const MAST := Vector2(0, -30)
const IDLE := 0.2
const LINK := 5.0
const ONCE_PER := 0.6
const LINK_COLOR := Color(0.36, 0.36, 0.4)

var _turn := 0.0
var _fast := 0.0
var _hit := {}
var _ball: Layer


func _ready() -> void:
	super()
	if ghost:
		return
	_turn = randf() * TAU
	_ball = _beside(_draw_ball, position + _out())


func can_echo() -> bool:
	return false


func set_rubble(on: bool) -> void:
	super(on)
	_ball.visible = not on


func _out() -> Vector2:
	return Vector2.from_angle(_turn) * stat("range")


func _animate(delta: float) -> void:
	var busy: bool = game.is_wave_running() and game.crowd.nearest(global_position, stat("range") * 1.6) != null
	_fast = move_toward(_fast, 1.0 if busy else 0.0, delta * 1.5)
	_turn += TAU / stat("interval") * lerpf(IDLE, 1.0, _fast) * (1.0 + aided("haste")) * delta
	_ball.position = position + _out()
	_ball.queue_redraw()


func _act(_delta: float) -> void:
	var along := Vector2.from_angle(_turn + PI / 2.0)
	for enemy: Enemy in game.crowd.within(_ball.position, BALL):
		var id := enemy.get_instance_id()
		if _turn - _hit.get(id, -INF) < TAU * ONCE_PER:
			continue
		_hit[id] = _turn
		_shove(enemy, (along + _out().normalized()).normalized() * effect(stat("shove")))
		_hurt(enemy, _damage())
	if _hit.size() > 100:
		_hit.clear()


func _draw_ball(canvas: CanvasItem) -> void:
	draw_art(canvas, "wrecking_ball_ball", 1, 0, Vector2.ZERO, ActTheme.shadow_ink(), true)
	var from: Vector2 = position + MAST - canvas.position
	var to := Vector2(0, -BALL_UP - 7.0)
	var links := int(from.distance_to(to) / LINK)
	for i in links:
		var p := from.lerp(to, (i + 0.5) / links)
		p.y += sin(PI * (i + 0.5) / links) * lerpf(9.0, 2.0, _fast)
		canvas.draw_rect(Rect2(p.round(), Vector2(3, 1) if i % 2 else Vector2(2, 2)), LINK_COLOR.lightened(0.25 * (i % 2)))
	draw_art(canvas, "wrecking_ball_ball", 1, 0, Vector2(0, -BALL_UP))
