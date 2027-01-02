extends "res://game/siege/siege_defense.gd"

const ModArt := preload("res://game/class_mods/mod_art.gd")
const GLOW := Color(1.0, 0.85, 0.35)

var _rests := {}
var _charged := {}


func start_build_phase() -> void:
	super()
	_rests.clear()
	_charged.clear()


func _animate(delta: float) -> void:
	for player in _rests.keys():
		_rests[player] -= delta
		if _rests[player] <= 0.0:
			_rests.erase(player)


func _act(_delta: float) -> void:
	for player in game.all_players:
		if player.is_dead() or _rests.has(player) or not rect().has_point(player.global_position):
			continue
		_rests[player] = stat("interval")
		_charged[player] = true
		game.class_mod_fx.boost(player, kind, {"speed": effect(stat("move"))}, effect(stat("lasts")))
		if not player.swing_started.is_connected(_on_swing):
			player.swing_started.connect(_on_swing.bind(player))


func _on_swing(swing: Node, player: Node) -> void:
	if _charged.erase(player):
		swing.damage = ceili(swing.damage * (1.0 + effect(stat("swing"))))


func _frame() -> int:
	return int(_age / 0.12) % _frames()


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	for player: Variant in _charged:
		if is_instance_valid(player) and not player.is_dead():
			var at := to_local(player.global_position)
			for i in 3:
				var way := Vector2.from_angle(_age * 5.0 + i * TAU / 3.0)
				canvas.draw_rect(Rect2((at + way * Vector2(13, 9)).round() - Vector2.ONE, Vector2(2, 2)), GLOW)
