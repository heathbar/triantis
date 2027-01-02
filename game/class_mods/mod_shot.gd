extends "res://game/weapons/projectile.gd"
## An orb (wave_art "arcane_orb") also pops on every boss body it touches, then
## flies on: bosses are too big and too alone for its pierce, and its pop would
## otherwise always land far behind them.

const Blast := preload("res://game/equipment/blast.gd")
const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")

var fx: Node

var pierce_left := 0
var pierce_gain := 0.0
var pierced_mark := 1.0
var pierced_secs := 0.0
var big_bonus := 0.0
var bounces_left := 0
var bounce_gain := 0.0
var seek := false
var homing := false
var mark_mult := 1.0
var mark_secs := 0.0
var mark_spread := 0.0
var mark_drop := 0
var stun_secs := 0.0
var blast_radius := 0.0
var slow_mult := 1.0
var slow_secs := 0.0
var flak_shards := 0
var flak_at := 1.0
var shard_pierce := 0
var shard_gain := 0.0
var close_range := 0.0
var close_bonus := 0.0
var volley := -1
var volley_size := 1
var pellet_weight := 1
var is_shard := false
var wave_art := ""
var burst_radius := 0.0
var burst_mult := 1.0
## So its damage counts as CLASS_MOD rather than the gun's (DamageStats).
var burst_by_mod := false
var bomblets := 0
var nail_secs := 0.0
var line_secs := 0.0
var heal := false
var heal_remote := false
var stim := false
var toxin_dps := 0.0
var toxin_secs := 0.0
var toxin_spread := 0.0
var toxin_heals := false
var through_walls := false
var returns := false
var burn_dps := 0.0
var burn_secs := 0.0
var burn_stacks := 1
var storm_every := 0.0
var storm_reach := 0.0
var storm_share := 0.0
var storm_chain := 0
var storm_chain_share := 0.0
var void_reach := 0.0
var void_pull := 0.0
var void_feed := 0
var void_feed_pop := 0.0
var void_feed_radius := 0.0
var void_feed_slow := 0.0
var feeds_next := false
var vortex_radius := 0.0
var vortex_secs := 0.0
var vortex_crush := 0.0
var focus_first := 0.0
var focus_pop := false
var frost_mult := 1.0
var frost_secs := 0.0
var frost_freeze := 0.0
var frost_aura := 0.0
var frost_burst := 0.0
var comes_home := false
var pin_secs := 0.0
var stick_secs := 0.0
var scorch_secs := 0.0
var scorch_stacks := 0
var tint := Color.WHITE
var edge_bounds := Rect2()

## Other squads' copies are `cosmetic`: they fly straight and stop at their
## range, hitting nothing.
static var echo := Callable()

const SEEK_RANGE := 200.0
const HOMING_RANGE := 140.0
const HOMING_TURN := 8.0
const BOUNCE_RANGE := 0.7
const FLAME_GROW := 2.6
const ORB_FRAME := 0.07
const ORB_TRAIL := 3
const ORB_TRAIL_GAP := 4.0
const ORB_TRAIL_COLOR := Color(0.55, 0.9, 1.0)
const FIRE_TRAIL_COLOR := Color(1.0, 0.55, 0.15)
const ECHO_TRAIL_COLOR := Color(1.0, 0.55, 0.85)
const ORBS := ["arcane_orb", "fireball", "echo_orb"]
const POPS := {"arcane_orb": "arcane_pop", "echo_orb": "echo_pop"}
# Copies of them in other squads' games stop at the first enemy, as these do.
const SOLID := ["bolt", "knife"]
const SOLID_TRAIL := 14.0
# It gives up on a shooter who outruns it.
const HOME_REACH := 10.0
const HOME_PATIENCE := 3.0
const POP_FRAME := 0.05
const STORM_COLOR := Color(0.75, 0.95, 1.0)
const STORM_CHAIN_REACH := 90.0
const VOID_COLOR := Color(0.6, 0.35, 1.0)
const VOID_GROW := 0.04
const VOID_MIN_SPEED := 0.5

var _hit_ids := {}
var _kills := 0
var _struck: BossBody
var _start := Vector2.ZERO
var _returned := false
var _base_size := Vector2.ZERO
var _storm_left := 0.0
var _first_done := false
var allies_passed := {}
var fed := 0
var _base_speed := 0.0
var _tethers := PackedVector2Array()
var _chilled_ids := {}
# Once per boss: both ways would beat the standard orb by a third.
var _best_leg := 0
var _popped_on := {}


