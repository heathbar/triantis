class_name Enemy
extends CharacterBody2D

signal died(killer: Node, at: Vector2)
signal hurt(source: Node)

const STOP_DISTANCE = 9.0
## A knockback of N pixels starts at N * KNOCKBACK_DECAY px/s and decays
## exponentially, so it covers about N pixels.
const KNOCKBACK_DECAY := 12.0
const ELITE_COLOR := Color(0.55, 0.0, 0.2)
const ELITE_DAMAGE := 2
const EliteCrown := preload("res://game/enemies/elite_crown.gd")
const SleepMoon := preload("res://game/enemies/sleep_moon.gd")
const IceBlock := preload("res://game/enemies/ice_block.gd")
const InvisibilityCloak := preload("res://game/equipment/invisibility_cloak.gd")
const SLOW_TINT := Color(0.55, 0.8, 1.0)
## Not stuck while it's within STUCK_NEAR of what it's after: pressing on a
## player is the point.
const STUCK_SAMPLE := 0.25
const STUCK_PROGRESS := 0.3
const UNSTICK_TIME := 1.5
const STUCK_NEAR := 40.0
const STUCK_COUNT_MAX := 20
const NO_REMOTE_KILLER := Vector2i(-1, -1)
const OUR_SQUAD := -1
const NetFollow := preload("res://game/net/net_follow.gd")
const STATUS_SLOWED := 1
const STATUS_FROZEN := 2
const STATUS_ASLEEP := 4
## The Freeze Ray reapplies itself every frame, so a slow is passed on again only
## once it would last this much longer, or when it's stronger.
const FORWARD_EVERY := 0.15
## A report sent before our hit got there mustn't raise its health back: about a
## round trip online, with room to spare.
const MIRROR_HOLD := 0.6
const HIT_FLASH_SHADER := preload("res://game/enemies/hit_flash.gdshader")
const HIT_FLASH_COLOR := Color(1, 0, 0)
const HIT_FLASH_HOLD := 0.1
const HIT_FLASH_FADE := 0.2
const HIT_FLASH_STRENGTH := 0.8

## SOFT costs far less than SOLID in a big wave, and lets crowds flow through
## doors instead of jamming.
enum Crowding { SOLID, SOFT, OFF }
## Pressing crowds settle about a tenth overlapped; stronger squeezes them less.
const CROWD_PUSH := 240.0
## At least the widest two enemies' half sizes added together (brutes are 39 x
## 35), or pairs in cells that don't touch would be missed.
const CROWD_CELL := 40.0
const CROWD_KEY_X := 65536
const CROWD_NEIGHBOURS := [0, CROWD_KEY_X, 1 - CROWD_KEY_X, 1, CROWD_KEY_X + 1]

@export var max_health := 10
@export var speed := 30.0
@export var points_value := 10
@export var resource_drops := 1
@export_range(0.0, 1.0, 0.05) var drop_chance := 1.0
@export var mass := 1.0
@export var contact_damage := 1
@export var elite_color := ELITE_COLOR

var health := 0
var health_scale := 1.0
var is_elite := false

var move_bounds := Rect2()
var net_id := -1
var net_kind := 0
var remote_killer := NO_REMOTE_KILLER
## Slots rather than nodes, because lane-mates' players only exist in their own
## games.
var _damage_from := {}
## A mirror is a copy of another squad's enemy that's near our map. It doesn't
## move on its own, and hits on it go to forward_hit instead of being applied
## here. Set before it enters the tree.
var is_mirror := false
var forward_hit := Callable()
var forward_status := Callable()
var forward_shove := Callable()
var _mirror_status := 0
var _forwarded := {}
var _status_clock := 0.0
## At 0 we take a mirror for dead: it leaves "enemies" so shots (overkill ones
## especially) fly on past it while the news of its death is on its way.
var _mirror_needed := -1
var _mirror_hold := 0.0
var _follow: NetFollow
var _knockback_velocity := Vector2.ZERO
var _slow_mult := 1.0
var _chill_mult := 1.0
var _slow_left := 0.0
var _sleep_left := 0.0
var _moon: Node2D
var _ice: Node2D
var _pull := Vector2.ZERO
var _base_color := Color.WHITE
## Kept apart from knockback and pulls, so sprites face where it's going rather
## than where a hit shoved it.
var walk_velocity := Vector2.ZERO
var _facing_last_x := NAN
var objective_roll := randf()
var steering := Callable()
var confine := Callable()
var target_picker := Callable()
var unstick_left := 0.0
var stuck_count := 0
var unstick_waypoint := Vector2.INF
var unstick_planned := -1000
var _stuck_from := Vector2.INF
var _stuck_clock := 0.0
var _stuck_want := 0.0
var damage_taken_multiplier := 1.0
## Empty for another squad's mark: nobody here gets its extra.
var damage_taken_by := {}
var _last_seen := Vector2.INF
var lost_track := false
var _lost_marker: Node2D
var _flash_material: ShaderMaterial
var _flash_tween: Tween
var _shape_node: CollisionShape2D
var _shape_looked_up := false

