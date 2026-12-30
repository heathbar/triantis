extends "res://scripts/siege/siege_defense.gd"

var _grown := 0.0


func _ready() -> void:
	super()
	if not ghost:
		add_to_group("siege_scrap_heaps")


func enemy_fell(at: Vector2) -> void:
	if rubble or _grown >= 1.0 or global_position.distance_to(at) > stat("range"):
		return
	var before := max_hp
	_grown = minf(_grown + stat("grows"), 1.0)
	max_hp = _full_hp()
	hp += max_hp - before


func set_rubble(on: bool) -> void:
	_grown = 0.0
	max_hp = _full_hp()
	super(on)


func _full_hp() -> int:
	return roundi(super() * (1.0 + _grown))


func _frame() -> int:
	return mini(int(_grown * _frames()), _frames() - 1)
