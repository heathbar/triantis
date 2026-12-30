extends "res://scripts/siege/siege_defense.gd"

const EVERY := 1.0
const SPARK_TIME := 0.4

var _working := 0.0
var _sparks := {}


func _animate(delta: float) -> void:
	_working = maxf(_working - delta, 0.0)
	for at: Vector2 in _sparks.keys():
		_sparks[at] -= delta
		if _sparks[at] <= 0.0:
			_sparks.erase(at)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	for other in get_tree().get_nodes_in_group("siege_defenses"):
		if other == self or other.rubble or not other.solid or other.hp >= other.max_hp:
			continue
		if global_position.distance_to(other.global_position) <= stat("range"):
			other.mend(other.max_hp * stat("heal") * pow(SiegeDefenses.LEVEL_POWER, level - 1) * power)
			_working = EVERY
			_sparks[to_local(other.global_position)] = SPARK_TIME


func _frame() -> int:
	return 1 if _working > 0.0 else 0


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	for at: Vector2 in _sparks:
		var t: float = 1.0 - _sparks[at] / SPARK_TIME
		var p := at + Vector2(0, -14.0 - 10.0 * t)
		var c := Color(0.45, 1.0, 0.6, 1.0 - t)
		canvas.draw_rect(Rect2(p - Vector2(3, 1), Vector2(6, 2)), c)
		canvas.draw_rect(Rect2(p - Vector2(1, 3), Vector2(2, 6)), c)