func _ready() -> void:
	super()
	_start = global_position
	_base_size = size
	_base_speed = speed
	_storm_left = storm_every
	if not cosmetic and echo.is_valid():
		echo.call(self)


func _physics_process(delta: float) -> void:
	if wave_art == "flame" or wave_art in ORBS:
		queue_redraw()
	if wave_art == "flame":
		size = _base_size * lerpf(1.0, FLAME_GROW, clampf(_age / maxf(lifetime, 0.01), 0.0, 1.0))
	if cosmetic:
		var step := direction * speed * delta
		if _barrier_along(global_position, global_position + step):
			queue_free()  # The real shot's pop is shown on its own.
			return
		if wave_art in SOLID and _find_hit(global_position, global_position + step):
			queue_free()
			return
		global_position += step
		_age += delta
		if _age >= lifetime or (cosmetic_bounds.has_area() and not cosmetic_bounds.has_point(global_position)):
			queue_free()
		return
	if homing:
		_steer_home(delta)
	if comes_home and _returned and _reached_shooter():
		_stop()
		queue_free()
		return
	if storm_every > 0.0:
		_storm_left -= delta
		if _storm_left <= 0.0:
			_storm_left = storm_every
			_zap()
	# Not on the way back: that would drag them all onto the Mage.
	if void_reach > 0.0 and not (comes_home and _returned):
		_drag(delta)
	if frost_aura > 0.0 and fx:
		_chill_around()
	var from := global_position
	var to := from + direction * speed * delta
	if (heal or stim) and fx:
		fx.ally_along(self, from, to)
	for _i in MAX_HITS_PER_FRAME:
		var enemy := _find_hit_excluding(from, to)
		if not enemy:
			break
		var left := _hit(enemy)
		if _is_barrier(enemy):
			# A boss's barrier stops it whatever it carries, so it pops or
			# bursts just short of it.
			_hit_ids.erase(enemy.get_instance_id())
			_stop()
			queue_free()
			return
		if pierce_left > 0:
			pierce_left -= 1
			damage = roundi(damage * (1.0 + pierce_gain))
			if pierced_mark > 1.0 and fx and is_instance_valid(enemy) and not enemy is BossBody:
				fx.mark(enemy, pierced_mark, pierced_secs, 0.0, 0, shooter)
		elif overkill and left > 0:
			damage = left
		else:
			global_position = from.lerp(to, 0.5)
			_stop()
			queue_free()
			return
	if bounces_left > 0 and edge_bounds.has_area() and not edge_bounds.has_point(to):
		on_wall(to.clamp(edge_bounds.position, edge_bounds.end), _edge_normal(to))
		return
	global_position = to
	_age += delta
	if flak_shards > 0 and _age >= lifetime * flak_at:
		_burst_flak()
		queue_free()
		return
	if _age >= lifetime and returns and not _returned:
		_fly_back()
		return
	if _age >= lifetime or (cosmetic_bounds.has_area() and not cosmetic_bounds.has_point(to)):
		_stop()
		queue_free()


## A piercing shot that already went through the enemy in front of a wall stops
## at the wall, so only enemies it hasn't hit yet count.
func _find_hit(from: Vector2, to: Vector2) -> Node:
	return _find_hit_excluding(from, to)


func _find_hit_excluding(from: Vector2, to: Vector2) -> Node:
	var best: Node = null
	var best_dist := INF
	for result in get_world_2d().direct_space_state.intersect_shape(_sweep(from, to), 64):
		var collider: Node2D = result.collider
		if not (collider.is_in_group("enemies") and collider.has_method("take_damage")):
			continue
		if _hit_ids.has(collider.get_instance_id()):
			continue
		var d := from.distance_squared_to(collider.global_position)
		if d < best_dist:
			best_dist = d
			best = collider
	return best


static func _is_barrier(enemy: Object) -> bool:
	return is_instance_valid(enemy) and enemy is BossBody and enemy.blocks_shots


## Cosmetic copies stop at it too, as the real shot does.
func _barrier_along(from: Vector2, to: Vector2) -> bool:
	for result in get_world_2d().direct_space_state.intersect_shape(_sweep(from, to), 64):
		if _is_barrier(result.collider):
			return true
	return false


