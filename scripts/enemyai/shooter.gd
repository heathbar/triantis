extends Enemy
## Shooter: keeps its distance and fires slow bullets
## (scripts/enemyai/enemy_bullet.gd) at its target. It walks in until it's
## within FIRE_RANGE with a clear line (no wall, fence or solid structure in
## the way), backs off if a player gets closer than KEEP_AWAY, and otherwise
## stands its ground. Before each shot it stops and blinks for WINDUP seconds,
## then fires at where its target is (an elite fires a fan of ELITE_SHOTS,
## ELITE_FAN degrees apart); RELOAD seconds later it can fire again.
## Frozen, it doesn't shoot; slowed, its timers run slower too. Touching it
## still hurts (contact_damage).
##
## Dodging: when a player aims at it (their aim line passes within DODGE_WIDTH
## of its centre, up to DODGE_RANGE ahead of them, no wall between) for
## REACTION seconds, it dashes DASH_DISTANCE sideways, off the line, over
## DASH_TIME, much like a Dash Pack: mid-dash shots and swings pass through it,
## nothing hurts it and it passes through players and enemies, leaving a
## streak. It has DASH_CHARGES dashes (at least DASH_GAP apart); DASH_RECHARGE
## seconds after its last dash they're all back. Other squads' players count
## by the way they face. A wind-up waits out the dash, then fires. Frozen or
## asleep, it can't dodge.
##
## Art (meadow, the default): a scarecrow standing in its thistles, swaying
## (shooter-1a..c), that hops along on its pole (shooter-walk-1) while it
## moves, and fires thistle darts (shooter-dart-1a/b, see enemy_bullet.gd).
## Other themes: their ActTheme.ENEMY_LOOKS "shooter" art (a still image or
## frames), firing glowing yellow orbs (shooter-orb-1..6). Art faces right
## and is mirrored to face its aim. The scene's ColorRect is only a fallback.

const ActTheme := preload("res://scripts/act_theme.gd")
const EnemyBullet := preload("res://scripts/enemyai/enemy_bullet.gd")

## Fires at targets this close (pixels, centre to centre).
const FIRE_RANGE := 170.0
## Backs away from targets closer than this.
const KEEP_AWAY := 90.0
## Seconds of warning (standing still, blinking) before each shot.
const WINDUP := 0.3
## Seconds between shots (plus up to RELOAD_JITTER at random, so a crowd of
## them doesn't fire in step).
const RELOAD := 2.0
const RELOAD_JITTER := 0.5
## Seconds after spawning before its first shot can start.
const FIRST_SHOT := 1.2
const BULLET_SPEED := 130.0
## Bullets start this far out from its centre, towards the target.
const MUZZLE := 10.0
## Elites fire a fan of ELITE_SHOTS bullets, this many degrees apart.
const ELITE_SHOTS := 3
const ELITE_FAN := 15.0
const BLINK_COLOR := Color(1.0, 0.95, 0.7)
const LINE_BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES | PhysicsLayers.BARRICADES
## Aim directions sent to mirrors (net_state has 5 bits for it).
const AIM_STEPS := 32
## The default (meadow) scarecrow: standing frames (played a, b, c, b...),
## hopping on its pole, and its darts.
const STAND_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/shooter-1a.png"),
	preload("res://assets/meadow/enemies/shooter-1b.png"),
	preload("res://assets/meadow/enemies/shooter-1c.png"),
	preload("res://assets/meadow/enemies/shooter-1b.png"),
]
const WALK_LOOK := preload("res://assets/meadow/enemies/shooter-walk-1.png")
const DART_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/shooter-dart-1a.png"),
	preload("res://assets/meadow/enemies/shooter-dart-1b.png"),
]
## Seconds per standing frame; how high (pixels) and how often (per second)
## it bobs hopping on its pole; moving slower than this counts as standing.
const STAND_FRAME_TIME := 0.3
const HOP_HEIGHT := 2.0
const HOP_RATE := 3.0
const MOVING_SPEED := 4.0
## Seconds per frame of act-themed frames.
const THEMED_FRAME_TIME := 0.15
## Dodging (see the top): how far ahead of a player and how close to their aim
## line (pixels) counts as aimed at, and for how long before it dashes.
const DODGE_RANGE := 260.0
const DODGE_WIDTH := 16.0
const REACTION := 0.1
## Each dash: pixels sideways, over this many seconds (a Dash Pack's time).
const DASH_DISTANCE := 70.0
const DASH_TIME := 0.18
## Dashes in hand, the least seconds between two, and seconds after the last
## one until they're all back.
const DASH_CHARGES := 2
const DASH_GAP := 0.3
const DASH_RECHARGE := 3.0
## The streak a dash leaves, and how long it lingers after.
const DASH_COLOR := Color(1.0, 1.0, 1.0)
const DASH_FADE := 0.15
## What it won't dash into (it picks the other side if that's clear), and
## what hides it from a player's aim.
const DASH_BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES \
	| PhysicsLayers.BARRICADES | PhysicsLayers.ENEMY_SOLIDS
