extends "res://game/siege/defenses/zapper.gd"

const MEND_COLOR := Color(0.45, 1.0, 0.6)
const DRAWN := 0.35

var _mended := Vector2.INF


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var near: Array[Enemy] = game.crowd.within(global_position, stat("range"))
	if near.is_empty():
		return
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	_cooldown = stat("interval")
	_bolt_left = DRAWN
	_bolts = []
	var before := damage_done
	for enemy: Enemy in near.slice(0, int(stat("strikes"))):
		_bolts.append(PackedVector2Array([enemy.global_position, global_position + _tip()]))
		_hurt(enemy, _damage())
	_mended = Vector2.INF
	var worst: Node = null
	for other in get_tree().get_nodes_in_group("siege_defenses"):
		if other.solid and not other.rubble and other.missing_share() > 0.0 and _reaches(other) \
				and (worst == null or other.missing_share() > worst.missing_share()):
			worst = other
	if worst:
		worst.mend((damage_done - before) * stat("leech"))
		_mended = worst.global_position


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _bolt_left <= 0.0 or _mended == Vector2.INF or rubble:
		return
	var fade := _bolt_left / DRAWN
	var to := to_local(_mended) + Vector2(0, -8)
	canvas.draw_line(_tip(), to, Color(MEND_COLOR, 0.3 * fade), 4.0)
	canvas.draw_line(_tip(), to, Color(MEND_COLOR, fade), 1.0)
	var at := (to + Vector2(0, -10.0 * (1.0 - fade))).round()
	canvas.draw_rect(Rect2(at - Vector2(3, 1), Vector2(6, 2)), Color(MEND_COLOR, fade))
	canvas.draw_rect(Rect2(at - Vector2(1, 3), Vector2(2, 6)), Color(MEND_COLOR, fade))
