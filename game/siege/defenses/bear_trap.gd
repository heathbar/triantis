extends "res://game/siege/siege_defense.gd"

const SNAP_TIME := 0.07
const TO_MIDDLE := 0.6

var _caught: Enemy
var _closed := 0.0


func start_build_phase() -> void:
	super()
	_closed = 0.0
	_cooldown = 0.0


func _animate(delta: float) -> void:
	_closed = maxf(_closed - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	var on := _standing_on().filter(_may_hold)
	if on.is_empty() or _jammed_by(on):
		return
	_caught = _toughest(on)
	_closed = effect(stat("hold"))
	_cooldown = _closed + stat("rest")
	_hold(_caught, _closed)
	_caught.apply_slow(STUN, _closed)
	var middle: Vector2 = _caught.global_position.lerp(global_position, TO_MIDDLE)
	if game.map.is_floor_at(middle):
		_caught.global_position = middle
	_hurt(_caught, _damage())


func _frame() -> int:
	if _closed > 0.0:
		return 1 if effect(stat("hold")) - _closed < SNAP_TIME else 2
	return 0 if _cooldown == 0.0 or ghost else 3
