extends "res://game/siege/defenses/zapper.gd"

const FIND_EVERY := 0.4
const WIDE := 7.0
const LINGERS := 0.2

var _other: Node
var _find := 0.0


func can_echo() -> bool:
	return false


func _linked() -> bool:
	return is_instance_valid(_other) and not _other.rubble and not rubble


func _animate(delta: float) -> void:
	super(delta)
	_find -= delta
	if _find <= 0.0:
		_find = FIND_EVERY
		_other = _nearest_post()
	if _linked() and game.is_wave_running():
		_bolts = [PackedVector2Array([global_position + _tip(), _other.global_position + _other._tip()])]
		_bolt_left = BOLT_TIME


func _nearest_post() -> Node:
	var best: Node = null
	for other in get_tree().get_nodes_in_group("siege_defenses"):
		if other == self or other.kind != kind or other.rubble or not _reaches(other) or not _in_the_open(other):
			continue
		if best == null or global_position.distance_squared_to(other.global_position) \
				< global_position.distance_squared_to(best.global_position):
			best = other
	return best


func _act(_delta: float) -> void:
	if _cooldown > 0.0 or not _linked():
		return
	_cooldown = stat("interval")
	var a := global_position
	var b: Vector2 = _other.global_position
	for enemy: Enemy in game.crowd.within((a + b) / 2.0, a.distance_to(b) / 2.0):
		var near := Geometry2D.get_closest_point_to_segment(enemy.global_position, a, b)
		if near.distance_to(enemy.global_position) <= WIDE + enemy.half_extent():
			_hurt(enemy, _damage())
			if not enemy.is_dead():
				enemy.keep_slowed(stat("slow"), stat("interval") + LINGERS)


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if _linked():
		canvas.draw_dashed_line(Vector2.ZERO, to_local(_other.global_position), Color(item["color"], 0.35), 1.0, 4.0)