const AIM_BLOCKERS := PhysicsLayers.WALLS
## Mid-dash it's off the enemy layer (shots pass through) and doesn't bump
## into players or other enemies.
const DASH_PASSES := PhysicsLayers.PLAYERS | PhysicsLayers.ENEMIES

## Half hearts each bullet costs.
@export var bullet_damage := 1

var _reload := FIRST_SHOT
## Seconds left of the wind-up (0 = not winding up).
var _windup := 0.0
var _aim := Vector2.RIGHT
## Counts shots (mod 2) so mirrors see each new one.
var _shots := 0
var _blink := 0.0
var _sprite: Sprite2D
## Mirrors: false until the owner's first state (its shot count then is
## where we start counting, not a new shot).
var _synced := false
## Drawn as the scarecrow (default art), not a still act-themed image.
var _animated := false
var _anim := 0.0
## Where its last frame left it (mirrors are moved for them: they can't
## trust velocity), to tell standing from moving.
var _last_position := Vector2.ZERO
## Act-themed art's frames (one for a still image).
var _themed_frames: Array = []
## Dodging: dashes in hand, seconds till they're all back, seconds till the
## next may start, seconds of the current dash left (owner's copy), and how
## long a player has been aiming at it.
var _dashes := DASH_CHARGES
var _recharge := 0.0
var _dash_gap := 0.0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _aimed_for := 0.0
## Mid-dash (mirrors: as their owner says).
var _dashing := false
## The streak: where the last dash started and ended (world), seconds since
## it ended.
var _dash_start := Vector2.INF
var _dash_end := Vector2.ZERO
var _streak_fade := DASH_FADE
## Its collision layer and mask from before the dash (DASH_PASSES are taken
## off mid-dash).
var _layer := 0
var _mask := 0


func _ready() -> void:
	super()
	_themed_frames = ActTheme.enemy_frames("shooter")
	_animated = _themed_frames.is_empty()
	var look: Texture2D = null if _animated else _themed_frames[0]
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	add_child(_sprite)
	ActTheme.apply_look(self, look if look else STAND_FRAMES[0])
	ActTheme.add_contact_shadow(self)  # (its sprite is made after Enemy._ready)
	var rect := get_node_or_null("ColorRect") as CanvasItem
	if rect:
		rect.visible = false
	_anim = randf() * STAND_FRAME_TIME * STAND_FRAMES.size()
	_last_position = global_position


func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	bullet_damage = maxi(bullet_damage, ELITE_DAMAGE)
	if _sprite:
		_sprite.self_modulate = elite_color


## Players (or a Decoy) only: objectives are left to enemies that can touch them.
func _objective_target() -> Node2D:
	return null


## Mid-dash nothing hurts it.
func take_damage(amount: int, source: Node = null, knockback := Vector2.ZERO) -> void:
	if _dashing:
		return
	super(amount, source, knockback)


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	# Frozen: nothing happens. Slowed: its timers (and dashes) run slower too.
	var pace := _slow_mult
	if _update_dodge(delta * pace):
		return _dash_dir * (DASH_DISTANCE / DASH_TIME) * pace
	if target == null:
		_windup = 0.0
		return Vector2.ZERO
	# Faces its target (mirrors face the aim they're sent).
	if global_position.distance_squared_to(target.global_position) > 0.01:
		_aim = global_position.direction_to(target.global_position)
	var dist := global_position.distance_to(target.global_position)
	var clear := dist <= FIRE_RANGE and _clear_line(target.global_position)
	if _windup > 0.0:
		_windup -= delta * pace
		_aim = global_position.direction_to(target.global_position)
		if _windup <= 0.0:
			_windup = 0.0
			if clear:
				_fire(_aim)
			_reload = RELOAD + randf() * RELOAD_JITTER
		return Vector2.ZERO
	_reload -= delta * pace
	if clear and _reload <= 0.0 and pace > 0.0:
		_windup = WINDUP
		return Vector2.ZERO
	if not clear:
		return super(target, delta)  # Walk in (round walls in Braid).
	if dist < KEEP_AWAY:
		return target.global_position.direction_to(global_position) * speed * _slow_mult
	return Vector2.ZERO


