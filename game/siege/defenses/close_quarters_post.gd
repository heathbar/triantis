extends "res://game/siege/siege_defense.gd"

const EVERY := 0.15
const LASTS := 0.35


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	var more := effect(stat("boost"))
	for player in _players_in_range():
		if game.crowd.nearest(player.global_position, stat("close")):
			game.class_mod_fx.boost(player, kind, {"ranged_damage": more, "melee_damage": more}, LASTS)


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
