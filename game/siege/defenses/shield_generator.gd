extends "res://game/siege/siege_defense.gd"

const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const LATE := 0.8
const SPARK_TIME := 0.3
const COLOR := Color(0.45, 0.8, 1.0)

var _stopped := 0
var _sparks: Array = []


func start_build_phase() -> void:
	super()
	_stopped = 0
	_cooldown = 0.0


func _up() -> bool:
	return _cooldown == 0.0 and not rubble


func _animate(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		_sparks[i]["left"] -= delta
		if _sparks[i]["left"] <= 0.0:
			_sparks.remove_at(i)


func _act(_delta: float) -> void:
	if not _up():
		return
	for bullet in get_tree().get_nodes_in_group("enemy_bullets"):
		if bullet.is_queued_for_deletion() or not _comes_in(bullet):
			continue
		_sparks.append({"at": to_local(bullet.global_position) + (Vector2(0, -20) if "flight_time" in bullet else Vector2.ZERO),
			"left": SPARK_TIME})
		bullet.queue_free()
		_stopped += 1
		if _stopped >= roundi(effect(stat("absorbs"))):
			_stopped = 0
			_cooldown = stat("rest")
			Visuals.ring(get_parent(), global_position, stat("range"), COLOR)
			return


func _comes_in(bullet: Node2D) -> bool:
	if "flight_time" in bullet:
		return bullet._age >= bullet.flight_time * LATE and global_position.distance_to(bullet.to) <= stat("range")
	return _reaches(bullet) and "direction" in bullet \
		and bullet.direction.dot(global_position - bullet.global_position) > 0.0


func _frame() -> int:
	return int(_age / 0.12) % (_frames() - 1) if _up() else _frames() - 1


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if not _up() or ghost:
		return
	var r := stat("range")
	var worn := 1.0 - float(_stopped) / maxf(effect(stat("absorbs")), 1.0)
	canvas.draw_circle(Vector2.ZERO, r, Color(COLOR, 0.05 + 0.03 * worn))
	canvas.draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(COLOR, 0.25 + 0.35 * worn), 1.0)
	canvas.draw_arc(Vector2.ZERO, r - 2.0, PI * 1.05, PI * 1.6, 24, Color(1, 1, 1, 0.35 * worn), 1.0)
	for spark: Dictionary in _sparks:
		var fade: float = spark["left"] / SPARK_TIME
		canvas.draw_arc(spark["at"], 9.0 * (1.2 - fade), 0.0, TAU, 14, Color(0.8, 0.95, 1.0, fade), 2.0)