## Nothing that stops bullets between it and `point`.
func _clear_line(point: Vector2) -> bool:
	return _ray_clear(global_position, point, LINE_BLOCKERS)


func _ray_clear(from: Vector2, to: Vector2, mask: int) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Runs the dodge for a frame (`step`: seconds, slowed). True while dashing.
func _update_dodge(step: float) -> bool:
	if _dash_left > 0.0:
		_dash_left -= step
		if _dash_left > 0.0:
			return true
		_set_dashing(false)
	if step <= 0.0:
		return false  # Frozen or asleep.
	if _dashes < DASH_CHARGES:
		_recharge -= step
		if _recharge <= 0.0:
			_dashes = DASH_CHARGES
	_dash_gap = maxf(_dash_gap - step, 0.0)
	var aimer := _aimed_at_by()
	if aimer == null:
		_aimed_for = 0.0
		return false
	_aimed_for += step
	if _aimed_for < REACTION or _dashes <= 0 or _dash_gap > 0.0:
		return false
	_start_dash(aimer)
	return true


## A player (ours, or another squad's on our map) aiming at it, or null.
func _aimed_at_by() -> Node2D:
	var reach := DODGE_WIDTH * absf(scale.x)
	for player: Variant in _chase_targets():
		if not is_instance_valid(player):
			continue
		var aim := _aim_of(player)
		if aim == Vector2.ZERO:
			continue
		var offset: Vector2 = global_position - player.global_position
		var along := offset.dot(aim)
		if along <= 0.0 or along > DODGE_RANGE or absf(aim.cross(offset)) > reach:
			continue
		if _ray_clear(player.global_position, global_position, AIM_BLOCKERS):
			return player
	return null


## Which way `player` aims (ZERO if they aren't): ours while they aim, other
## squads' the way they face.
static func _aim_of(player: Variant) -> Vector2:
	if player is Player:
		if not player.aiming or player.is_dead():
			return Vector2.ZERO
		return Vector2.from_angle(player.body.rotation)
	if player.has_method("aim_angle"):
		return Vector2.from_angle(player.aim_angle())
	return Vector2.ZERO


## Dashes off `aimer`'s aim line: to the side it's already on (either if it's
## dead on the line), or the other if that's blocked and the other isn't.
func _start_dash(aimer: Node2D) -> void:
	var side := _aim_of(aimer).orthogonal()
	var offset := global_position - aimer.global_position
	var lean := side.dot(offset)
	if lean < 0.0 or (absf(lean) < 1.0 and randf() < 0.5):
		side = -side
	if not _dash_clear(side) and _dash_clear(-side):
		side = -side
	_dash_dir = side
	_dash_left = DASH_TIME
	_dashes -= 1
	_recharge = DASH_RECHARGE
	_dash_gap = DASH_GAP
	_aimed_for = 0.0
	_set_dashing(true)


## Room for a whole dash along `side`: no wall or the like, inside its bounds.
func _dash_clear(side: Vector2) -> bool:
	var end := global_position + side * (DASH_DISTANCE + half_extent())
	if move_bounds.has_area() and not move_bounds.has_point(end):
		return false
	return _ray_clear(global_position, end, DASH_BLOCKERS)


## Starts or ends a dash (mirrors too): off the enemy layer and through
## players and enemies while it lasts, streak drawn from where it started.
## Dashing aside from a player's aim right now (the Too Slow challenge).
func is_dodging() -> bool:
	return _dashing


func _set_dashing(on: bool) -> void:
	if on == _dashing:
		return
	_dashing = on
	if on:
		_layer = collision_layer
		_mask = collision_mask
		collision_layer = _layer & ~DASH_PASSES
		collision_mask = _mask & ~DASH_PASSES
		_dash_start = global_position
	else:
		collision_layer = _layer
		collision_mask = _mask
		_dash_left = 0.0
		_dash_end = global_position
		_streak_fade = 0.0
	queue_redraw()


