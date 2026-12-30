extends "res://scripts/siege/siege_defense.gd"

const EVERY := 0.25
const LASTS := 0.6


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	for player in game.all_players:
		if not player.is_dead() and global_position.distance_to(player.global_position) <= stat("range"):
			game.class_mod_fx.boost(player, "ammo_depot", "fire_rate", effect(stat("boost")), LASTS)


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if not rubble:
		canvas.draw_arc(Vector2.ZERO, stat("range"), 0.0, TAU, 48, Color(item["color"], 0.22), 1.0)
