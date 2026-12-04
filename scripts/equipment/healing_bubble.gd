extends Deployable
## Healing Bubble: a dome where it was placed.
## - A knocked-out player inside it is revived at once with 1 heart (once per
##   player per bubble), whenever they could be revived by hand (GameBase.
##   can_revive: not once the run is lost, or after a failed objective). In a
##   Squads game that can bring a squad that was all down back in, as a
##   revive by hand does (GameBase.revive_player, scripts/player/revives.gd).
## - A player who stays inside for `heal_time` seconds straight (1.1s) gets half
##   a heart back, again every `heal_time` while they stay and are missing
##   health. Their HUD flashes the half heart that's coming back
##   (Player.set_healing).
## Engineering makes it bigger and last longer (scripts/equipment.gd).
## Its heal time shortens a little as the waves go on (Equipment
## WAVE_SPEEDUP).
##
## Squads game: its ghost in another squad's game (Deployable) works there
## as well, reviving and healing that squad's players.

const COLOR := Color(0.35, 1.0, 0.55)
## The first-aid kit in the middle.
const TEXTURE := preload("res://assets/weapons/equipment/healing.png")

## Player -> seconds spent inside without leaving (only while missing hearts).
var _inside := {}
## Players this bubble has revived (each only once).
var _revived := {}
## A ghost: its owner's name (for the death ticker's "revived by").
var _owner_name := ""
var _pulse := 0.0


func _exit_tree() -> void:
	for player in _inside:
		if is_instance_valid(player):
			player.set_healing(self, false)
	_inside.clear()


func _ghost_tick(delta: float) -> void:
	_tick(delta)


func ghost_setup() -> Dictionary:
	return {"by": _reviver_name()}


func apply_ghost_setup(setup: Dictionary) -> void:
	_owner_name = str(setup.get("by", ""))


## Who the death ticker says revived someone.
func _reviver_name() -> String:
	if ghost:
		return _owner_name
	if is_instance_valid(owner_player):
		return owner_player.display_name()
	return ""


func _tick(delta: float) -> void:
	_pulse += delta
	var radius: float = stats["radius"]
	for player: Node2D in get_tree().get_nodes_in_group("all_players"):
		var inside := global_position.distance_to(player.global_position) <= radius
		if inside and player.is_dead():
			_stop_healing(player)
			if not _revived.has(player) and player.game and player.game.can_revive(player):
				_revived[player] = true
				player.game.revive_player(player, _reviver_name())  # with 1 heart
			continue
		if not inside or player.is_dead() or player.health >= player.max_health:
			_stop_healing(player)
			continue
		_inside[player] = _inside.get(player, 0.0) + delta
		player.set_healing(self, true)
		if _inside[player] >= stats["heal_time"]:
			_inside[player] = 0.0
			player.heal(1)
			if player.health >= player.max_health:
				_stop_healing(player)
	queue_redraw()


func _stop_healing(player: Node) -> void:
	if _inside.has(player):
		_inside.erase(player)
		player.set_healing(self, false)


func _draw() -> void:
	var radius: float = stats.get("radius", 0.0)
	var fill := COLOR
	fill.a = 0.13 + 0.04 * sin(_pulse * 3.0)
	draw_circle(Vector2.ZERO, radius, fill)
	var edge := COLOR
	edge.a = 0.7
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, edge, 1.0)
	# The kit in the middle, and the time left around the edge.
	draw_centered(TEXTURE)
	draw_time_ring(radius - 3.0, Color(1, 1, 1, 0.6), 1.0)

