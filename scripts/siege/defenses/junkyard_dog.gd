extends "res://scripts/siege/siege_defense.gd"

const SiegeTargeting := preload("res://scripts/siege/siege_targeting.gd")
# At its door, or beside the kennel where there's a wall in front.
const BEDS := [Vector2(0, 27), Vector2(27, 8), Vector2(-27, 8), Vector2(0, 14)]
const FACES := 8
const STRIDE := 4
const STRIDE_FRAME := 0.07
const BITE_REACH := 12.0
const LINK := 5.0
const CHAIN_COLOR := Color(0.62, 0.62, 0.66)

var dog: Node2D

var _bed := Vector2.ZERO
var _prey: Enemy
var _face := 2
var _running := false


func _ready() -> void:
	super()
	if ghost:
		return
	for bed: Vector2 in BEDS:
		_bed = bed
		if game.map.is_floor_at(position + bed) and game.map.is_floor_at(position + bed + Vector2(0, 6)):
			break
	dog = Layer.new()
	dog.paint = _draw_dog
	dog.position = position + _bed
	# Beside the kennel in the tree, so it's in front of or behind whoever it
	# runs past.
	get_parent().add_child.call_deferred(dog)


func _exit_tree() -> void:
	if is_instance_valid(dog):
		dog.queue_free()


func set_rubble(on: bool) -> void:
	super(on)
	dog.visible = not on
	dog.position = position + _bed
	_prey = null


func _animate(delta: float) -> void:
	var goal := position + _bed
	if game.is_wave_running() and _hunting():
		goal = _prey.global_position
	else:
		_prey = null
	var step := stat("speed") * delta
	_running = dog.position.distance_to(goal) > (BITE_REACH if _prey else 1.0)
	if _running:
		_face = posmod(roundi(dog.position.angle_to_point(goal) / TAU * FACES), FACES)
		var next := dog.position.move_toward(goal, step)
		if game.map.is_floor_at(next):
			dog.position = next
		elif _prey:
			_prey = null
		else:
			dog.position = position + _bed
	elif _prey == null:
		_face = 2
	dog.queue_redraw()


func _hunting() -> bool:
	return is_instance_valid(_prey) and not _prey.is_dead() \
		and global_position.distance_to(_prey.global_position) <= stat("range") + _prey.half_extent()


func _act(_delta: float) -> void:
	if not _hunting():
		_prey = _choose()
	if _prey and _cooldown == 0.0 \
			and dog.position.distance_to(_prey.global_position) <= BITE_REACH + _prey.half_extent():
		_cooldown = stat("interval")
		_prey.take_damage(_damage(), _credit())


func _choose() -> Enemy:
	var best: Enemy = null
	var best_d := INF
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		var d := dog.position.distance_to(enemy.global_position)
		if SiegeTargeting.role_name(enemy) == "runner":
			d -= stat("range") * 4.0
		if d < best_d:
			best_d = d
			best = enemy
	return best


func _draw_dog(canvas: CanvasItem) -> void:
	var frame := _face * STRIDE + (int(_age / STRIDE_FRAME) % STRIDE if _running else 0)
	var to_ring := position + Vector2(-10, 13) - dog.position
	var links := int(to_ring.length() / LINK)
	for i in links:
		var p := (to_ring * (i + 0.5) / maxf(links, 1.0)).round()
		canvas.draw_rect(Rect2(p, Vector2(2, 1) if i % 2 else Vector2(1, 2)), CHAIN_COLOR.darkened(0.3 * (i % 2)))
	draw_art(canvas, "junkyard_dog", FACES * STRIDE, frame, Vector2.ZERO, ActTheme.shadow_ink(), true)
	draw_art(canvas, "junkyard_dog", FACES * STRIDE, frame, Vector2.ZERO)
