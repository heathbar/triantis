extends "res://game/equipment/riot_shield.gd"

const CHARGE_TIME := 0.6
# After the charge, what it drove can still be sliding into a wall. The shield
# stays up until then too: a stunned enemy still hurts to touch.
const FOLLOW_TIME := 0.35
# So they stay in front of the shield.
const LEAD := 1.12
const BEHIND := 6.0
const LAST_SHOVE := 24.0
# Off the wall, or they'd be left touching whoever they stunned.
const REBOUND := 180.0
const THUD := preload("res://assets/weapons/equipment/grapple_slam.wav")
const THUD_VOLUME := 0.3

var _clock := 0.0
var _start := Vector2.ZERO
var _charging := true
var _driven: Array[Node2D] = []


func _ready() -> void:
	super()
	_start = global_position
	if ghost or not is_instance_valid(owner_player):
		return
	_facing = Vector2.from_angle(owner_player.body.rotation)
	owner_player.start_dash(_facing * stats["distance"] / CHARGE_TIME, CHARGE_TIME)


func _ghost_tick(delta: float) -> void:
	_clock += delta
	super(delta)


func _tick(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(owner_player) or owner_player.is_dead() \
			or _clock > CHARGE_TIME + FOLLOW_TIME:
		expire()
		return
	if _charging:
		global_position = owner_player.global_position
		if owner_player.is_dashing():
			_drive()
		else:
			_let_go()
	_check_walls()
	queue_redraw()


func _drive() -> void:
	var speed: float = stats["distance"] / CHARGE_TIME
	for enemy in enemies_within(global_position, stats["reach"]):
		if _facing.dot(enemy.global_position - global_position) < -BEHIND:
			continue
		var id := enemy.get_instance_id()
		if not _bashed.has(id):
			_bashed[id] = true
			_bash(enemy, speed)
		if is_instance_valid(enemy) and not enemy is BossBody and enemy.has_method("apply_pull"):
			enemy.apply_pull(_facing * speed * LEAD)


func _bash(enemy: Node2D, speed: float) -> void:
	if not enemy is BossBody:
		_driven.append(enemy)
		var tracker := ChallengeTracker.find(self)
		if tracker:
			tracker.shield_shove(owner_player, enemy)
		if enemy.get("is_mirror"):
			# Its own game moves it, so it gets the whole push at once.
			var push := _facing * speed * maxf(CHARGE_TIME - _clock, 0.1)
			enemy.apply_knockback(push)
			_fx().watch_for_wall(enemy, push, stats["stun"])
	BossBody.deal(enemy, int(stats["damage"]), credit(), Vector2.ZERO, enemy.global_position, true)


func _let_go() -> void:
	_charging = false
	for enemy: Variant in _driven:
		if is_instance_valid(enemy) and not enemy.is_dead() and not enemy.get("is_mirror"):
			enemy.apply_knockback(_facing * LAST_SHOVE)


func _check_walls() -> void:
	var fx := _fx()
	for i in range(_driven.size() - 1, -1, -1):
		var enemy: Variant = _driven[i]
		if not is_instance_valid(enemy) or enemy.is_dead() or enemy.get("is_mirror"):
			_driven.remove_at(i)
			continue
		if fx == null or not fx.against_wall(enemy, _facing):
			continue
		_driven.remove_at(i)
		fx.wall_stun(enemy, stats["stun"])
		Global.play_sfx(THUD, THUD_VOLUME)
		if _charging and global_position.distance_to(enemy.global_position) <= stats["reach"]:
			owner_player.stop_dash()
			owner_player.velocity = Vector2.ZERO
			owner_player.kick(-_facing * REBOUND)


func _fx() -> Node:
	return owner_player.game.class_mod_fx if owner_player.game else null


func _draw() -> void:
	var fade := 1.0 - clampf((_clock - CHARGE_TIME) / FOLLOW_TIME, 0.0, 1.0)
	var from := to_local(_start)
	var side := _facing.orthogonal()
	for k in 3:
		var off := side * (k - 1) * 8.0
		draw_line(from.lerp(Vector2.ZERO, 0.35 + 0.15 * absf(k - 1)) + off, off, Color(COLOR, 0.35 * fade), 2.0)
	if _charging or ghost:
		super()