## Put back after each use, so it nests.
static var melee_striker: Node = null

const FrameGroups := preload("res://game/core/frame_groups.gd")
static var _chase_frame := -1
static var _chase_list: Array = []
static var crowding := Crowding.SOFT
static var _crowd_frame := -1


func _ready() -> void:
	# Top-down: no floors. In the default (platformer) mode an enemy pushed
	# from below thinks it's standing on that player and rides along with them.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	add_to_group("enemies")
	var rect := get_node_or_null("ColorRect") as ColorRect
	if rect:
		_base_color = rect.color
	# Every enemy's _ready sets its look before calling this, so the shadow fits
	# it. Preloaded inline: the subclasses have their own ActTheme constant.
	preload("res://game/visuals/act_theme.gd").add_contact_shadow(self)
	if is_mirror:
		collision_mask = 0  # Moved by its owner's updates, never by physics.
	else:
		collision_mask |= PhysicsLayers.BARRICADES | PhysicsLayers.ENEMY_SOLIDS
		apply_crowding()
		if randf() >= drop_chance:
			resource_drops = 0


static func set_crowding(mode: Crowding, tree: SceneTree) -> void:
	crowding = mode
	for enemy in tree.get_nodes_in_group(&"enemies"):
		if enemy is Enemy:
			enemy.apply_crowding()


func apply_crowding() -> void:
	if is_mirror:
		return
	if crowding == Crowding.SOLID:
		collision_mask |= PhysicsLayers.ENEMIES
	else:
		collision_mask &= ~PhysicsLayers.ENEMIES


func apply_modifiers(health_multiplier: float, speed_multiplier: float) -> void:
	max_health = maxi(roundi(max_health * health_multiplier), 1)
	health_scale = health_multiplier
	speed *= speed_multiplier


func make_elite(scaling: PlayerScaling) -> void:
	is_elite = true
	# Lighter in an act whose art would turn black under it. Before the
	# subclasses use it: they tint their sprites after this.
	elite_color = preload("res://game/visuals/act_theme.gd").elite_tint(elite_color)
	if contact_damage > 0:  # Some only hurt with their attack.
		contact_damage = maxi(contact_damage, ELITE_DAMAGE)
	add_child(EliteCrown.new())
	max_health = maxi(roundi(max_health * scaling.elite_health_multiplier), 1)
	speed *= scaling.elite_speed_multiplier
	points_value *= scaling.elite_reward_multiplier
	resource_drops *= scaling.elite_reward_multiplier
	scale *= scaling.elite_size_multiplier
	mass *= scaling.elite_size_multiplier
	var rect := get_node_or_null("ColorRect") as ColorRect
	if rect:
		rect.color = elite_color


func base_color() -> Color:
	return _base_color


func is_dead() -> bool:
	return health <= 0


