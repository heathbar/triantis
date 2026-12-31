extends "res://game/siege/siege_defense.gd"


func stop_charge(charger: Enemy) -> float:
	_hurt(charger, _damage())
	return effect(stat("stun"))