func is_close(enemy: Node) -> bool:
	if not is_instance_valid(shooter):
		return false
	var edge: float = enemy.half_extent() if enemy.has_method("half_extent") else 8.0
	return shooter.global_position.distance_to(enemy.global_position) - edge <= close_range


static func is_big(enemy: Node) -> bool:
	return enemy is BossBody or bool(enemy.get("is_elite")) \
		or str(enemy.scene_file_path).ends_with("brute.tscn")


func _hit(enemy: Node) -> int:
	HitContext.push(&"shot", self)
	DamageStats.push(damage_kind())
	if not has_meta("melee"):
		var landed := _land(enemy)
		DamageStats.pop()
		HitContext.pop()
		return landed
	var outer: Node = Enemy.melee_striker
	Enemy.melee_striker = shooter
	var left := _land(enemy)
	Enemy.melee_striker = outer
	DamageStats.pop()
	HitContext.pop()
	return left


## A gun's shot counts as the gun's whatever mods it carries; only a melee blade
## (Wind Cutter) is its Class Mod's.
func damage_kind() -> StringName:
	return DamageStats.CLASS_MOD if has_meta("melee") else super()


func _land(enemy: Node) -> int:
	_hit_ids[enemy.get_instance_id()] = true
	count_hit(enemy)
	var amount := damage
	var first := not _first_done
	_first_done = true
	if first and focus_first > 0.0:
		amount = roundi(amount * (1.0 + focus_first))
	if big_bonus > 0.0 and is_big(enemy):
		amount = roundi(amount * (1.0 + big_bonus))
	if close_bonus > 0.0 and is_close(enemy):
		amount = roundi(amount * (1.0 + close_bonus))
	var left := mini(deal_overkill(enemy, amount, shooter, direction * knockback, global_position,
		from_equipment), damage)
	if fx:
		fx.on_shot_hit(self, enemy)
	if enemy is BossBody:
		# At a barrier it pops once, where it stops.
		if POPS.has(wave_art) and burst_radius > 0.0 and not _is_barrier(enemy):
			if not (comes_home and _popped_on.has(enemy.boss)):
				_popped_on[enemy.boss] = true
				_pop(enemy)
		elif wave_art == "fireball" and not _is_barrier(enemy):
			_struck = enemy
		return 0
	if (void_feed > 0 or frost_burst > 0.0 or feeds_next) and _killed(enemy):
		_on_kill(enemy)
	if mark_secs > 0.0 and fx:
		fx.mark(enemy, mark_mult, mark_secs, mark_spread, mark_drop, shooter)
	if stun_secs > 0.0 and enemy.has_method("apply_slow"):
		enemy.apply_slow(0.02, stun_secs)
	if slow_secs > 0.0 and enemy.has_method("apply_slow"):
		enemy.apply_slow(slow_mult, slow_secs)
	if blast_radius > 0.0:
		_area_damage(global_position, blast_radius, roundi(damage * 0.5), enemy)
		Visuals.blast(get_parent(), global_position, blast_radius)
	if toxin_secs > 0.0 and fx:
		DamageStats.push(DamageStats.CLASS_MOD)
		fx.poison(enemy, maxf(damage * toxin_dps, 1.0), toxin_secs, toxin_spread, shooter, toxin_heals)
		DamageStats.pop()
	if first and focus_pop and burst_radius > 0.0:
		_pop(null, true)  # The mod's pop, not the gun's.
	return left


func _area_damage(at: Vector2, radius: float, amount: int, skip: Node = null) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == skip or not e.has_method("take_damage"):
			continue
		var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_to(at) <= reach:
			BossBody.deal(e, maxi(amount, 1), shooter, Vector2.ZERO, at, from_equipment)
			if feeds_next and not e is BossBody and _killed(e):
				_kills += 1
			if frost_burst > 0.0 and fx and not e is BossBody and _killed(e):
				fx.frost_burst(self, e.global_position)


## For another squad's enemy, as far as we can tell (Enemy.damage_to_kill).
static func _killed(enemy: Node) -> bool:
	if not is_instance_valid(enemy):
		return true
	if enemy.has_method("damage_to_kill"):
		return enemy.damage_to_kill() == 0
	return enemy.has_method("is_dead") and enemy.is_dead()


