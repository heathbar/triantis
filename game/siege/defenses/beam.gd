extends "res://game/siege/defenses/shooter.gd"

const FADE := 0.12
const SPARKLE_FRAME := 0.12

var _held_for := 0.0
var _held: Enemy
var _ends: Array = []
var _beam_left := 0.0


func _animate(delta: float) -> void:
	super(delta)
	_beam_left = maxf(_beam_left - delta, 0.0)


func _spot() -> Vector2:
	return _target.global_position


func _act(delta: float) -> void:
	super(delta)
	if is_instance_valid(_target) and not _target.is_dead() and _target == _held:
		_held_for += delta
	else:
		_held_for = 0.0
		_held = _target if is_instance_valid(_target) else null


func _heat() -> float:
	return minf(1.0 + stat("ramp") * _held_for, maxf(stat("most"), 1.0))


func _fire() -> void:
	var at := _target.global_position
	var damage := _damage(stat("damage") * _heat())
	_ends = [_target]
	if item.has("chain"):
		var near: Array[Enemy] = game.crowd.within(at, stat("chain_range"))
		near.erase(_target)
		near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
			return at.distance_squared_to(a.global_position) < at.distance_squared_to(b.global_position))
		_ends.append_array(near.slice(0, int(stat("chain"))))
	_beam_left = stat("interval") + FADE
	for enemy: Enemy in _ends:
		_hurt(enemy, damage)


func _frame() -> int:
	return super() if item.has("tip") else int(_age / SPARKLE_FRAME) % _frames()


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble or _beam_left <= 0.0 or _ends.is_empty() or not is_instance_valid(_ends[0]):
		return
	var from := _head() + (TurretArt.muzzle(_aim, stat("tip")) if item.has("tip") else Vector2.ZERO)
	var first := to_local(_ends[0].global_position)
	var fade := minf(_beam_left / FADE, 1.0)
	var heat := (_heat() - 1.0) / maxf(stat("most") - 1.0, 1.0)
	var colors: Array = item["beam"]
	_draw_beam(canvas, from, first, colors[0].lerp(Color(1.0, 0.9, 0.5), heat * 0.6), 1.0 + heat, fade)
	for i in range(1, _ends.size()):
		if is_instance_valid(_ends[i]):
			_draw_beam(canvas, first, to_local(_ends[i].global_position), colors[i % colors.size()], 0.8, fade)


func _draw_beam(canvas: CanvasItem, a: Vector2, b: Vector2, color: Color, wide: float, fade: float) -> void:
	var flicker := 0.85 + 0.15 * sin(_age * 60.0)
	canvas.draw_line(a, b, Color(color, 0.22 * fade * flicker), 6.0 * wide)
	canvas.draw_line(a, b, Color(color, 0.8 * fade), 2.0 * wide)
	canvas.draw_line(a, b, Color(1, 1, 1, 0.9 * fade), 1.0)
	canvas.draw_circle(b, 4.0 * wide, Color(color, 0.45 * fade * flicker))
	canvas.draw_circle(b, 1.5 * wide, Color(1, 1, 1, 0.9 * fade))