func _fire(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	_shots = (_shots + 1) % 2
	# An elite fans three out, the middle one at the target. (Mirrors are
	# elite too, so they fire the same fan.)
	var count := ELITE_SHOTS if is_elite else 1
	for i in count:
		var dir := direction.rotated(deg_to_rad(ELITE_FAN * (i - (count - 1) / 2.0)))
		var bullet := EnemyBullet.new()
		bullet.direction = dir
		bullet.speed = BULLET_SPEED
		bullet.damage = bullet_damage
		if _animated:
			bullet.frames = DART_FRAMES
		bullet.position = global_position + dir * MUZZLE
		get_parent().add_child(bullet)


## Bit 0: winding up; bit 1: shot count (mod 2); bit 2: dashing; bits 3-7: aim.
func net_state() -> int:
	var step := posmod(roundi(_aim.angle() / TAU * AIM_STEPS), AIM_STEPS)
	return int(_windup > 0.0) | (_shots << 1) | (int(_dashing) << 2) | (step << 3)


## Mirrors fire their own copy of each new shot (it hurts our players).
func mirror_state(state: int) -> void:
	_windup = WINDUP if state & 1 else 0.0
	_aim = Vector2.RIGHT.rotated(float((state >> 3) & 31) / AIM_STEPS * TAU)
	_set_dashing(state & 4 != 0)
	var shots := (state >> 1) & 1
	if not _synced:
		_synced = true
		_shots = shots
	elif shots != _shots:
		_shots = (shots + 1) % 2  # _fire counts it back up.
		_fire(_aim)


func _process(delta: float) -> void:
	if _dashing:
		queue_redraw()
	elif _streak_fade < DASH_FADE:
		_streak_fade += delta
		queue_redraw()
	var item: CanvasItem = _sprite if _sprite else get_node_or_null("ColorRect") as CanvasItem
	if item == null:
		return
	if _windup > 0.0:
		_blink += anim_delta(delta)
		var on := fmod(_blink, 0.12) < 0.06
		if _sprite:
			_sprite.self_modulate = BLINK_COLOR if on else (elite_color if is_elite else Color.WHITE)
		else:
			(item as ColorRect).color = BLINK_COLOR if on else base_color()
	else:
		_blink = 0.0
		if _sprite:
			_sprite.self_modulate = elite_color if is_elite else Color.WHITE
		else:
			(item as ColorRect).color = base_color()
	if _sprite and _aim.x != 0.0:
		_sprite.flip_h = _aim.x < 0.0
	if _sprite and _animated:
		_animate(delta)
	elif _sprite and _themed_frames.size() > 1:
		_anim += anim_delta(delta)
		_sprite.texture = ActTheme.frame_at(_themed_frames, _anim, THEMED_FRAME_TIME)


## The scarecrow: swaying in its thistles when it stands, hopping along on
## its pole when it moves (bottom-aligned with the standing art).
func _animate(delta: float) -> void:
	var moved := global_position.distance_to(_last_position) / maxf(delta, 0.001)
	_last_position = global_position
	if is_frozen():
		return  # Held as it was.
	_anim += delta
	if moved > MOVING_SPEED * absf(scale.x) and _windup <= 0.0:
		_sprite.texture = WALK_LOOK
		_sprite.position.y = -roundf(absf(sin(_anim * HOP_RATE * PI)) * HOP_HEIGHT)
	else:
		_sprite.texture = ActTheme.frame_at(STAND_FRAMES, _anim, STAND_FRAME_TIME)
		_sprite.position.y = 0.0


## A dash's streak, like a Dash Pack's: from where it started to where it is
## (mid-dash) or ended (fading out after), under its art.
func _draw() -> void:
	if _dash_start == Vector2.INF:
		return
	var fade := 1.0 if _dashing else 1.0 - clampf(_streak_fade / DASH_FADE, 0.0, 1.0)
	if fade <= 0.0:
		return
	var from := to_local(_dash_start)
	var to := Vector2.ZERO if _dashing else to_local(_dash_end)
	var c := DASH_COLOR
	c.a = 0.5 * fade
	draw_line(from, to, c, 6.0)
	c.a = 0.85 * fade
	draw_line(from.lerp(to, 0.5), to, c, 2.0)