func _on_kill(enemy: Node) -> void:
	var at: Vector2 = enemy.global_position if is_instance_valid(enemy) else global_position
	_kills += 1
	if frost_burst > 0.0 and fx:
		fx.frost_burst(self, at)
	if void_feed > 0 and fed < void_feed:
		if _base_size == Vector2.ZERO:  # Never added to the tree: tests.
			_base_size = size
			_base_speed = speed
		fed += 1
		speed = maxf(speed * (1.0 - void_feed_slow), _base_speed * VOID_MIN_SPEED)
		size = _base_size * (1.0 + VOID_GROW * fed)


## Bosses are measured to their edge with `boss_edge`: their centre can be far
## out of reach.
func _nearest_enemy(at: Vector2, reach: float, skip := {}, bosses := false, boss_edge := false) -> Node2D:
	var best: Node2D = null
	var best_d := reach * reach
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if skip.has(e.get_instance_id()) or (e is BossBody and not bosses) or not e.has_method("take_damage"):
			continue
		var d := at.distance_squared_to(e.global_position)
		if boss_edge and e is BossBody:
			if _is_barrier(e):
				continue
			var gap := maxf(sqrt(d) - e.half_extent(at - e.global_position), 0.0)
			d = gap * gap
		if d < best_d:
			best_d = d
			best = e
	return best


func _steer_home(delta: float) -> void:
	var target := _nearest_enemy(global_position, HOMING_RANGE, _hit_ids, true)
	if target == null:
		return
	var want := global_position.direction_to(target.global_position)
	var turn := clampf(direction.angle_to(want), -HOMING_TURN * delta, HOMING_TURN * delta)
	direction = direction.rotated(turn)
	rotation = direction.angle()


func _edge_normal(at: Vector2) -> Vector2:
	var n := Vector2.ZERO
	if at.x < edge_bounds.position.x:
		n.x = 1.0
	elif at.x > edge_bounds.end.x:
		n.x = -1.0
	if at.y < edge_bounds.position.y:
		n.y = 1.0
	elif at.y > edge_bounds.end.y:
		n.y = -1.0
	return n.normalized()


func on_wall(at: Vector2, normal: Vector2) -> bool:
	if bounces_left > 0 and normal != Vector2.ZERO:
		bounces_left -= 1
		bounces += 1
		direction = direction.bounce(normal).normalized()
		global_position = at + normal * 2.0
		damage = roundi(damage * (1.0 + bounce_gain))
		lifetime *= BOUNCE_RANGE
		_age = 0.0
		if seek:
			var target := _nearest_enemy(global_position, SEEK_RANGE, _hit_ids, true)
			if target:
				direction = global_position.direction_to(target.global_position)
		rotation = direction.angle()
		return true
	global_position = at - direction * 2.0
	if comes_home and not _returned:
		_fly_back()
		return true
	_stop()
	return false


func _fly_back() -> void:
	_returned = true
	_age = 0.0
	_best_leg = _hit_ids.size()
	_hit_ids.clear()
	if is_instance_valid(shooter):
		direction = global_position.direction_to(shooter.global_position)
	else:
		direction = -direction
	rotation = direction.angle()
	if not comes_home:
		return
	_tethers.clear()
	if vortex_radius > 0.0 and fx:
		# Left out here, not where it ends: that's on top of the Mage.
		fx.add_vortex(global_position, vortex_radius, vortex_secs, void_pull, vortex_crush,
			pop_damage(), shooter)
		vortex_radius = 0.0
	if is_instance_valid(shooter):
		lifetime = global_position.distance_to(shooter.global_position) / maxf(speed, 1.0)
		if fx:
			fx.show_return(self)
	lifetime = maxf(lifetime, 0.2) * HOME_PATIENCE


func _reached_shooter() -> bool:
	if not is_instance_valid(shooter) or shooter.is_dead():
		return false
	var to_go: Vector2 = shooter.global_position - global_position
	if to_go.length() <= HOME_REACH:
		return true
	direction = to_go.normalized()
	rotation = direction.angle()
	return false


