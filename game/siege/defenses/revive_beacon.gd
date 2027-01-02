extends "res://game/siege/siege_defense.gd"

const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const BEAM_TIME := 0.9
const BEAM_COLOR := Color(0.55, 1.0, 0.75)

var _spent := false
var _down_for := 0.0
var _beam := 0.0
var _beam_at := Vector2.ZERO


func _ready() -> void:
	super()
	if not ghost:
		add_to_group("siege_beacons")


func start_build_phase() -> void:
	super()
	_spent = false


func will_revive() -> bool:
	return not _spent and not rubble


func _animate(delta: float) -> void:
	_beam = maxf(_beam - delta, 0.0)


func _fallen() -> Node:
	for player in game.all_players:
		if game.can_revive(player):
			return player
	return null


func _act(delta: float) -> void:
	var player := _fallen() if not _spent else null
	if player == null:
		_down_for = 0.0
		return
	_down_for += delta
	if _down_for < stat("interval"):
		return
	_down_for = 0.0
	_spent = true
	_beam = BEAM_TIME
	_beam_at = player.global_position
	Visuals.ring(get_parent(), _beam_at, 26.0, BEAM_COLOR)
	game.revive_player(player, item["name"])
	player.heal((level - 1) * 2, _credit())


func _frame() -> int:
	return 1 if _spent else 0


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _beam <= 0.0:
		return
	var fade := _beam / BEAM_TIME
	var foot := to_local(_beam_at)
	for wide: float in [14.0, 8.0, 3.0]:
		canvas.draw_rect(Rect2(foot + Vector2(-wide / 2.0, -160), Vector2(wide, 160)), Color(BEAM_COLOR, 0.28 * fade))
