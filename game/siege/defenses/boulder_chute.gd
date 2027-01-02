extends "res://game/siege/siege_defense.gd"

const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const RADIUS := 11.0
const TURN := 4.0
const SEES := 90.0
const AHEAD := 0.5
const WAYS := 4
const ROLL := 8
const ROLL_STEP := TAU * RADIUS / ROLL
const EMPTY_TIME := 1.5
const DUST := Color(0.7, 0.62, 0.5)

var _boulders: Array = []


func set_rubble(on: bool) -> void:
	super(on)
	while on and not _boulders.is_empty():
		_crumble(_boulders[0])


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var up: Vector2 = game.up_lane(global_position)
	var prey := _prey_up(global_position, up, stat("range"), {})
	if prey == null:
		return
	_cooldown = stat("interval")
	var boulder := {"way": global_position.angle_to_point(prey.global_position), "gone": 0.0, "hit": {}}
	boulder["body"] = _beside(_draw_boulder.bind(boulder), position)
	_boulders.append(boulder)


func _animate(delta: float) -> void:
	for boulder: Dictionary in _boulders.duplicate():
		_roll(boulder, stat("speed") * delta, delta)


func _roll(boulder: Dictionary, step: float, delta: float) -> void:
	var body: Node2D = boulder["body"]
	var up: float = game.up_lane(body.position).angle()
	var prey := _prey_up(body.position, Vector2.from_angle(up), SEES, boulder["hit"])
	boulder["way"] = rotate_toward(boulder["way"], body.position.angle_to_point(prey.global_position) if prey else up, TURN * delta)
	var way := Vector2.from_angle(boulder["way"])
	if not game.map.is_floor_at(body.position + way * (step + RADIUS * 0.6)):
		boulder["way"] = up
		way = Vector2.from_angle(up)
	var next := body.position + way * step
	boulder["gone"] += step
	if boulder["gone"] >= stat("range") or not game.map.is_floor_at(next):
		_crumble(boulder)
		return
	body.position = next
	body.queue_redraw()
	for enemy: Enemy in game.crowd.within(next, RADIUS):
		if boulder["hit"].has(enemy.get_instance_id()):
			continue
		boulder["hit"][enemy.get_instance_id()] = true
		_shove(enemy, way * effect(stat("shove")))
		_hurt(enemy, _damage())


func _prey_up(from: Vector2, up: Vector2, reach: float, hit: Dictionary) -> Enemy:
	var best: Enemy = null
	var nearest := INF
	for enemy: Enemy in game.crowd.within(from, reach):
		var gap := from.distance_to(enemy.global_position)
		if gap < nearest and not hit.has(enemy.get_instance_id()) and from.direction_to(enemy.global_position).dot(up) > AHEAD:
			best = enemy
			nearest = gap
	return best


func _crumble(boulder: Dictionary) -> void:
	_boulders.erase(boulder)
	Visuals.ring(get_parent(), boulder["body"].position, RADIUS * 1.6, DUST)
	_drop_part(boulder["body"])


func _frame() -> int:
	return 1 if stat("interval") - _cooldown < EMPTY_TIME and _cooldown > 0.0 else 0


func _draw_boulder(canvas: CanvasItem, boulder: Dictionary) -> void:
	var way := posmod(roundi(boulder["way"] / TAU * WAYS), WAYS)
	var frame := way * ROLL + int(boulder["gone"] / ROLL_STEP) % ROLL
	draw_art(canvas, "boulder", WAYS * ROLL, frame, Vector2.ZERO, ActTheme.shadow_ink(), true)
	draw_art(canvas, "boulder", WAYS * ROLL, frame, Vector2.ZERO)
