extends Deployable
## The yank is one hard shove (Enemy.apply_knockback), so walls and fences still
## stop it, and another squad's enemy is moved by its own game.

const TEXTURE := preload("res://assets/weapons/equipment/chain_hook.png")
const GRAPPLE_TEXTURE := preload("res://assets/weapons/equipment/grapple_hook.png")
const FRAMES := 16
## Placeholders until the final sounds replace them.
const THROW_SOUND := preload("res://assets/weapons/equipment/chain_hook.wav")
const CATCH_SOUND := preload("res://assets/weapons/equipment/chain_hook_catch.wav")
const SLAM_SOUND := preload("res://assets/weapons/equipment/grapple_slam.wav")
const THROW_VOLUME := 0.45
const CATCH_VOLUME := 0.5
const SLAM_VOLUME := 0.6
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")

const THROW_SPEED := 620.0
const RETURN_SPEED := 900.0
const PULL_SPEED := 520.0
const CATCH_REACH := 5.0
const HAND := 8.0
const OWNER_HURT_HALF := Vector2(15.0, 14.5)
const OWNER_BODY_HALF := Vector2(13.0, 12.5)
## So it doesn't hurt them the moment it lands.
const LAND_GAP := 30.0
const AUTO_AIM_ARC := PI / 6.0
const PULL_GAP := 1.0
const YANK_TIME := 0.3
# The Grapple Hook's landing would otherwise put its owner in touch with
# everything it just stunned.
const SLAM_SHOVE := 24.0
const SLAM_COLOR := Color(0.9, 0.8, 0.6)
const SLAM_DUST := 6
## Gone after this long whatever happens (a pull that never ends...).
const MAX_LIFE := 2.5
const CHAIN_OUTLINE := Color8(26, 24, 42)
const CHAIN_DARK := Color8(98, 104, 124)
const CHAIN_LIGHT := Color8(204, 208, 216)

enum Phase { OUT, YANK, PULL, BACK }

var phase := Phase.OUT
var _dir := Vector2.RIGHT
var _from := Vector2.ZERO
var _travelled := 0.0
var _caught: Node2D = null
var _pierced: Array[Node] = []
var _caught_at := 0.0
var _clock := 0.0
var _sweep_shape: RectangleShape2D
var _sweep_query: PhysicsShapeQueryParameters2D


func _ready() -> void:
	super()
	z_index = 12
	if ghost:
		return
	if is_instance_valid(owner_player):
		_dir = Vector2.from_angle(owner_player.body.rotation)
	_from = global_position
	_dir = _auto_aim(_dir)
	global_position += _dir * HAND
	Global.play_sfx(THROW_SOUND, THROW_VOLUME)


func ghost_state() -> float:
	return _head_angle()


func ghost_setup() -> Dictionary:
	return {"from": _from}


func apply_ghost_setup(setup: Dictionary) -> void:
	_from = setup.get("from", global_position)


