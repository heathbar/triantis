extends "res://game/siege/defenses/floor_trap.gd"

const FORGETS := 0.6

var _inside := {}


func _damage_mult(enemy: Enemy) -> float:
	var id := enemy.get_instance_id()
	var been: Array = _inside.get(id, [0.0, 0.0])
	if _age - been[1] > FORGETS:
		been = [0.0, 0.0]
	_inside[id] = [been[0] + stat("interval"), _age]
	if _inside.size() > 100:
		_inside.clear()
	return minf(1.0 + stat("ramp") * been[0], stat("most"))
