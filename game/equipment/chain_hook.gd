extends Deployable
## Chain Hook (the Tank's, 2026-12-19; replaced the Barricade): a hook on a
## chain, thrown where its owner faces at THROW_SPEED, out to `range` px.
## Auto-aim: if an enemy in reach is within AUTO_AIM_ARC either side of
## that (with no block between), it's thrown straight at the closest one.
##   - Each enemy it catches takes `damage`. One the bite kills, it pierces
##     and flies on (asked 2026-12-25), to the end of its reach or the next
##     enemy it doesn't kill.
##   - That enemy is yanked back (or shoved out) to LAND_GAP px short of
##     its owner's hurtbox, clear of touching it, stunned for `stun` s. The yank is one hard shove
##     (Enemy.apply_knockback, sized by knockback_for so it lands where it
##     should), so walls and fences still stop it, and another squad's enemy
##     is moved by its own game.
##   - A boss, or anything else that can't be moved (a nest), takes the hit
##     and pulls its owner to it instead (Player.start_dash: unhurt on the
##     way, stopped by whatever's in it).
##   - A block (a wall, PhysicsLayers.WALLS) catches it too: the hook bites
##     in and pulls its owner up to it, the same way.
##   - A boss's barrier (BossBody.blocks_shots: the Lighthouse's logs, the
##     Vault's wall) stops it, and it comes back empty, as it does from the
##     end of its reach.
## Engineering raises the range and the stun (game/equipment/equipment.gd).
##
## The node rides on the hook's head; the chain is drawn back to its owner's
## hand. Squads: a ghost (another squad's) draws the chain back to where it
## was thrown from, and turns its head by ghost_state().

const TEXTURE := preload("res://assets/weapons/equipment/chain_hook.png")
## The head, turned a full circle in FRAMES steps, side by side
## (pixel-art/equipment/chain_hook.py); frame 0 points right.
const FRAMES := 16
## Placeholders until the user's own sounds replace them.
const THROW_SOUND := preload("res://assets/weapons/equipment/chain_hook.wav")
const CATCH_SOUND := preload("res://assets/weapons/equipment/chain_hook_catch.wav")
const THROW_VOLUME := 0.45
const CATCH_VOLUME := 0.5

const THROW_SPEED := 620.0
const RETURN_SPEED := 900.0
## How fast it pulls its owner to something it can't move.
const PULL_SPEED := 520.0
## Enemies this close to the hook's path are caught (it's a rectangle this
## wide either side, like a shot's).
const CATCH_REACH := 5.0
## Where the chain leaves the owner, from their centre.
const HAND := 8.0
## The owner's half size, if they have no shapes to measure (player.tscn's):
## their hurtbox (what an enemy hurts them by touching) and their body (what
## stops them against a wall).
const OWNER_HURT_HALF := Vector2(15.0, 14.5)
const OWNER_BODY_HALF := Vector2(13.0, 12.5)
## The gap a caught enemy lands at, from its edge to its owner's hurtbox, so
## it doesn't hurt them the moment it lands (asked 2026-12-25: 30 px).
const LAND_GAP := 30.0
## Auto-aim: enemies this far either side of where its owner aims pull the
## throw onto the closest of them (asked 2026-12-25: 30 degrees).
const AUTO_AIM_ARC := PI / 6.0
## The gap its owner is pulled up to, short of a block or a boss.
const PULL_GAP := 1.0
## Seconds the chain stays taut on a caught enemy as it flies in.
const YANK_TIME := 0.3
## Gone after this long whatever happens (a pull that never ends...).
const MAX_LIFE := 2.5
## The chain: outline, dark links, light links.
const CHAIN_OUTLINE := Color8(26, 24, 42)
const CHAIN_DARK := Color8(98, 104, 124)
const CHAIN_LIGHT := Color8(204, 208, 216)

enum Phase { OUT, YANK, PULL, BACK }

var phase := Phase.OUT
## Which way it was thrown.
var _dir := Vector2.RIGHT
## Where it was thrown from (world).
var _from := Vector2.ZERO
var _travelled := 0.0
## What it caught (YANK, PULL), and when.
var _caught: Node2D = null
## Enemies it has bitten and killed on the way out (never caught again).
var _pierced: Array[Node] = []
var _caught_at := 0.0
var _clock := 0.0
var _sweep_shape: RectangleShape2D
var _sweep_query: PhysicsShapeQueryParameters2D


func _ready() -> void:
	super()
	z_index = 12  # Over its owner: the chain comes out of their hand.
	if ghost:
		return  # (Follows the real one's reports.)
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


