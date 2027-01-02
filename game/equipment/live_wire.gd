extends Deployable
# Once both posts are up they're a single deployable, so other squads' games are
# only told about one thing.

const POST := preload("res://assets/weapons/equipment/wire_post.png")
const POST_FOOT := Vector2(7, 26)
const FEET := Vector2(0, 10)
const TOP := Vector2(0, -12)
const COLOR := Color(0.55, 0.85, 1.0)
const WIRE_REACH := 4.0
const SHOCK_EVERY := 1.0
# Posts closer than this are a double press, not a wire.
const SHORTEST := 24.0
const FLARE_TIME := 0.2
const SHOCK_SOUND := preload("res://assets/weapons/equipment/tesla.wav")
const SHOCK_VOLUME := 0.3
const SHOCK_GAP := 0.12
const WALLS := PhysicsLayers.WALLS | PhysicsLayers.FENCES

var _other := Vector2.INF
var _shocked := {}
var _flares: Array = []
var _quiet_for := 0.0


func _ready() -> void:
	super()
	if ghost:
		return
	var first: Deployable = null
	for node in get_tree().get_nodes_in_group("deployables"):
		if node != self and node is Deployable and node.kind == kind and not node.ghost \
				and node.owner_player == owner_player and not node.is_queued_for_deletion() \
				and node.is_waiting():
			first = node
	if first and _can_wire(first.global_position):
		_other = first.global_position
	else:
		duration = 0.0
	if first:
		first.expire()


func is_waiting() -> bool:
	return _other == Vector2.INF


func cooldown_when_used(full: float) -> float:
	return 0.0 if is_waiting() else full


func link_points() -> Array[Vector2]:
	if is_waiting():
		return [global_position]
	return [global_position, _other]


func ghost_setup() -> Dictionary:
	return {} if is_waiting() else {"other": _other}


func apply_ghost_setup(setup: Dictionary) -> void:
	if setup.get("other") is Vector2:
		_other = setup["other"]


func _can_wire(from: Vector2, to := global_position) -> bool:
	var length := from.distance_to(to)
	if length < SHORTEST or length > stats["span"]:
		return false
	var query := PhysicsRayQueryParameters2D.create(from, to, WALLS)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _tick(delta: float) -> void:
	queue_redraw()
	if is_waiting():
		return
	_quiet_for -= delta
	for id: int in _shocked.keys():
		_shocked[id] -= delta
		if _shocked[id] <= 0.0:
			_shocked.erase(id)
	for flare: Array in _flares:
		flare[1] -= delta
	_flares = _flares.filter(func(f: Array) -> bool: return f[1] > 0.0)
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.has_method("take_damage") or enemy.is_dead() or _shocked.has(enemy.get_instance_id()):
			continue
		var at := Geometry2D.get_closest_point_to_segment(enemy.global_position, global_position, _other)
		var gap := at.distance_to(enemy.global_position) - half_extent(enemy, at - enemy.global_position)
		if gap <= WIRE_REACH:
			_shock(enemy, at)


func _shock(enemy: Node2D, at: Vector2) -> void:
	_shocked[enemy.get_instance_id()] = SHOCK_EVERY
	_flares.append([at, FLARE_TIME])
	BossBody.deal(enemy, int(stats["damage"]), credit(), Vector2.ZERO, at, true)
	if is_instance_valid(enemy) and not enemy is BossBody and enemy.has_method("apply_slow"):
		enemy.apply_slow(0.02, stats["stun"])
	if _quiet_for <= 0.0:
		_quiet_for = SHOCK_GAP
		Global.play_sfx(SHOCK_SOUND, SHOCK_VOLUME)


func _draw() -> void:
	if is_waiting():
		_draw_post(Vector2.ZERO)
		_draw_offer()
		return
	var other := to_local(_other)
	draw_line(FEET * 0.6, other + FEET * 0.6, Color(0, 0, 0, 0.25), 2.0)
	_draw_post(other)
	_draw_post(Vector2.ZERO)
	var from := TOP
	var to := other + TOP
	var glow := Color(COLOR, 0.35 + 0.1 * sin(_age * 30.0))
	draw_line(from, to, glow, 4.0)
	draw_polyline(_jagged(from, to), Color(COLOR, 0.9), 1.5)
	draw_line(from, to, Color(1, 1, 1, 0.75), 1.0)
	for flare: Array in _flares:
		var k: float = flare[1] / FLARE_TIME
		var at: Vector2 = to_local(flare[0]) + TOP
		draw_circle(at, 7.0 * k, Color(COLOR, 0.5 * k))
		draw_circle(at, 3.0 * k, Color(1, 1, 1, k))
	draw_time_ring(11.0, Color(1, 1, 1, 0.6), 1.0)


func _draw_offer() -> void:
	draw_circle(TOP, 2.0 + sin(_age * 8.0), Color(COLOR, 0.6))
	if ghost or not is_instance_valid(owner_player):
		return
	var here: Vector2 = owner_player.global_position
	if _can_wire(global_position, here):
		draw_dashed_line(TOP, to_local(here), Color(COLOR, 0.5), 1.0, 4.0)


func _draw_post(at: Vector2) -> void:
	draw_circle(at + FEET, 5.0, Color(0, 0, 0, 0.25))
	draw_texture(POST, (at + FEET - POST_FOOT).round())


func _jagged(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([a])
	var steps := maxi(int(a.distance_to(b) / 9.0), 2)
	var side := (b - a).orthogonal().normalized()
	for i in range(1, steps):
		points.append(a.lerp(b, i / float(steps)) + side * randf_range(-3.0, 3.0))
	points.append(b)
	return points