func take_damage(amount: int, source: Node = null, knockback := Vector2.ZERO) -> void:
	if is_mirror:
		# Credit what the hit is worth here; the owner's copy gets no source.
		_credit_damage(source, amount if _mirror_needed < 0 else mini(amount, _mirror_needed))
		forward_hit.call(amount, source, knockback)
		flash_hit()  # Its owner's copy decides if it dies.
		if _mirror_needed > 0:
			_mirror_needed = maxi(_mirror_needed - amount, 0)
			_mirror_hold = MIRROR_HOLD
			if _mirror_needed == 0:
				remove_from_group("enemies")
				var tracker := ChallengeTracker.find(self)
				if tracker:
					tracker.mirror_killed(source, self)
		return
	if is_dead():
		return
	apply_knockback(knockback)
	var base := amount
	if damage_taken_multiplier != 1.0:
		amount = maxi(roundi(amount * damage_taken_multiplier), 1)
	# The hit's own damage goes to its dealer; what a mark or shred added
	# on top, to whose Class Mod that is.
	var dealt := mini(amount, health)
	var extra := clampi(dealt - base, 0, dealt)
	_credit_damage(source, dealt - extra)
	var dealer := _dealer(source)
	_count_damage(dealer, dealt - extra)
	if extra > 0:
		DamageStats.credit_bonus(damage_taken_by, extra)
		var bonus := DamageStats.split_bonus(damage_taken_by, extra)
		for player: Node in bonus:
			_count_damage(_dealer(player), bonus[player])
		if bonus.is_empty():
			_count_damage(dealer, extra)
	health = maxi(health - amount, 0)
	hurt.emit(source)
	if is_dead():
		_die(source)
	else:
		flash_hit()


static func _credit_damage(source: Node, amount: int) -> void:
	DamageStats.credit(source, amount)


func _dealer(source: Node) -> Vector2i:
	if is_instance_valid(source) and source is Player:
		return Vector2i(OUR_SQUAD, source.player_index)
	return remote_killer


func _count_damage(dealer: Vector2i, amount: float) -> void:
	_damage_from[dealer] = float(_damage_from.get(dealer, 0.0)) + amount


## Damage no player dealt stays in the total, so tapping an enemy that a boss
## then crushes isn't worth all of its points.
func point_shares() -> Dictionary:
	var total := 0.0
	for dealer: Vector2i in _damage_from:
		total += _damage_from[dealer]
	var shares := {}
	if total <= 0.0 or points_value <= 0:
		return shares
	for dealer: Vector2i in _damage_from:
		if dealer.y >= 0 and _damage_from[dealer] > 0.0:
			shares[dealer] = points_value * float(_damage_from[dealer]) / total
	return shares


## A shader, so the flash stacks with the slow tint (modulate) and elite or
## wind-up colours (self_modulate).
func flash_hit() -> void:
	# A Plague Bubble's whole crowd would blink red for as long as it lasts.
	if not is_inside_tree() or HitContext.kind() == &"plague":
		return
	if _flash_material == null:
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = HIT_FLASH_SHADER
		_flash_material.set_shader_parameter("flash_color", HIT_FLASH_COLOR)
	# Checked every hit: some types add sprites after spawning.
	for item in _flash_targets():
		if item.material == null:
			item.material = _flash_material
	if _flash_tween:
		_flash_tween.kill()
	_set_flash(HIT_FLASH_STRENGTH)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(HIT_FLASH_HOLD)
	_flash_tween.tween_method(_set_flash, HIT_FLASH_STRENGTH, 0.0, HIT_FLASH_FADE)


func _set_flash(amount: float) -> void:
	_flash_material.set_shader_parameter("flash_amount", amount)


func _flash_targets() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D or child is ColorRect:
			out.append(child)
	return out


func _die(source: Node) -> void:
	health = 0
	# Leave the group right away so players stop taking contact damage
	# from it this frame, then disappear.
	remove_from_group("enemies")
	_on_death(source)
	died.emit(source, global_position)
	queue_free()


func _on_death(_killer: Node) -> void:
	pass


func mirror_died(_at: Vector2) -> void:
	pass


func net_state() -> int:
	return 0


func mirror_state(_state: int) -> void:
	pass


func damage_to_kill() -> int:
	if is_mirror:
		return _mirror_needed
	if is_dead():
		return 0
	return ceili(health / maxf(damage_taken_multiplier, 0.01))


func mirror_health(needed: int) -> void:
	if _mirror_hold > 0.0 and _mirror_needed >= 0:
		needed = mini(needed, _mirror_needed)
	_mirror_needed = needed
	# We took it for dead but it isn't (a hit was weaker there than we thought).
	if needed > 0 and _mirror_hold <= 0.0 and not is_in_group("enemies") \
			and not is_queued_for_deletion():
		add_to_group("enemies")


