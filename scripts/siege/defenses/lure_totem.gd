extends "res://scripts/siege/siege_defense.gd"

const BLINK := 0.5


func _frame() -> int:
	return int(_age / BLINK) % _frames()
