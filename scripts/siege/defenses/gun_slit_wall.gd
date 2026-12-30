extends "res://scripts/siege/siege_defense.gd"

const BOOSTED := &"gun_slit"
const SHOT_COLOR := Color(1.0, 0.85, 0.4)


func _act(_delta: float) -> void:
	var r := rect()
	for shot in get_tree().get_nodes_in_group("projectiles"):
		if shot.from_equipment or shot.has_meta(BOOSTED) or not r.has_point(shot.global_position):
			continue
		shot.set_meta(BOOSTED, true)
		shot.damage = ceili(shot.damage * (1.0 + effect(stat("boost"))))
		if "tint" in shot:
			shot.tint = SHOT_COLOR
			shot.queue_redraw()
