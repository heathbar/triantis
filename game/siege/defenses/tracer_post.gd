extends "res://game/siege/siege_defense.gd"

const EVERY := 0.1
const WIDTH := 10.0
const MARK_COLOR := Color(1.0, 0.45, 0.2)

var _look: Enemy


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	var player := _credit()
	_look = _aimed_at(player) if player != null and not player.is_dead() and player.aiming else null
	if _look:
		for tower in _towers_in_range():
			tower.call_target(_look)


func _aimed_at(player: Node) -> Enemy:
	var way := Vector2.from_angle(player.body.rotation)
	var best: Enemy = null
	var best_along := INF
	for enemy: Enemy in game.crowd.within(player.global_position, player.shot_range):
		var to: Vector2 = enemy.global_position - player.global_position
		var along := to.dot(way)
		if along > 0.0 and along < best_along and absf(to.cross(way)) <= WIDTH + enemy.half_extent():
			best_along = along
			best = enemy
	return best


func _frame() -> int:
	return 1 if is_instance_valid(_look) else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble or not is_instance_valid(_look) or _look.is_dead() or not game.is_wave_running():
		return
	var at := to_local(_look.global_position).round()
	var r := roundf(_look.half_extent()) + 5.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		canvas.draw_line(at + corner * r, at + corner * r - Vector2(corner.x * 4.0, 0), MARK_COLOR, 1.0)
		canvas.draw_line(at + corner * r, at + corner * r - Vector2(0, corner.y * 4.0), MARK_COLOR, 1.0)