func take_remote_damage(amount: int, squad: int, slot: int,
		knockback := Vector2.ZERO) -> void:
	remote_killer = Vector2i(squad, slot)
	take_damage(amount, null, knockback)
	if not is_dead():
		remote_killer = NO_REMOTE_KILLER


func apply_knockback(knockback: Vector2) -> void:
	if knockback == Vector2.ZERO:
		return
	if is_mirror:
		# Only for a shove outside a hit: a hit's knockback already went with
		# the hit.
		if forward_shove.is_valid():
			forward_shove.call(knockback)
		return
	_knockback_velocity += knockback / maxf(mass, 0.01) * KNOCKBACK_DECAY


func apply_slow(mult: float, seconds: float) -> void:
	if is_dead():
		return
	if is_mirror:
		_forward("slow", mult, seconds)
	_chill_mult = mult if _slow_left <= 0.0 else minf(_chill_mult, mult)
	_slow_left = maxf(_slow_left, seconds)
	_refresh_slow()


## As apply_slow(), for a slow that's put on again and again (a pool, a
## stream of shots): it leaves a stronger one alone, or whoever was frozen or
## stunned in there would never come round.
func keep_slowed(mult: float, seconds: float) -> void:
	if _slow_left <= 0.0 or mult <= _chill_mult:
		apply_slow(mult, seconds)


func apply_sleep(seconds: float) -> void:
	if is_dead():
		return
	if is_mirror:
		_forward("sleep", 0.0, seconds)
	_sleep_left = maxf(_sleep_left, seconds)
	_refresh_slow()


func _forward(kind: String, mult: float, seconds: float) -> void:
	if not forward_status.is_valid():
		return
	var until := _status_clock + seconds
	var last: Array = _forwarded.get(kind, [])
	if not last.is_empty() and _status_clock < float(last[1]):
		if mult >= float(last[0]) and until < float(last[1]) + FORWARD_EVERY:
			return
		mult = minf(mult, float(last[0]))
		until = maxf(until, float(last[1]))
	_forwarded[kind] = [mult, until]
	forward_status.call(kind, mult, seconds)


func net_status() -> int:
	var status := 0
	if _slow_left > 0.0:
		status |= STATUS_FROZEN if _chill_mult <= 0.0 else STATUS_SLOWED
	if _sleep_left > 0.0:
		status |= STATUS_ASLEEP
	return status


func mirror_status(status: int) -> void:
	if status != _mirror_status:
		_mirror_status = status
		_refresh_slow()


func is_frozen() -> bool:
	return (_slow_left > 0.0 and _chill_mult <= 0.0) or _mirror_status & STATUS_FROZEN != 0


func is_asleep() -> bool:
	return _sleep_left > 0.0 or _mirror_status & STATUS_ASLEEP != 0


func anim_delta(delta: float) -> float:
	return 0.0 if is_frozen() else delta


func _refresh_slow() -> void:
	var frozen := is_frozen()
	var asleep := is_asleep()
	var chilled := _slow_left > 0.0 or _mirror_status & STATUS_SLOWED != 0
	_slow_mult = 0.0 if asleep or frozen else (_chill_mult if _slow_left > 0.0 else 1.0)
	_set_tint(SLOW_TINT if chilled and not frozen else Color.WHITE)
	if frozen and _ice == null:
		_ice = IceBlock.new()
		add_child(_ice)
	elif not frozen and _ice != null:
		_ice.queue_free()
		_ice = null
	if asleep and _moon == null:
		_moon = SleepMoon.new()
		add_child(_moon)
	elif not asleep and _moon != null:
		_moon.queue_free()
		_moon = null


func _set_tint(tint: Color) -> void:
	modulate = Color(tint, modulate.a)


func apply_pull(pull: Vector2) -> void:
	if not is_mirror:
		_pull += pull


func _update_slow(delta: float) -> void:
	if _slow_left <= 0.0 and _sleep_left <= 0.0:
		return
	var changed := false
	if _slow_left > 0.0:
		_slow_left -= delta
		changed = _slow_left <= 0.0
	if _sleep_left > 0.0:
		_sleep_left -= delta
		changed = changed or _sleep_left <= 0.0
	if changed:
		_refresh_slow()


func mirror_report(pos: Vector2) -> void:
	if _follow == null:
		_follow = NetFollow.new()
	if _follow.report(pos):
		position = pos