## Out along _dir: catches the first enemy on this frame's stretch, or
## stops at a wall, a barrier or the end of its reach and comes back.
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
		phase = Phase.BACK  # A barrier.
	elif blocked != Vector2.INF:
		_bite_block()
	elif _travelled >= reach - 0.01:
		phase = Phase.BACK


## `aim`, or the way to the closest enemy within AUTO_AIM_ARC of it that the
## hook can reach: alive, in range, no block in the way, not a boss's
## barrier, a sleeping boss part or an objective structure (a nest).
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


## The nearest enemy the hook's stretch a -> b touches (a Node2D), `true` if
## a boss's barrier is in the way first, or null.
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


## Bites `target`: the hit, then the yank (or the pull, for something that
## can't be moved), and true. False if the bite killed it (it flies on).
func _catch(target: Node2D) -> bool:
	HitContext.push(StringName(kind), self)
	DamageStats.push(DamageStats.EQUIPMENT)
	BossBody.deal(target, int(stats.get("damage", 6)), credit(), Vector2.ZERO, global_position, true)
	DamageStats.pop()
	HitContext.pop()
	Global.play_sfx(CATCH_SOUND, CATCH_VOLUME)
	_caught = target
	_caught_at = _clock
	if not _caught_still_there():
		# The bite killed it: the hook flies on (_fly_out).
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
		# A shove carries an enemy knockback / mass pixels: this lands it
		# (in from further out, or out from closer in).
		var mass: Variant = target.get("mass")
		target.apply_knockback(along * knockback_for(dist - land) * (float(mass) if mass != null else 1.0))
	if target.has_method("apply_slow"):
		target.apply_slow(0.02, YANK_TIME + float(stats.get("stun", 0.8)))
	phase = Phase.YANK
	return true


## A block caught it: it bites in and pulls its owner up to it.
func _bite_block() -> void:
	Global.play_sfx(CATCH_SOUND, CATCH_VOLUME)
	_pull_owner()


## Its owner is pulled along the chain to just short of the hook.
func _pull_owner() -> void:
	var to_hook: Vector2 = global_position - owner_player.global_position
	var dir := to_hook.normalized()
	var go := to_hook.length() - PULL_GAP \
		- reach_along(owner_player.get_node_or_null("CollisionShape2D"), dir, OWNER_BODY_HALF)
	if go <= 2.0:
		phase = Phase.BACK
		return
	owner_player.start_dash(dir * PULL_SPEED, go / PULL_SPEED)
	phase = Phase.PULL


## The knockback (before mass) that carries an enemy `distance` px. A shove
## of N starts at N x KNOCKBACK_DECAY px/s and shrinks every physics step,
## which carries it a little over N (~10% at 60 steps a second).
func knockback_for(distance: float) -> float:
	var k := Enemy.KNOCKBACK_DECAY * get_physics_process_delta_time()
	if k <= 0.0:
		return distance
	return distance * (1.0 - exp(-k)) / k


## How far `shape_node`'s rectangle reaches from its centre along `dir` (a
## unit vector): `fallback` half size if it has none.
static func reach_along(shape_node: Node, dir: Vector2, fallback: Vector2) -> float:
	var half := fallback
	if shape_node is CollisionShape2D and (shape_node as CollisionShape2D).shape is RectangleShape2D:
		var s := shape_node as CollisionShape2D
		half = (s.shape as RectangleShape2D).size / 2.0 * s.global_scale.abs()
	return absf(dir.x) * half.x + absf(dir.y) * half.y


## How far `enemy` reaches from its centre along `dir`: its collision
## rectangle (scaled for elites), else a circle's radius, else Deployable's
## guess.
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


## Where a wall cuts a -> b (world), or Vector2.INF.
func _wall_between(a: Vector2, b: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(a, b, PhysicsLayers.WALLS)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector2.INF


## The owner's hand (world): HAND out from them towards the hook.
func _hand() -> Vector2:
	if ghost or not is_instance_valid(owner_player):
		return _from
	var centre: Vector2 = owner_player.global_position
	var out := (global_position - centre).normalized()
	return centre + (out if out != Vector2.ZERO else _dir) * HAND


## Which way the head points: out along the throw, or along a taut chain.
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
	draw_texture_rect_region(TEXTURE, Rect2(Vector2(-half, -half), Vector2(size, size)),
		Rect2(f * size, 0.0, size, size))


## The chain from `a` to `b` (local): a dark line, links of steel along it
## (two light pixels, two dark).
func _draw_chain(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 1.0:
		return
	draw_line(a, b, CHAIN_OUTLINE, 3.0)
	var step := (b - a) / length
	for k in int(length):
		var c := CHAIN_LIGHT if k % 4 < 2 else CHAIN_DARK
		draw_rect(Rect2((a + step * k).floor(), Vector2.ONE), c)
