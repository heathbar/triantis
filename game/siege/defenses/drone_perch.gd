extends "res://game/siege/siege_defense.gd"

const FACES := 8
const ROTORS := 2
const HEIGHT := 26.0
const KEEP := 34.0
const SHOOTS_AT := 54.0
const TURN := 7.0
const LIT := 0.07
const LET_GO := 1.15
const TRACER := Color(1.0, 0.85, 0.45)

var drone: Layer

var _home := Vector2.ZERO
var _prey: Enemy
var _way := PI / 2.0
var _lit := 0.0
var _hit_at := Vector2.ZERO


func _ready() -> void:
	super()
	if ghost:
		return
	_home = position + Vector2(0, 1)
	drone = _beside(_draw_drone, _home)
	drone.z_index = 11


func can_echo() -> bool:
	return false


func set_rubble(on: bool) -> void:
	super(on)
	drone.visible = not on
	drone.position = _home
	_prey = null


func _hunting() -> bool:
	return is_instance_valid(_prey) and not _prey.is_dead() \
		and global_position.distance_to(_prey.global_position) <= stat("range") * LET_GO


func _animate(delta: float) -> void:
	_lit = maxf(_lit - delta, 0.0)
	if not game.is_wave_running() or not _hunting():
		_prey = null
	var goal := _home
	if _prey:
		goal = _prey.global_position + (drone.position - _prey.global_position).limit_length(KEEP)
	var left := drone.position.distance_to(goal)
	drone.position = drone.position.move_toward(goal, minf(stat("speed"), left * 6.0 + 8.0) * delta)
	var look := _prey.global_position if _prey else goal
	if drone.position.distance_to(look) > 2.0:
		_way = rotate_toward(_way, drone.position.angle_to_point(look), TURN * delta)
	drone.queue_redraw()


func _act(_delta: float) -> void:
	var called := _called_in_reach()
	if called:
		_prey = called
	elif not _hunting():
		_prey = _furthest_along()
	if _prey and _cooldown == 0.0 and drone.position.distance_to(_prey.global_position) <= SHOOTS_AT + _prey.half_extent():
		_cooldown = stat("interval")
		_lit = LIT
		_hit_at = _prey.global_position
		_hurt(_prey, _damage())


func _furthest_along() -> Enemy:
	var best: Enemy = null
	var best_left := INF
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		var left := float(game.flow_dist(enemy.global_position))
		if left < best_left:
			best_left = left
			best = enemy
	return best


func _draw_drone(canvas: CanvasItem) -> void:
	var landed := drone.position.distance_to(_home) < 1.0 and _prey == null
	var up := Vector2(0, -HEIGHT - (0.0 if landed else roundf(sin(_age * 5.0) * 1.5)))
	var frame := posmod(roundi(_way / TAU * FACES), FACES) * ROTORS + (0 if landed else int(_age / 0.04) % ROTORS)
	if not landed:
		draw_art(canvas, "drone", FACES * ROTORS, frame, Vector2.ZERO, ActTheme.shadow_ink(), true)
	draw_art(canvas, "drone", FACES * ROTORS, frame, up)
	if _lit > 0.0:
		var nose := up + Vector2.from_angle(_way) * Vector2(7, 4)
		canvas.draw_line(nose, _hit_at - canvas.position, Color(TRACER, 0.9), 1.0)
		canvas.draw_circle(nose, 2.0, Color(1.0, 0.97, 0.8))
