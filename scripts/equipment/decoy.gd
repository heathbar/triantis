extends Deployable
## Decoy: a dummy that stands still and draws every enemy within `lure`
## pixels away from the players (scripts/enemyai/chasesplayer.gd asks
## lures()). Enemies touching it knock off one of its `lives`, then it's
## invulnerable for `invulnerable` seconds; it falls apart when they're gone.
## It never does damage.

const SIZE := Vector2(24, 24)
const HIT_FLASH := 0.15
## A straw dummy on a stake, propped up by a stick
## (pixel-art/equipment/decoy.py). BASE is the picture's pixel where the
## stake meets the ground, drawn at FEET (the bottom of its hurtbox).
const TEXTURE := preload("res://assets/weapons/equipment/decoy.png")
const BASE := Vector2(22, 38)
const FEET := Vector2(0, SIZE.y / 2.0)
## Lives pips sit this far above the position (over the dummy's head).
const PIPS_Y := -30.0
## Knocked by a hit, it leans away from the hitter by up to WOBBLE_LEAN
## (sideways shift per pixel of height) and rocks back over WOBBLE_TIME.
const WOBBLE_LEAN := 0.16
const WOBBLE_TIME := 0.6
const WOBBLE_SPEED := 17.0
## Lives shown as separate pips up to this many (else as a bar).
const MAX_PIPS := 12

var lives := 10
var _invulnerable := 0.0
var _hurtbox: Area2D
var _flash := 0.0
## Seconds left of its wobble, and which way the first lean goes (+1 right).
var _wobble := 0.0
var _wobble_side := 1.0


func _ready() -> void:
	super()
	lives = int(stats.get("lives", lives))
	if ghost:
		return  # Another squad's: it doesn't draw our enemies, or get hit by them.
	add_to_group("decoys")
	# Like the player's hurtbox: notices enemy bodies touching it.
	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = PhysicsLayers.ENEMIES
	_hurtbox.monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE + Vector2(4, 4)
	shape.shape = rect
	_hurtbox.add_child(shape)
	add_child(_hurtbox)


## True if an enemy at `pos` should come for this decoy instead of a player.
func lures(pos: Vector2) -> bool:
	return lives > 0 and global_position.distance_to(pos) <= stats.get("lure", 0.0)


func ghost_state() -> float:
	return float(lives)


func _ghost_tick(delta: float) -> void:
	var now := int(ghost_value)
	if now < lives:
		_start_wobble(1.0 if randf() < 0.5 else -1.0)
	lives = now
	_wobble = maxf(_wobble - delta, 0.0)
	queue_redraw()


func _tick(delta: float) -> void:
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_wobble = maxf(_wobble - delta, 0.0)
	if _invulnerable == 0.0:
		for body in _hurtbox.get_overlapping_bodies():
			if body.is_in_group("enemies"):
				_hit(body)
				break
	queue_redraw()


func _hit(by: Node2D) -> void:
	lives -= 1
	_invulnerable = stats.get("invulnerable", 2.0)
	_flash = HIT_FLASH
	_start_wobble(1.0 if global_position.x >= by.global_position.x else -1.0)
	if lives <= 0:
		remove_from_group("decoys")
		expire()


func _start_wobble(side: float) -> void:
	_wobble = WOBBLE_TIME
	_wobble_side = side


func _draw() -> void:
	var tint := Color.WHITE
	if _flash > 0.0:
		tint = Color(1, 0.35, 0.35)
	elif _invulnerable > 0.0 and fmod(_invulnerable, 0.3) < 0.15:
		tint = Color(1, 1, 1, 0.55)
	# Leaning: a shear about its feet, so the stake stays planted.
	var lean := 0.0
	if _wobble > 0.0:
		var t := WOBBLE_TIME - _wobble
		lean = WOBBLE_LEAN * _wobble_side * (_wobble / WOBBLE_TIME) * cos(t * WOBBLE_SPEED)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-lean, 1.0), FEET))
	draw_texture(TEXTURE, -BASE, tint)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# Lives left, as pips over its head.
	# (A plain bar once there are too many to tell apart: they grow with the wave.)
	var total := int(stats.get("lives", 10))
	if total > MAX_PIPS:
		var bar := Rect2(-SIZE.x / 2.0 + 1.0, PIPS_Y, SIZE.x - 2.0, 3.0)
		draw_rect(bar, Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * lives / total, bar.size.y)),
			Color(1, 0.25, 0.3))
	else:
		var pip := (SIZE.x - 2.0) / total
		for i in total:
			var pip_color := Color(1, 0.25, 0.3) if i < lives else Color(0.2, 0.2, 0.2)
			draw_rect(Rect2(-SIZE.x / 2.0 + 1.0 + i * pip, PIPS_Y, pip - 0.6, 3.0), pip_color)
	draw_time_ring(SIZE.x * 0.75, Color(1, 1, 1, 0.5), 1.0)
