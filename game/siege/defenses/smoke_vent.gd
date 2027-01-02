extends "res://game/siege/defenses/pulse.gd"

const EVERY := 0.2

var _check := 0.0


# Always smoking, it would hold a whole wave for good.
func _act(delta: float) -> void:
	if _cooldown == 0.0 and _jammed == 0.0 and game.crowd.nearest(global_position, stat("range") * 0.7):
		if _jammed_by(_standing_on()):
			return
		_gas_time = effect(stat("runs"))
		_gas = _gas_time
		_cooldown = _gas_time + stat("rests")
	_check -= delta
	if _gas <= 0.0 or _check > 0.0:
		return
	_check = EVERY
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		if _may_hold(enemy):
			_hold(enemy, _gas)
			game.targeting.lose(enemy, _gas)
