extends "res://scripts/siege/siege_defense.gd"


func stop_charge(charger: Enemy) -> float:
	charger.take_damage(_damage(), _credit())
	return effect(stat("stun"))