func _tick(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(owner_player) or owner_player.is_dead() or _clock > MAX_LIFE:
		expire()
		return
	match phase:
		Phase.OUT:
			_fly_out(delta)
		Phase.YANK:
			if not _caught_still_there() or _clock - _caught_at > YANK_TIME:
				expire()
				return
			global_position = _caught.global_position
		Phase.PULL:
			if not owner_player.is_dashing():
				if stats.has("pull_owner"):
					_slam()
				expire()
				return
		Phase.BACK:
			var hand := _hand()
			var to_hand := hand - global_position
			var step := RETURN_SPEED * delta
			if to_hand.length() <= step:
				expire()
				return
			global_position += to_hand.normalized() * step
	queue_redraw()


func _fly_out(delta: float) -> void:
	var reach: float = stats.get("range", 160.0)
	var step := minf(THROW_SPEED * delta, reach - _travelled)
	var a := global_position
	var b := a + _dir * step
	var blocked := _wall_between(a, b)
	if blocked != Vector2.INF:
		b = blocked
	var hit: Variant = _first_on(a, b)
	while hit is Node2D:
		if _catch(hit):
			return
		# The bite killed it: on through where it was, along this frame's stretch.
		var length := a.distance_to(b)
		a += _dir * clampf((hit.global_position - a).dot(_dir), 0.0, length)
		hit = _first_on(a, b)
	global_position = b
	_travelled += step
	if hit != null:
		phase = Phase.BACK
	elif blocked != Vector2.INF:
		_bite_block()
	elif _travelled >= reach - 0.01:
		phase = Phase.BACK


func _auto_aim(aim: Vector2) -> Vector2:
	var reach: float = stats.get("range", 160.0) + HAND
	var best_d := INF
	var best := aim
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if not e is Node2D or not e.has_method("take_damage") or e.is_dead() \
				or e.is_in_group("objective_structures"):
			continue
		if e is BossBody and (e.blocks_shots or e.dormant):
			continue
		var to: Vector2 = (e as Node2D).global_position - _from
		var d := to.length()
		if d > reach + _enemy_reach(e, -to / d if d > 0.0 else Vector2.ZERO) or d < 0.01 or d >= best_d:
			continue
		if absf(aim.angle_to(to)) > AUTO_AIM_ARC:
			continue
		if _wall_between(_from, (e as Node2D).global_position) != Vector2.INF:
			continue
		best_d = d
		best = to / d
	return best


func _first_on(a: Vector2, b: Vector2) -> Variant:
	if _sweep_query == null:
		_sweep_shape = RectangleShape2D.new()
		_sweep_query = PhysicsShapeQueryParameters2D.new()
		_sweep_query.shape = _sweep_shape
		_sweep_query.collision_mask = PhysicsLayers.ENEMIES
	_sweep_shape.size = Vector2(a.distance_to(b) + CATCH_REACH * 2.0, CATCH_REACH * 2.0)
	_sweep_query.transform = Transform2D(_dir.angle(), (a + b) / 2.0)
	var best: Node2D = null
	var best_d := INF
	var barrier := false
	for result in get_world_2d().direct_space_state.intersect_shape(_sweep_query, 32):
		var c: Node2D = result.collider
		if not c.is_in_group("enemies") or not c.has_method("take_damage") or c.is_dead() \
				or c in _pierced:
			continue
		if c is BossBody and c.blocks_shots:
			barrier = true
			continue
		var d := a.distance_squared_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	if best:
		return best
	return true if barrier else null


func _catch(target: Node2D) -> bool:
	if stats.has("pull_owner"):
		Global.play_sfx(CATCH_SOUND, CATCH_VOLUME)
		if target.has_method("apply_slow") and not target is BossBody:
			target.apply_slow(0.02, YANK_TIME)
		_pull_owner()
		return true
	HitContext.push(StringName(kind), self)
	DamageStats.push(DamageStats.EQUIPMENT)
	BossBody.deal(target, int(stats.get("damage", 6)), credit(), Vector2.ZERO, global_position, true)
	DamageStats.pop()
	HitContext.pop()
	Global.play_sfx(CATCH_SOUND, CATCH_VOLUME)
	_caught = target
	_caught_at = _clock
	if not _caught_still_there():
		_pierced.append(target)
		_caught = null
		return false
	var unmovable := target is BossBody or target.is_in_group("objective_structures") \
		or not target.has_method("apply_knockback")
	if unmovable:
		_pull_owner()
		return true
	var to_owner: Vector2 = owner_player.global_position - target.global_position
	var dist := to_owner.length()
	var along := to_owner / dist if dist > 0.0 else -_dir
	var land := reach_along(owner_player.get_node_or_null("Hurtbox/CollisionShape2D"), along, OWNER_HURT_HALF) \
		+ _enemy_reach(target, along) + LAND_GAP
	if absf(dist - land) > 1.0:
		# A shove carries an enemy knockback / mass pixels.
		var mass: Variant = target.get("mass")
		target.apply_knockback(along * knockback_for(dist - land) * (float(mass) if mass != null else 1.0))
	if target.has_method("apply_slow"):
		target.apply_slow(0.02, YANK_TIME + float(stats.get("stun", 0.8)))
	phase = Phase.YANK
	return true


func _bite_block() -> void:
	Global.play_sfx(CATCH_SOUND, CATCH_VOLUME)
	_pull_owner()


func _pull_owner() -> void:
	var to_hook: Vector2 = global_position - owner_player.global_position
	var dir := to_hook.normalized()
	var go := to_hook.length() - PULL_GAP \
		- reach_along(owner_player.get_node_or_null("CollisionShape2D"), dir, OWNER_BODY_HALF)
	if go <= 2.0:
		if stats.has("pull_owner"):
			_slam()
		phase = Phase.BACK
		return
	owner_player.start_dash(dir * PULL_SPEED, go / PULL_SPEED)
	phase = Phase.PULL


func _slam() -> void:
	var at: Vector2 = owner_player.global_position
	var stunned := 0
	HitContext.push(StringName(kind), self)
	DamageStats.push(DamageStats.EQUIPMENT)
	for enemy in enemies_within(at, stats["radius"]):
		BossBody.deal(enemy, int(stats["damage"]), credit(),
			at.direction_to(enemy.global_position) * SLAM_SHOVE, at, true)
		if not enemy is BossBody and enemy.has_method("apply_slow"):
			stunned += 1
			if is_instance_valid(enemy) and not enemy.is_dead():
				enemy.apply_slow(0.02, float(stats["stun"]))
	DamageStats.pop()
	HitContext.pop()
	Visuals.ring(get_parent(), at, stats["radius"], SLAM_COLOR)
	for i in SLAM_DUST:
		var way := Vector2.from_angle(TAU * i / SLAM_DUST)
		ModArt.play(get_parent(), "dash_dust", at + way * stats["radius"] * 0.5, 0.06, 0.0, way.x < 0.0)
	Global.play_sfx(SLAM_SOUND, SLAM_VOLUME)
	var tracker := ChallengeTracker.find(self)
	if tracker:
		tracker.kit_goals.slam_landed(owner_player, stunned)


## A shove of N starts at N x KNOCKBACK_DECAY px/s and shrinks every physics
## step, which carries it a little over N (about 10% at 60 steps a second).
func knockback_for(distance: float) -> float:
	var k := Enemy.KNOCKBACK_DECAY * get_physics_process_delta_time()
	if k <= 0.0:
		return distance
	return distance * (1.0 - exp(-k)) / k


static func reach_along(shape_node: Node, dir: Vector2, fallback: Vector2) -> float:
	var half := fallback
	if shape_node is CollisionShape2D and (shape_node as CollisionShape2D).shape is RectangleShape2D:
		var s := shape_node as CollisionShape2D
		half = (s.shape as RectangleShape2D).size / 2.0 * s.global_scale.abs()
	return absf(dir.x) * half.x + absf(dir.y) * half.y


static func _enemy_reach(enemy: Node2D, dir: Vector2) -> float:
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node and shape_node.shape is RectangleShape2D:
		return reach_along(shape_node, dir, Vector2.ZERO)
	if shape_node and shape_node.shape is CircleShape2D:
		return (shape_node.shape as CircleShape2D).radius * maxf(absf(enemy.scale.x), absf(enemy.scale.y))
	return half_extent(enemy)


func _caught_still_there() -> bool:
	if not is_instance_valid(_caught) or _caught.is_queued_for_deletion():
		return false
	return not _caught.is_dead()


func _wall_between(a: Vector2, b: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(a, b, PhysicsLayers.WALLS)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector2.INF


func _hand() -> Vector2:
	if ghost or not is_instance_valid(owner_player):
		return _from
	var centre: Vector2 = owner_player.global_position
	var out := (global_position - centre).normalized()
	return centre + (out if out != Vector2.ZERO else _dir) * HAND


func _head_angle() -> float:
	if phase == Phase.OUT or phase == Phase.BACK or ghost:
		return _dir.angle()
	return (global_position - _hand()).angle()


func _ghost_tick(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	_draw_chain(to_local(_hand()), Vector2.ZERO)
	var angle := ghost_value if ghost else _head_angle()
	var size := float(TEXTURE.get_height())
	var f := posmod(roundi(angle / (TAU / FRAMES)), FRAMES)
	var half := floorf(size / 2.0)
	draw_texture_rect_region(GRAPPLE_TEXTURE if stats.has("pull_owner") else TEXTURE, Rect2(Vector2(-half, -half), Vector2(size, size)),
		Rect2(f * size, 0.0, size, size))


func _draw_chain(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 1.0:
		return
	draw_line(a, b, CHAIN_OUTLINE, 3.0)
	var step := (b - a) / length
	for k in int(length):
		var c := CHAIN_LIGHT if k % 4 < 2 else CHAIN_DARK
		draw_rect(Rect2((a + step * k).floor(), Vector2.ONE), c)
