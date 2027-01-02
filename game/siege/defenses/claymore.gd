extends "res://game/siege/siege_defense.gd"

const Blast := preload("res://game/equipment/blast.gd")
const TRIPS_AT := 0.62
const SHOW_TIME := 0.18
const PUSH := 26.0
const RAYS := 11
const WAYS := 4

var _way := 0
var _boom := 0.0


func _ready() -> void:
	super()
	_way = posmod(roundi(game.up_lane(position).angle() / (PI / 2.0)), WAYS)


func start_build_phase() -> void:
	super()
	_cooldown = 0.0


func _ahead_of_it(reach: float) -> Array[Enemy]:
	var half := deg_to_rad(stat("spread")) / 2.0
	return game.crowd.within(global_position, reach).filter(func(enemy: Enemy) -> bool:
		var to := enemy.global_position - global_position
		return to.length() < enemy.half_extent() * 1.5 or absf(angle_difference(_way * PI / 2.0, to.angle())) <= half)


func _animate(delta: float) -> void:
	_boom = maxf(_boom - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again() or _ahead_of_it(stat("range") * TRIPS_AT).is_empty():
		return
	if _jammed_by(_standing_on()):
		return
	_cooldown = stat("interval")
	_boom = SHOW_TIME
	Blast.spawn(get_parent(), global_position + Vector2.from_angle(_way * PI / 2.0) * 12.0, 18.0)
	for enemy in _ahead_of_it(stat("range")):
		_hurt(enemy, _damage(), global_position.direction_to(enemy.global_position) * PUSH)


func _frame() -> int:
	return _way * 2 + (1 if _cooldown > 0.0 and not ghost else 0)


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble or _cooldown > 0.0 and not ghost:
		return
	var half := deg_to_rad(stat("spread")) / 2.0
	var mid := _way * PI / 2.0
	canvas.draw_arc(Vector2.ZERO, stat("range"), mid - half, mid + half, 24, Color(item["color"], 0.25), 1.0)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _boom <= 0.0:
		return
	var t := 1.0 - _boom / SHOW_TIME
	for i in RAYS:
		var way := Vector2.from_angle(_way * PI / 2.0 + deg_to_rad(stat("spread")) * ((i + 0.5) / RAYS - 0.5))
		canvas.draw_line(way * stat("range") * maxf(t - 0.35, 0.08), way * stat("range") * minf(t + 0.25, 1.0),
			Color(1.0, 0.85, 0.5, 1.0 - t * 0.6), 1.0 + i % 2)
