extends "res://scripts/siege/siege_defense.gd"

const SPRUNG_TIME := 0.7

var _sprung := 0.0


func _animate(delta: float) -> void:
	_sprung = maxf(_sprung - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	var on := _standing_on()
	if on.is_empty() or _jammed_by(on):
		return
	_cooldown = stat("interval")
	_sprung = SPRUNG_TIME
	var push: Vector2 = game.up_lane(global_position) * effect(stat("shove"))
	for enemy in on:
		_shove(enemy, push.rotated(randf_range(-0.2, 0.2)))


func _frame() -> int:
	if _sprung > SPRUNG_TIME * 0.4:
		return 2
	return 1 if _sprung > 0.0 else 0
