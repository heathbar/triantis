extends "res://game/siege/siege_defense.gd"

const EVERY := 0.25
const LASTS := 0.6
const FOR_PLAYERS := {"boost": "fire_rate", "move": "speed"}
const FOR_TOWERS := ["haste", "sight"]

var _wait := 0.0


# Between waves too, so that a tower shows how far it will see.
func _animate(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	for key: String in FOR_TOWERS:
		if item.has(key):
			for tower in _towers_in_range():
				tower.aid(key, effect(stat(key)), LASTS)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	var pcts := {}
	for key: String in FOR_PLAYERS:
		if item.has(key):
			pcts[FOR_PLAYERS[key]] = effect(stat(key))
	if not pcts.is_empty():
		for player in _players_in_range():
			game.class_mod_fx.boost(player, kind, pcts, LASTS)


func _frame() -> int:
	return int(_age / 0.16) % _frames()


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
