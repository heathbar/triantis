extends "res://game/siege/siege_defense.gd"

const LINGERS := 0.8

var _cold := {}
var _depth := 0.0


func start_build_phase() -> void:
	super()
	_cold.clear()


func _animate(delta: float) -> void:
	_depth = maxf(_depth - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	_cooldown = stat("interval")
	var on := _standing_on()
	if on.is_empty() or _jammed_by(on):
		return
	for enemy in on:
		if not _may_hold(enemy):
			enemy.keep_slowed(stat("slow"), LINGERS)
			continue
		var id := enemy.get_instance_id()
		_cold[id] = _cold.get(id, 0) + 1
		_depth = maxf(_depth, float(_cold[id]) / stat("steps"))
		if _cold[id] >= int(stat("steps")):
			_cold.erase(id)
			var seconds := effect(stat("freeze"))
			_hold(enemy, seconds)
			enemy.apply_slow(0.0, seconds)
			_depth = 1.0
		else:
			enemy.keep_slowed(pow(stat("slow"), _cold[id]), LINGERS)


func _frame() -> int:
	return clampi(ceili(_depth * (_frames() - 1)), 0, _frames() - 1)
