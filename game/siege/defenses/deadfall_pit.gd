extends "res://game/siege/siege_defense.gd"

const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")
const DROP_TIME := 0.08
const OPEN_TIME := 0.7
const COVER_TIME := 0.5


func setup(defense: Dictionary, by: Node, squad_index: int, engineering: float) -> void:
	super(defense, by, squad_index, engineering)
	_cooldown = 0.0


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	var on := _standing_on()
	if _jammed_by(on):
		return
	for enemy in on:
		if enemy.is_elite or SiegeTargeting.role_name(enemy) == "brute":
			continue
		_cooldown = _wait()
		_hurt(enemy, enemy.damage_to_kill())
		return


func deals_damage() -> bool:
	return true


func _wait() -> float:
	return stat("interval") / effect(1.0)


func _frame() -> int:
	if _cooldown == 0.0:
		return 0
	var since := _wait() - _cooldown
	if since < DROP_TIME:
		return 1
	return 3 if since > OPEN_TIME and _cooldown < COVER_TIME else 2
