extends "res://game/siege/siege_defense.gd"

const EVERY := 0.15
const LASTS := 0.35


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	for player in game.all_players:
		if not player.is_dead() and rect().has_point(player.global_position):
			game.class_mod_fx.boost_points(player, kind, {"armor": roundi(effect(stat("armor")))}, LASTS)