func _physics_process(delta: float) -> void:
	if is_mirror:
		_mirror_hold = maxf(_mirror_hold - delta, 0.0)
		_status_clock += delta
		_update_slow(delta)
		if _follow:
			global_position = _follow.step(global_position, delta)
		return

	if crowding == Crowding.SOFT:
		_ease_crowd_apart()
	_update_slow(delta)
	var target := _pick_target()
	walk_velocity = _desired_velocity(target, delta)
	lost_track = target == null and _last_seen != Vector2.INF
	if target != null:
		var is_player := target.is_in_group(&"players") or target.is_in_group(&"remote_players")
		_last_seen = target.global_position if is_player else Vector2.INF
	elif _last_seen != Vector2.INF and walk_velocity == Vector2.ZERO:
		target = _lost_target()
		walk_velocity = _walk_to(target)
	velocity = walk_velocity

	velocity += _knockback_velocity + _pull
	_pull = Vector2.ZERO
	_knockback_velocity *= exp(-KNOCKBACK_DECAY * delta)
	if _knockback_velocity.length_squared() < 1.0:
		_knockback_velocity = Vector2.ZERO

	var from := global_position
	move_and_slide()
	_stay_in_bounds()
	if confine.is_valid():
		confine.call(self, from)
	if steering.is_valid():
		_track_stuck(target, delta)
	_after_move(delta)


## The first enemy to move each physics frame does this for all of them, before
## any has moved. It goes through apply_pull, so walls and the like still stop
## them.
func _ease_crowd_apart() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _crowd_frame:
		return
	_crowd_frame = frame
	var crowd: Array[Enemy] = []
	var pos := PackedVector2Array()
	var size := PackedFloat32Array()
	var give := PackedFloat32Array()
	var grid := {}
	for node in _group(&"enemies"):
		if not is_instance_valid(node) or not node is Enemy:
			continue  # The physics keeps enemies out of bosses and nests.
		var enemy: Enemy = node
		var i := crowd.size()
		crowd.append(enemy)
		var at := enemy.global_position
		pos.append(at)
		size.append(enemy.half_extent())
		give.append(0.0 if enemy.is_mirror else 1.0 / maxf(enemy.mass, 0.01))
		var key := floori(at.x / CROWD_CELL) * CROWD_KEY_X + floori(at.y / CROWD_CELL)
		var cell: Variant = grid.get(key)
		if cell == null:
			grid[key] = [i]
		else:
			cell.append(i)
	var push := PackedVector2Array()
	push.resize(crowd.size())
	for key: int in grid:
		var cell: Array = grid[key]
		for side in CROWD_NEIGHBOURS.size():
			var others: Variant = cell if side == 0 else grid.get(key + CROWD_NEIGHBOURS[side])
			if others == null:
				continue
			for a in cell.size():
				var i: int = cell[a]
				var at := pos[i]
				# Within its own cell, only the ones after it, so each pair
				# comes up once.
				for b in range(a + 1 if side == 0 else 0, others.size()):
					var j: int = others[b]
					var apart := pos[j] - at
					var touch := size[i] + size[j]
					var d2 := apart.length_squared()
					var share := give[i] + give[j]
					if d2 >= touch * touch or share == 0.0:
						continue
					var dist := sqrt(d2)
					# Right on top of each other: any way apart will do, as long
					# as it isn't the same way for every pair.
					var away := apart / dist if dist > 0.01 else Vector2.from_angle(i * 2.39996)
					var amount := (touch - dist) / touch * 2.0 / share
					push[i] -= away * (amount * give[i])
					push[j] += away * (amount * give[j])
	for i in crowd.size():
		if push[i] != Vector2.ZERO:
			crowd[i].apply_pull(push[i] * CROWD_PUSH)


func _track_stuck(target: Node2D, delta: float) -> void:
	unstick_left = maxf(unstick_left - delta, 0.0)
	if _stuck_from == Vector2.INF:
		_stuck_from = global_position
	_stuck_want += walk_velocity.length() * delta
	_stuck_clock += delta
	if _stuck_clock < STUCK_SAMPLE:
		return
	var near := target != null \
		and global_position.distance_squared_to(target.global_position) < STUCK_NEAR * STUCK_NEAR
	if not near and _stuck_want > 2.0 \
			and global_position.distance_to(_stuck_from) < _stuck_want * STUCK_PROGRESS:
		unstick_left = UNSTICK_TIME
		stuck_count = mini(stuck_count + 1, STUCK_COUNT_MAX)
	elif unstick_left <= 0.0:
		stuck_count = 0
	_stuck_from = global_position
	_stuck_clock = 0.0
	_stuck_want = 0.0


