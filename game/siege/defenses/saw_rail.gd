extends "res://game/siege/siege_defense.gd"

const STEP := 4.0
const BLADE := 9.0
const SPIN := 4
const SPIN_FRAME := 0.03
const NEAR := 70.0
const RAIL := [Color(0.13, 0.13, 0.16), Color(0.42, 0.42, 0.47), Color(0.66, 0.66, 0.7)]

var _along := Vector2.RIGHT
var _from := 0.0
var _to := 0.0
var _at := 0.0
var _way := 1.0
var _hit := {}
var _saw: Layer


func _ready() -> void:
	super()
	var up: Vector2 = game.up_lane(position)
	_along = Vector2.RIGHT if absf(up.y) > absf(up.x) else Vector2.DOWN
	_from = -_free(-_along)
	_to = _free(_along)
	if not ghost:
		_saw = _beside(_draw_saw, position)


func _free(way: Vector2) -> float:
	var out := 0.0
	while out + STEP <= stat("range") and game.map.is_floor_at(position + way * (out + STEP + BLADE)):
		out += STEP
	return out


func set_rubble(on: bool) -> void:
	super(on)
	_saw.visible = not on


func _animate(delta: float) -> void:
	var goal := 0.0
	if game.is_wave_running() and _jammed == 0.0 and game.crowd.nearest(global_position, stat("range") + NEAR):
		goal = _to if _way > 0.0 else _from
	_at = move_toward(_at, goal, stat("speed") * delta)
	if _at == goal:
		_way = -_way
	_saw.position = position + _along * _at
	_saw.queue_redraw()


func _act(_delta: float) -> void:
	if _jammed > 0.0 or _jammed_by(_standing_on()):
		return
	for enemy: Enemy in game.crowd.within(_saw.position, BLADE):
		var id := enemy.get_instance_id()
		if _age - _hit.get(id, -INF) >= stat("interval"):
			_hit[id] = _age
			_hurt(enemy, _damage())
	if _hit.size() > 100:
		_hit.clear()


func _frame() -> int:
	return 0 if _along == Vector2.RIGHT else 1


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble:
		return
	var side := _along.orthogonal()
	for i in 3:
		var off := side * (i - 1)
		canvas.draw_line(_along * (_from - 4.0) + off, _along * (_to + 4.0) + off, RAIL[[1, 0, 2][i]], 1.0)
	for end: float in [_from - 5.0, _to + 5.0]:
		canvas.draw_rect(Rect2((_along * end).round() - Vector2(2, 2), Vector2(5, 5)), RAIL[0])
		canvas.draw_rect(Rect2((_along * end).round() - Vector2(1, 1), Vector2(3, 3)), RAIL[1])


func _draw_saw(canvas: CanvasItem) -> void:
	var moving: bool = game.is_wave_running() and _at != 0.0
	var frame := _frame() * SPIN + (int(_age / SPIN_FRAME) % SPIN if moving else 0)
	draw_art(canvas, "saw_blade", SPIN * 2, frame, Vector2.ZERO, ActTheme.shadow_ink(), true)
	draw_art(canvas, "saw_blade", SPIN * 2, frame, Vector2.ZERO, _tint())