func _stop() -> void:
	if not fx:
		return
	if POPS.has(wave_art):
		var tracker := ChallengeTracker.find(self)
		if tracker:
			tracker.orb_finished(shooter, maxi(_hit_ids.size(), _best_leg))
	if scorch_secs > 0.0:
		fx.scorch(self)
	if nail_secs > 0.0:
		fx.add_spike(shooter, global_position, nail_secs, damage)
	if line_secs > 0.0:
		fx.add_hazard(_start, global_position, 6.0, line_secs, maxi(roundi(damage * 0.15), 1), shooter,
			Color(1.0, 0.55, 0.2))
	if burst_radius > 0.0:
		_pop(_struck if is_instance_valid(_struck) else null)
		if bomblets > 0:
			fx.bomblets(global_position, bomblets, maxi(roundi(damage * 0.6), 1), shooter)
	if storm_chain > 0:
		_chain_lightning()
	if vortex_radius > 0.0:
		fx.add_vortex(global_position, vortex_radius, vortex_secs, void_pull, vortex_crush,
			pop_damage(), shooter)
	if feeds_next:
		fx.feed_next(shooter, _kills)


func pop_damage() -> int:
	return roundi(damage * burst_mult * (1.0 + void_feed_pop * fed))


func pop_radius() -> float:
	return burst_radius + void_feed_radius * fed


## `struck` is always caught: a long boss's centre, which _area_damage measures
## from, can be out of reach of its ends.
func _pop(struck: BossBody = null, by_mod := false) -> void:
	var amount := pop_damage()
	var radius := pop_radius()
	DamageStats.push(DamageStats.CLASS_MOD if by_mod or burst_by_mod else damage_kind())
	# A fireball's blast is the shot itself, so what it kills counts as shot.
	if wave_art == "fireball":
		HitContext.push(&"shot", self)
	if struck:
		BossBody.deal(struck, maxi(amount, 1), shooter, Vector2.ZERO, global_position, from_equipment)
	_area_damage(global_position, radius, amount, struck)
	if wave_art == "fireball":
		HitContext.pop()
		ExplosionArt.play_small_sound()
	DamageStats.pop()
	if POPS.has(wave_art):
		ModArt.play(get_parent(), POPS[wave_art], global_position, POP_FRAME)
		if fed > 0:
			Visuals.ring(get_parent(), global_position, radius, VOID_COLOR)
	else:
		Visuals.blast(get_parent(), global_position, radius)


func _zap() -> void:
	var target := _nearest_enemy(global_position, storm_reach, {}, true, true)
	if target == null:
		return
	var at := target.global_position
	HitContext.push(&"shot", self)
	DamageStats.push(DamageStats.CLASS_MOD)
	BossBody.deal(target, maxi(roundi(damage * storm_share), 1), shooter, Vector2.ZERO, at, from_equipment)
	DamageStats.pop()
	HitContext.pop()
	Visuals.line(get_parent(), global_position, at, STORM_COLOR)


func _chain_lightning() -> void:
	var from := global_position
	var struck := {}
	for i in storm_chain:
		var target := _nearest_enemy(from, STORM_CHAIN_REACH, struck, true, true)
		if target == null:
			return
		struck[target.get_instance_id()] = true
		var at := target.global_position
		HitContext.push(&"shot", self)
		DamageStats.push(DamageStats.CLASS_MOD)
		BossBody.deal(target, maxi(roundi(damage * storm_chain_share), 1), shooter, Vector2.ZERO, at,
			from_equipment)
		DamageStats.pop()
		HitContext.pop()
		Visuals.line(get_parent(), from, at, STORM_COLOR)
		from = at


## Another squad's enemies are moved by their own game.
func _drag(_delta: float) -> void:
	_tethers.clear()
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("apply_pull"):
			continue
		var to_me := global_position - e.global_position
		var reach: float = void_reach + (e.half_extent() if e.has_method("half_extent") else 8.0)
		var dist := to_me.length()
		if dist > reach or dist < 1.0:
			continue
		e.apply_pull(to_me / dist * void_pull * minf(dist / 8.0, 1.0))
		_tethers.append(e.global_position)


func _chill_around() -> void:
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("apply_slow"):
			continue
		var id := e.get_instance_id()
		if _chilled_ids.has(id) or _hit_ids.has(id):
			continue
		var reach: float = frost_aura + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if global_position.distance_squared_to(e.global_position) <= reach * reach:
			_chilled_ids[id] = true
			fx.frost_chill(self, e)


