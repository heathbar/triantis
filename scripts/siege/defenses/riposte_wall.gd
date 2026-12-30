extends "res://scripts/siege/siege_defense.gd"

const ModArt := preload("res://scripts/class_mods/mod_art.gd")
const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const REST := 0.35
const GLOWS_AT := 0.6
const SLASHES := 4
const SLASH_COLOR := Color(1.0, 0.45, 0.3)

var _stored := 0.0


func hurt(amount: int) -> void:
	super(amount)
	_stored += amount


func set_rubble(on: bool) -> void:
	super(on)
	_stored = 0.0


func _full() -> float:
	return max_hp * stat("stores")


func _act(_delta: float) -> void:
	if _stored < _full() or _cooldown > 0.0:
		return
	_cooldown = REST
	_stored = 0.0
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		enemy.take_damage(_damage(), _credit())
	Visuals.ring(get_parent(), global_position, stat("range"), SLASH_COLOR)
	for i in SLASHES:
		var way := i * TAU / SLASHES + PI / 4.0
		ModArt.play(get_parent(), "wind_blade_28", global_position + Vector2.from_angle(way) * stat("range") * 0.6, 0.05, way)


func _frame() -> int:
	return 1 if _stored >= _full() * GLOWS_AT else 0
