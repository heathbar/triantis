extends "res://game/siege/siege_defense.gd"

const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const SENT := &"blinked"
const DAZE := 0.4
const FLASH_FOR := 0.35

var _open := 0.0
var _rng := RandomNumberGenerator.new()


func _animate(delta: float) -> void:
	_open = maxf(_open - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	# Nobody goes twice, or the wave would never end.
	var on := _standing_on().filter(func(enemy: Enemy) -> bool: return not enemy.has_meta(SENT))
	if on.is_empty() or _jammed_by(on):
		return
	var enemy := _toughest(on)
	_cooldown = stat("interval") / effect(1.0)
	_open = FLASH_FOR
	enemy.set_meta(SENT, true)
	Visuals.ring(get_parent(), enemy.global_position, 20.0, item["color"])
	game.targeting.forget(enemy)
	enemy.global_position = game.map.nearest_floor(game.map.spawn_point(game.my_lane, _rng))
	enemy.apply_slow(STUN, DAZE)
	Visuals.ring(get_parent(), enemy.global_position, 24.0, item["color"])


func _frame() -> int:
	if _open > 0.0:
		return _frames() - 1
	return int(_age / 0.12) % (_frames() - 2) if _cooldown == 0.0 or ghost else _frames() - 2
