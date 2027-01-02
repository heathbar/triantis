extends "res://game/net/remote_player.gd"
## All squads share one world, so it's shown wherever it is. Our enemies only
## chase it inside a junction room (`chase_rects`): elsewhere each squad's
## enemies are after that squad alone. A team-mate is chased everywhere: our
## lane's enemies are theirs too.

var chase_rects: Array[Rect2] = []
var squad := -1
var slot := 0
var teammate := false


func _physics_process(delta: float) -> void:
	position = _follow.step(position, delta)
	visible = true
	var chaseable := _alive and (teammate or chase_rects.any(func(r: Rect2) -> bool: return r.has_point(position)))
	if chaseable != is_in_group("remote_players"):
		if chaseable:
			add_to_group("remote_players")
		else:
			remove_from_group("remote_players")