func _desired_velocity(target: Node2D, _delta: float) -> Vector2:
	return _walk_to(target)


func _walk_to(target: Node2D) -> Vector2:
	if target == null:
		return Vector2.ZERO
	if global_position.distance_to(target.global_position) <= STOP_DISTANCE:
		return Vector2.ZERO
	var dir := global_position.direction_to(target.global_position)
	if steering.is_valid():
		dir = steering.call(self, target)
	return dir * speed * _slow_mult


func _lost_target() -> Node2D:
	if global_position.distance_to(_last_seen) <= STOP_DISTANCE:
		_last_seen = Vector2.INF
		return null
	if _lost_marker == null:
		_lost_marker = Node2D.new()
		_lost_marker.top_level = true
		add_child(_lost_marker)
	_lost_marker.global_position = _last_seen
	return _lost_marker


## Goes by its walk, so knockback and pulls don't turn it around. Mirrors have no
## walk of their own, so they go by how they moved since the last call: call it
## once a frame.
func facing_x() -> float:
	var dx := walk_velocity.x
	if is_mirror:
		dx = 0.0 if is_nan(_facing_last_x) else global_position.x - _facing_last_x
		_facing_last_x = global_position.x
	return signf(dx) if absf(dx) > 0.1 else 0.0


func _after_move(_delta: float) -> void:
	pass


func _collision_shape() -> CollisionShape2D:
	if not _shape_looked_up:
		_shape_node = get_node_or_null("CollisionShape2D") as CollisionShape2D
		_shape_looked_up = true
	return _shape_node


func half_extent() -> float:
	var shape_node := _collision_shape()
	if shape_node and shape_node.shape is RectangleShape2D:
		var size: Vector2 = (shape_node.shape as RectangleShape2D).size * scale.abs()
		return (size.x + size.y) / 4.0
	return 12.0


func _stay_in_bounds() -> void:
	if not move_bounds.has_area():
		return
	var half := Vector2.ZERO
	var shape_node := _collision_shape()
	if shape_node and shape_node.shape is RectangleShape2D:
		half = (shape_node.shape as RectangleShape2D).size / 2.0 * scale.abs()
	global_position = global_position.clamp(move_bounds.position + half, move_bounds.end - half)


func _pick_target() -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	for decoy in _group(&"decoys"):
		if is_instance_valid(decoy) and decoy.lures(global_position):
			var d := global_position.distance_squared_to(decoy.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = decoy
	if nearest:
		return nearest
	if target_picker.is_valid():
		return target_picker.call(self)
	var goal := _objective_target()
	return goal if goal else _nearest_player()


func _objective_target() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for thing in _group(&"objective_targets"):
		if is_instance_valid(thing) and thing.lures(self):
			var d := global_position.distance_squared_to(thing.global_position)
			if d < best_dist:
				best_dist = d
				best = thing
	return best


func nearest_player_distance() -> float:
	var player := _nearest_player()
	return global_position.distance_to(player.global_position) if player else INF


func _nearest_player() -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	var here := global_position
	for player in _chase_targets():
		if not is_instance_valid(player):
			continue
		var d := here.distance_squared_to(player.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = player
	return nearest


func _chase_targets() -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _chase_frame:
		_chase_frame = frame
		_chase_list = _group(&"players") + _group(&"remote_players")
		var ghosts := _group(&"cloak_ghosts")
		if not ghosts.is_empty() or not _group(&"cloaked").is_empty():
			_chase_list = _chase_list.filter(func(p: Variant) -> bool:
				return is_instance_valid(p) and not InvisibilityCloak.hides(p, ghosts))
	return _chase_list


## A node that left the group this frame may still be listed, and one freed with
## free() may be invalid: callers check. Untyped, so a freed node can be looped
## over.
func _group(group: StringName) -> Array:
	return FrameGroups.nodes(get_tree(), group)
