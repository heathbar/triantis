extends "res://game/siege/siege_defense.gd"

const Blast := preload("res://game/equipment/blast.gd")
const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")
const PUSH := 60.0
const ENOUGH := 3
const FEELS := 26.0

var _full := true


func start_build_phase() -> void:
	super()
	_full = true


func hand_hold() -> float:
	return 0.0 if _full or rubble else stat("hand")


func lend_hand() -> void:
	_full = true


func _act(_delta: float) -> void:
	if not _full or _jammed > 0.0:
		return
	var on := _standing_on()
	if on.is_empty() or _jammed_by(on) or not _worth_it(on):
		return
	_full = false
	for enemy: Enemy in game.crowd.within(global_position, stat("radius")):
		_hurt(enemy, _damage(), global_position.direction_to(enemy.global_position) * PUSH)
	Blast.spawn(get_parent(), global_position, stat("radius"))


# One stray Grunt would waste it.
func _worth_it(on: Array[Enemy]) -> bool:
	return game.crowd.within(global_position, FEELS).size() >= ENOUGH or on.any(func(enemy: Enemy) -> bool:
		return enemy.is_elite or SiegeTargeting.role_name(enemy) == "brute")


func _frame() -> int:
	return int(_age / 0.5) % 2 if _full else 2
