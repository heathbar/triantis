extends Deployable

const COLOR := Color(0.55, 0.75, 1.0)
const ART := preload("res://assets/weapons/equipment/riot_shield.png")
const FRAMES := 16
const ART_ANCHOR := Vector2(15, 27)
const FEET_Y := 15.0
const STAND_OUT := Vector2(9.0, 4.0)
## Behind and to the side, so it peeks out past them instead of hiding.
const BEHIND_SIN := -0.25
const BEHIND_OUT_Y := 8.0
const BEHIND_SIDE := 8.0
const BASH_INTERVAL := 0.5
const SHIELD_OFFSET := 11.0

var _facing := Vector2.RIGHT
var _bashed := {}


func _ready() -> void:
	super()
	z_index = 5
	if ghost:
		_facing = Vector2.from_angle(ghost_value)
		return
	for other in get_tree().get_nodes_in_group("deployables"):
		if other != self and other.get("kind") == kind and other.get("owner_player") == owner_player:
			other.expire()
	if is_instance_valid(owner_player):
		owner_player.set_contact_shield(self, true)


func _exit_tree() -> void:
	if is_instance_valid(owner_player):
		owner_player.set_contact_shield(self, false)


func ghost_state() -> float:
	return _facing.angle()


func _ghost_tick(delta: float) -> void:
	_facing = Vector2.from_angle(lerp_angle(_facing.angle(), ghost_value, 1.0 - exp(-20.0 * delta)))
	queue_redraw()


func _tick(delta: float) -> void:
	if not is_instance_valid(owner_player) or owner_player.is_dead():
		expire()
		return
	global_position = owner_player.global_position
	_facing = Vector2.from_angle(owner_player.body.rotation)
	for id in _bashed.keys():
		_bashed[id] -= delta
		if _bashed[id] <= 0.0:
			_bashed.erase(id)
	for enemy in enemies_within(global_position, stats["reach"]):
		var away := global_position.direction_to(enemy.global_position)
		if away == Vector2.ZERO:
			away = _facing.orthogonal()
		var side := _facing.orthogonal()
		if side.dot(away) < 0.0:
			side = -side
		var shove := (side * 0.8 + away * 0.6).normalized()
		if not enemy is BossBody and enemy.has_method("apply_pull"):
			enemy.apply_pull(shove * stats["push"])
		var id := enemy.get_instance_id()
		if not _bashed.has(id):
			_bashed[id] = BASH_INTERVAL
			if not enemy is BossBody:
				var tracker := ChallengeTracker.find(self)
				if tracker:
					tracker.shield_shove(owner_player, enemy)
			BossBody.deal(enemy, int(stats["damage"]), credit(), shove * 6.0, enemy.global_position, true)
	queue_redraw()


func _draw() -> void:
	var behind := _facing.y < BEHIND_SIN
	z_index = -1 if behind else 5
	var glow := COLOR
	glow.a = 0.18
	draw_circle(Vector2.ZERO, stats.get("reach", 30.0), glow)
	var frame := posmod(roundi(_facing.angle() / TAU * FRAMES), FRAMES)
	var size := Vector2(ART.get_width() / float(FRAMES), ART.get_height())
	var stand := Vector2(_facing.x * STAND_OUT.x, FEET_Y + _facing.y * STAND_OUT.y)
	if behind:
		var side := -1.0 if _facing.x < -0.01 else 1.0
		stand = Vector2(side * maxf(absf(stand.x), BEHIND_SIDE), FEET_Y + _facing.y * BEHIND_OUT_Y)
	draw_texture_rect_region(ART, Rect2((stand - ART_ANCHOR).round(), size),
		Rect2(Vector2(frame * size.x, 0), size))
	draw_time_ring(SHIELD_OFFSET + 5.0, COLOR, 1.0)
