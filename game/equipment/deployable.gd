class_name Deployable
extends Node2D
## Base for everything equipment puts into the world (game/equipment/equipment.gd).
## It belongs to the player who used it (credited with any kills), lasts
## `duration` seconds (0 = until it removes itself) and is cleared when the
## wave ends (arena_game.gd frees the "deployables" group).
##
## Subclasses override _tick(delta) instead of _physics_process.
##
## Squads game: everything our players' equipment puts down also shows up in
## the other squads' games, as a `ghost` (game/net/equipment_share.gd).
## A ghost is the same script, drawn the same way, but it does nothing there
## (no shots, no damage, no effect on its owner): it only follows what the
## real one does (ghost_report) and is removed when the real one goes. One
## works there too: a Healing Bubble heals that game's players. Subclasses
## override _ghost_tick
## (animate), ghost_state (the one number their look depends on: a turret's
## aim, a decoy's lives...) and ghost_setup / apply_ghost_setup (what a
## ghost needs to know from the start: an air strike's targets).

const Blast := preload("res://game/equipment/blast.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const NetFollow := preload("res://game/net/net_follow.gd")
## A ghost that hasn't been told the real one has gone goes by itself this
## long (seconds) after the real one's time would have run out.
const GHOST_SLACK := 2.0

## Which equipment this is (an id from Equipment.LIST).
var kind := ""
## The player who used it. Their kills, their colour.
var owner_player: Node
## The item's numbers in the owner's hands (Equipment.stats()).
var stats := {}
## Seconds it lasts; 0 = until it removes itself.
var duration := 0.0

## Squads game: another squad's, shown in our game (see the top).
var ghost := false
## A ghost's owner's colour (it has no owner_player here).
var ghost_color := Color.WHITE
## A ghost: the latest ghost_state() from the owner's game.
var ghost_value := 0.0
## Deployable.explode calls this with (centre, radius) for each blast, so
## the other squads' games can show it too (EquipmentShare). Unset: no-one.
var on_blast: Callable

var _age := 0.0
## A ghost: where the real one is (eased between reports), and the easing.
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


# --- Ghosts (Squads games) ------------------------------------------------------

## Makes this another squad's ghost, before it's added to the world: at
## `at` (ours), `age` seconds into its `full_duration`, in its owner's
## colour, with ghost_state() `value`.
func start_ghost(at: Vector2, full_duration: float, start_age: float, color: Color,
		value: float) -> void:
	ghost = true
	ghost_color = color
	ghost_value = value
	duration = full_duration
	_age = start_age
	position = at
	_ghost_at = at


## A ghost: the owner's game says the real one is at `at` (ours), with
## ghost_state() `value`.
func ghost_report(at: Vector2, value: float) -> void:
	if _ghost_follow == null:
		_ghost_follow = NetFollow.new()
	if _ghost_follow.report(at):
		_ghost_at = at
	ghost_value = value


## A ghost moved (eased towards the last report) to `at`.
func _ghost_moved(at: Vector2) -> void:
	global_position = at


## A ghost's frame: animate (never hurt, heal or shoot anything). Most
## things only need redrawing.
func _ghost_tick(_delta: float) -> void:
	queue_redraw()


## Where its ghosts should be (the real one's world position).
func ghost_position() -> Vector2:
	return global_position


## The one number its look depends on, sent to its ghosts as it changes
## (they read it as ghost_value).
func ghost_state() -> float:
	return 0.0


## What its ghosts need to know from the start that isn't in its stats.
## Vector2 and PackedVector2Array values are world positions (converted
## between games' coordinates on the way).
func ghost_setup() -> Dictionary:
	return {}


## A ghost, just added to the world: ghost_setup() from the real one.
func apply_ghost_setup(_setup: Dictionary) -> void:
	pass


## Seconds since it was put down.
func age() -> float:
	return _age


## Gives it `seconds` more to last (never more than its full duration).
func add_time(seconds: float) -> void:
	_age = maxf(_age - seconds, 0.0)


## Its owner can pack it away again by using their equipment beside it, if
## its stats say so ("pickup" > 0: the share of its unused time refunded).
## Only things with a duration (see Player._pack_up_deployable).
const PICKUP_REACH := 20.0


func can_pick_up() -> bool:
	return stats.get("pickup", 0.0) > 0.0 and duration > 0.0 and not is_queued_for_deletion()


## Packs it away: removes it and returns the share of a full cooldown to
## refund (its unused time x "pickup").
func pick_up() -> float:
	var refund := time_left_fraction() * float(stats.get("pickup", 0.0))
	expire()
	return refund


## True when its owner stands close enough to pack it away.
func owner_can_pack_up() -> bool:
	return can_pick_up() and is_instance_valid(owner_player) \
		and owner_player.global_position.distance_to(global_position) <= PICKUP_REACH


## Removes it now (time's up, it was used up, or it was replaced).
func expire() -> void:
	if is_queued_for_deletion():
		return
	queue_free()


## 1 when just placed, falling to 0 as it runs out (1 for ever if it has no
## duration).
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


## The owner, if they still exist (for kill credit), else null.
func credit() -> Node:
	return owner_player if is_instance_valid(owner_player) else null


## Living enemies whose bodies reach within `radius` of `center`.
func enemies_within(center: Vector2, radius: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.has_method("take_damage") or enemy.is_dead():
			continue
		if center.distance_to(enemy.global_position) - half_extent(enemy) <= radius:
			found.append(enemy)
	return found


## Hurts every enemy within `radius` of `center` (world position), shoving
## them outwards by `knockback` pixels, and shows the explosion.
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


## Roughly half an enemy's size (its collision rectangle, scaled for elites).
static func half_extent(enemy: Node2D, towards := Vector2.ZERO) -> float:
	if enemy is BossBody:  # Its shape is built at run time, not a CollisionShape2D child.
		return enemy.half_extent(towards)
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node and shape_node.shape is RectangleShape2D:
		var size: Vector2 = (shape_node.shape as RectangleShape2D).size * enemy.scale.abs()
		return (size.x + size.y) / 4.0
	return 12.0


## Draws `texture` centred on `at` (whole-pixel corner, so odd sizes stay
## crisp). The equipment art is in assets/weapons/equipment/.
func draw_centered(texture: Texture2D, at := Vector2.ZERO, tint := Color.WHITE) -> void:
	draw_texture(texture, at - (texture.get_size() / 2.0).floor(), tint)


## While its owner could pack it away: a blinking dashed ring round it.
func draw_pack_up_hint() -> void:
	if not owner_can_pack_up():
		return
	if fmod(_age, 0.6) < 0.3:
		return
	var segments := 8
	for i in segments:
		var a := TAU * i / segments
		draw_arc(Vector2.ZERO, PICKUP_REACH - 4.0, a, a + TAU / segments / 2.0, 6, Color.WHITE, 1.0)


## A thin ring that empties clockwise as the time runs out.
func draw_time_ring(radius: float, color: Color, width := 2.0) -> void:
	if duration <= 0.0:
		return
	var left := time_left_fraction()
	var back := color
	back.a *= 0.25
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, back, width)
	draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * left, 48, color, width)