func _burst_flak() -> void:
	for i in flak_shards:
		var shard: Node2D = get_script().new()
		var spread := lerpf(-0.9, 0.9, (i + 0.5) / flak_shards)
		shard.direction = direction.rotated(spread)
		shard.damage = maxi(roundi(damage * 0.6 * (1.0 + shard_gain)), 1)
		shard.pierce_left = shard_pierce
		# Shrapnel kills count for Pump Action, but its hits aren't pellets.
		shard.volley = volley
		shard.volley_size = volley_size
		shard.pellet_weight = 0
		shard.speed = speed * 0.8
		shard.lifetime = 0.12
		shard.size = Vector2(3, 2)
		shard.shooter = shooter
		shard.tint = tint
		shard.fx = fx
		shard.is_shard = true
		shard.position = global_position
		get_parent().add_child(shard)
	ModArt.play(get_parent(), "flak_burst", global_position, 0.05)


func _draw() -> void:
	if wave_art == "flame":
		_draw_flame()
		return
	if wave_art in ORBS:
		_draw_orb()
		return
	if wave_art in SOLID:
		var solid := ModArt.frame_at(wave_art, 0.0)
		var tail := minf(speed * _age, SOLID_TRAIL)
		draw_rect(Rect2(-tail - size.x / 2.0, -0.5, tail, 1.0), Color(tint, 0.35))
		draw_texture(solid, Vector2(size.x / 2.0 - solid.get_width(), -floorf(solid.get_height() / 2.0)))
		return
	if ModArt.WAVE_HEIGHTS.has(wave_art):
		var tex := ModArt.frame_at(ModArt.wave_name(wave_art, size.y), _age)
		if tex:
			var k := size.y / tex.get_height()
			var draw_size := tex.get_size() * k
			draw_texture_rect(tex, Rect2(Vector2(size.x / 2.0 - draw_size.x, -draw_size.y / 2.0), draw_size), false)
			return
	if is_shard:
		var shard := ModArt.frame_at("flak_shard", _age + float(get_instance_id() % 7) * 0.03, 0.03)
		if shard:
			draw_texture(shard, -shard.get_size() / 2.0)
			return
	draw_rect(Rect2(-size / 2.0, size), tint)


## Mirrored on every other puff, so the stream doesn't repeat.
func _draw_flame() -> void:
	var f := ModArt.frames("flame")
	if f.is_empty():
		draw_rect(Rect2(-size / 2.0, size), Color(1.0, 0.6, 0.2))
		return
	var k := clampf(_age / maxf(lifetime, 0.01), 0.0, 0.999)
	var tex: Texture2D = f[int(k * f.size())]
	var flip := get_instance_id() % 2 == 0
	var tex_size := tex.get_size()
	draw_texture_rect(tex, Rect2(Vector2(-tex_size.x / 2.0, tex_size.y / 2.0 if flip else -tex_size.y / 2.0),
		Vector2(tex_size.x, -tex_size.y if flip else tex_size.y)), false)


## Kept upright: the node turns along the flight, the art shouldn't.
func _draw_orb() -> void:
	for p in _tethers:
		var to := to_local(p)
		draw_line(Vector2.ZERO, to, Color(VOID_COLOR, 0.45), 1.0)
		draw_circle(to, 1.5, Color(VOID_COLOR, 0.7))
	var trail: Color = {"fireball": FIRE_TRAIL_COLOR, "echo_orb": ECHO_TRAIL_COLOR}.get(
		wave_art, ORB_TRAIL_COLOR)
	for i in range(ORB_TRAIL, 0, -1):
		var back := float(i) * ORB_TRAIL_GAP
		if back > speed * _age:
			continue
		var a := 0.45 * (1.0 - float(i) / (ORB_TRAIL + 1))
		draw_circle(Vector2(-back, 0.0), maxf(2.5 - i * 0.5, 1.0), Color(trail, a))
	if fed > 0:
		# The art stays at its own size: pixel art doesn't scale by fractions.
		draw_circle(Vector2.ZERO, size.x * 0.75, Color(VOID_COLOR, 0.35))
	var tex := ModArt.frame_at(wave_art, _age, ORB_FRAME)
	if tex == null:
		draw_circle(Vector2.ZERO, size.x / 2.0, trail)
		return
	draw_set_transform(Vector2.ZERO, -rotation)
	draw_texture(tex, (-tex.get_size() / 2.0).round())
	draw_set_transform(Vector2.ZERO, 0.0)
