class_name Deployable
extends Node2D
## A ghost is another squad's deployable shown in our game: the same script, but
## with no effect here. The Healing Bubble is the exception and heals this game's
## players too.

const Blast := preload("res://game/equipment/blast.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const NetFollow := preload("res://game/net/net_follow.gd")
## In case a ghost is never told the real one has gone.
const GHOST_SLACK := 2.0
const WALL_GAP := 12.0
const HURRY_RATE := 2.0
const HURRY_SPARKS := 5
const HURRY_COLOR := Color(1.0, 0.8, 0.3)

var kind := ""
var owner_player: Node
var stats := {}
var duration := 0.0

var ghost := false
var ghost_color := Color.WHITE
var ghost_value := 0.0
var on_blast: Callable

var _hurry_left := 0.0
var _age := 0.0
var _ghost_at := Vector2.ZERO
var _ghost_follow: NetFollow


func _ready() -> void:
	add_to_group("deployables")


func _physics_process(delta: float) -> void:
	_age += delta
	if ghost:
		if duration > 0.0 and _age >= duration + GHOST_SLACK:
			expire()
			return
		if _ghost_follow:
			_ghost_at = _ghost_follow.step(_ghost_at, delta)
			_ghost_moved(_ghost_at)
		_ghost_tick(delta)
		return
	if duration > 0.0 and _age >= duration:
		expire()
		return
	_tick(delta)


func _tick(_delta: float) -> void:
	pass


func start_ghost(at: Vector2, full_duration: float, start_age: float, color: Color,
		value: float) -> void:
	ghost = true
	ghost_color = color
	ghost_value = value
	duration = full_duration
	_age = start_age
	position = at
	_ghost_at = at


func ghost_report(at: Vector2, value: float) -> void:
	if _ghost_follow == null:
		_ghost_follow = NetFollow.new()
	if _ghost_follow.report(at):
		_ghost_at = at
	ghost_value = value


func _ghost_moved(at: Vector2) -> void:
	global_position = at


func _ghost_tick(_delta: float) -> void:
	queue_redraw()


func ghost_position() -> Vector2:
	return global_position


func ghost_state() -> float:
	return 0.0


func ghost_setup() -> Dictionary:
	return {}


func apply_ghost_setup(_setup: Dictionary) -> void:
	pass


func cooldown_when_used(full: float) -> float:
	return full


func link_points() -> Array[Vector2]:
	return [global_position]


func can_hurry() -> bool:
	return false


func hurry(seconds: float) -> void:
	_hurry_left = maxf(_hurry_left, seconds)


func is_hurried() -> bool:
	return _hurry_left > 0.0


func _recharge(delta: float) -> float:
	_hurry_left = maxf(_hurry_left - delta, 0.0)
	return delta * HURRY_RATE if is_hurried() else delta


func draw_hurry(at: Vector2, radius: float) -> void:
	if not is_hurried():
		return
	var turn := _age * 9.0
	for i in HURRY_SPARKS:
		var a := turn + TAU * i / HURRY_SPARKS
		var out := Vector2(cos(a), sin(a) * 0.6)
		var reach := radius + 3.0 * sin(_age * 23.0 + i * 2.0)
		draw_line(at + out * reach, at + out.rotated(-0.35) * (reach - 3.0), HURRY_COLOR, 1.0)


func throw_spot(from: Vector2, direction: Vector2, distance: float, bounds := Rect2()) -> Vector2:
	var to := from + direction * distance
	if bounds.has_area():
		to = to.clamp(bounds.position, bounds.end)
	var query := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WALLS)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return to if hit.is_empty() else hit["position"] - direction * minf(WALL_GAP, from.distance_to(hit["position"]))


func age() -> float:
	return _age


func add_time(seconds: float) -> void:
	_age = maxf(_age - seconds, 0.0)


const PICKUP_REACH := 20.0


func can_pick_up() -> bool:
	return stats.get("pickup", 0.0) > 0.0 and duration > 0.0 and not is_queued_for_deletion()


func pick_up() -> float:
	var refund := time_left_fraction() * float(stats.get("pickup", 0.0))
	expire()
	return refund


func owner_can_pack_up() -> bool:
	return can_pick_up() and is_instance_valid(owner_player) \
		and owner_player.global_position.distance_to(global_position) <= PICKUP_REACH


func expire() -> void:
	if is_queued_for_deletion():
		return
	queue_free()


func time_left_fraction() -> float:
	if duration <= 0.0:
		return 1.0
	return clampf(1.0 - _age / duration, 0.0, 1.0)


func owner_color() -> Color:
	if ghost:
		return ghost_color
	if is_instance_valid(owner_player):
		return owner_player.color
	return Color.WHITE


func credit() -> Node:
	return owner_player if is_instance_valid(owner_player) else null


func enemies_within(center: Vector2, radius: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.has_method("take_damage") or enemy.is_dead():
			continue
		if center.distance_to(enemy.global_position) - half_extent(enemy) <= radius:
			found.append(enemy)
	return found


func explode(center: Vector2, radius: float, damage: int, knockback := 0.0) -> void:
	HitContext.push(StringName(kind), self)
	DamageStats.push(DamageStats.EQUIPMENT)
	for enemy in enemies_within(center, radius):
		var away := center.direction_to(enemy.global_position)
		if away == Vector2.ZERO:
			away = Vector2.RIGHT.rotated(randf() * TAU)
		BossBody.deal(enemy, damage, credit(), away * knockback, center, true)
	DamageStats.pop()
	HitContext.pop()
	Blast.spawn(get_parent() as Node2D, center, radius)
	if on_blast.is_valid():
		on_blast.call(center, radius)


static func half_extent(enemy: Node2D, towards := Vector2.ZERO) -> float:
	if enemy is BossBody:  # Its shape is built at run time, not a CollisionShape2D child.
		return enemy.half_extent(towards)
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node and shape_node.shape is RectangleShape2D:
		var size: Vector2 = (shape_node.shape as RectangleShape2D).size * enemy.scale.abs()
		return (size.x + size.y) / 4.0
	return 12.0


## Whole-pixel corner, so odd sizes stay crisp.
func draw_centered(texture: Texture2D, at := Vector2.ZERO, tint := Color.WHITE) -> void:
	draw_texture(texture, at - (texture.get_size() / 2.0).floor(), tint)


func draw_pack_up_hint() -> void:
	if not owner_can_pack_up():
		return
	if fmod(_age, 0.6) < 0.3:
		return
	var segments := 8
	for i in segments:
		var a := TAU * i / segments
		draw_arc(Vector2.ZERO, PICKUP_REACH - 4.0, a, a + TAU / segments / 2.0, 6, Color.WHITE, 1.0)


func draw_time_ring(radius: float, color: Color, width := 2.0) -> void:
	if duration <= 0.0:
		return
	var left := time_left_fraction()
	var back := color
	back.a *= 0.25
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, back, width)
	draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * left, 48, color, width)
