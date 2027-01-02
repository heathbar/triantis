extends Deployable

const COLOR := Color(1.0, 0.85, 0.35)
const GRAB_COLOR := Color(0.45, 0.8, 1.0)
const DASH_TIME := 0.18
const REACH := 14.0
const FADE := 0.15

var _direction := Vector2.RIGHT
var _start := Vector2.ZERO
var _clock := 0.0
var _hit := {}
var _grabbed := {}


func _ready() -> void:
	super()
	z_index = 5
	_start = global_position
	if ghost or not is_instance_valid(owner_player):
		return
	var moving: Vector2 = owner_player.velocity
	_direction = moving.normalized() if moving.length() > 10.0 \
		else Vector2.from_angle(owner_player.body.rotation)
	owner_player.start_dash(_direction * stats.get("distance", 110.0) / DASH_TIME, DASH_TIME)


func _ghost_tick(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _tick(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(owner_player) or _clock > DASH_TIME + FADE:
		expire()
		return
	if _clock <= DASH_TIME + delta:
		global_position = owner_player.global_position
		for enemy in enemies_within(global_position, REACH):
			var id := enemy.get_instance_id()
			if _hit.has(id):
				continue
			_hit[id] = true
			var side := _direction.orthogonal()
			if side.dot(enemy.global_position - global_position) < 0.0:
				side = -side
			if not stats.has("damage"):
				if not enemy is BossBody and enemy.has_method("apply_knockback"):
					enemy.apply_knockback(side * stats.get("knockback", 0.0))
				continue
			BossBody.deal(enemy, int(stats["damage"]), credit(), side * stats.get("knockback", 0.0),
				enemy.global_position, true)
		if stats.has("grab"):
			_grab()
	queue_redraw()


func _grab() -> void:
	for group in [&"pickups", &"pickup_mirrors"]:
		for pickup: Node2D in get_tree().get_nodes_in_group(group):
			var id := pickup.get_instance_id()
			if _grabbed.has(id) or global_position.distance_to(pickup.global_position) > stats["grab"] \
					or not pickup.pull_to(owner_player):
				continue
			_grabbed[id] = true
			if _grabbed.size() * float(stats["refund"]) <= owner_player.equipment_cooldown_total / 2.0:
				owner_player.equipment_cooldown = maxf(owner_player.equipment_cooldown - stats["refund"], 0.0)


func _draw() -> void:
	var fade := 1.0 - clampf((_clock - DASH_TIME) / FADE, 0.0, 1.0)
	if stats.has("grab"):
		var ring := GRAB_COLOR
		ring.a = 0.35 * fade
		var closing := clampf(_clock / (DASH_TIME + FADE), 0.0, 1.0)
		draw_arc(Vector2.ZERO, stats["grab"] * (1.0 - 0.8 * closing), 0.0, TAU, 48, ring, 1.0)
	var c := GRAB_COLOR if stats.has("grab") else COLOR
	c.a = 0.6 * fade
	var from := to_local(_start)
	draw_line(from, Vector2.ZERO, c, 6.0)
	c.a = 0.9 * fade
	draw_line(from.lerp(Vector2.ZERO, 0.5), Vector2.ZERO, c, 2.0)
