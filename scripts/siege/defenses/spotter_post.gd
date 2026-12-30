extends "res://scripts/siege/siege_defense.gd"

const TurretArt := preload("res://scripts/equipment/turret_art.gd")
const SCAN_SPEED := 0.7
const TURN_SPEED := 6.0
const BEAM_TIME := 0.3
const BEAM_COLOR := Color(1.0, 0.25, 0.2)

var _aim := 0.0
var _look: Enemy
var _beam := 0.0


func _animate(delta: float) -> void:
	_beam = maxf(_beam - delta, 0.0)
	if _look != null and is_instance_valid(_look) and not _look.is_dead():
		_aim = rotate_toward(_aim, _eyes().angle_to_point(to_local(_look.global_position)), TURN_SPEED * delta)
	else:
		_aim = wrapf(_aim + SCAN_SPEED * delta, -PI, PI)


func _eyes() -> Vector2:
	return Vector2(0, -stat("head"))


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = stat("interval")
	var seen: Array = game.crowd.within(global_position, stat("range"))
	seen.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.health > b.health)
	_look = seen[0] if not seen.is_empty() else null
	for enemy: Enemy in seen.slice(0, int(stat("marks"))):
		game.class_mod_fx.mark(enemy, 1.0 + effect(stat("mark")), stat("mark_secs"), 0.0, 0, _credit())
		_beam = BEAM_TIME


func _frame() -> int:
	return TurretArt.frame(_aim)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _beam > 0.0 and is_instance_valid(_look):
		canvas.draw_line(_eyes() + TurretArt.muzzle(_aim, stat("tip")), to_local(_look.global_position),
			Color(BEAM_COLOR, 0.7 * _beam / BEAM_TIME), 1.0)
