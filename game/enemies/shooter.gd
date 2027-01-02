extends Enemy

const ActTheme := preload("res://game/visuals/act_theme.gd")
const EnemyBullet := preload("res://game/enemies/enemy_bullet.gd")

const FIRE_RANGE := 170.0
const KEEP_AWAY := 90.0
const WINDUP := 0.3
## At random, so a crowd of them doesn't fire in step.
const RELOAD := 2.0
const RELOAD_JITTER := 0.5
const FIRST_SHOT := 1.2
const BULLET_SPEED := 130.0
const MUZZLE := 10.0
const ELITE_SHOTS := 3
const ELITE_FAN := 15.0
const BLINK_COLOR := Color(1.0, 0.95, 0.7)
const LINE_BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES | PhysicsLayers.BARRICADES
const AIM_STEPS := 32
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
const STAND_FRAME_TIME := 0.3
const HOP_HEIGHT := 2.0
const HOP_RATE := 3.0
const MOVING_SPEED := 4.0
const THEMED_FRAME_TIME := 0.15
const DODGE_RANGE := 260.0
const DODGE_WIDTH := 16.0
const REACTION := 0.1
const DASH_DISTANCE := 70.0
const DASH_TIME := 0.18
const DASH_CHARGES := 2
const DASH_GAP := 0.3
const DASH_RECHARGE := 3.0
const DASH_COLOR := Color(1.0, 1.0, 1.0)
const DASH_FADE := 0.15
const DASH_BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES \
	| PhysicsLayers.BARRICADES | PhysicsLayers.ENEMY_SOLIDS
const AIM_BLOCKERS := PhysicsLayers.WALLS
## Off the enemy layer, so shots pass through.
const DASH_PASSES := PhysicsLayers.PLAYERS | PhysicsLayers.ENEMIES

@export var bullet_damage := 1

var _reload := FIRST_SHOT
var _windup := 0.0
var _aim := Vector2.RIGHT
var _shots := 0
var _blink := 0.0
var _sprite: Sprite2D
## The owner's first state only tells us where its shot count starts; it isn't a
## new shot.
var _synced := false
var _animated := false
var _anim := 0.0
## Mirrors are moved for them, so velocity can't tell standing from moving.
var _last_position := Vector2.ZERO
var _themed_frames: Array = []
var _dashes := DASH_CHARGES
var _recharge := 0.0
var _dash_gap := 0.0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _aimed_for := 0.0
var _dashing := false
var _dash_start := Vector2.INF
var _dash_end := Vector2.ZERO
var _streak_fade := DASH_FADE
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
	ActTheme.add_contact_shadow(self)  # Here because its sprite is made after Enemy._ready.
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


## Objectives are left to enemies that can touch them.
func _objective_target() -> Node2D:
	return null


func take_damage(amount: int, source: Node = null, knockback := Vector2.ZERO) -> void:
	if _dashing:
		return
	super(amount, source, knockback)


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	var pace := _slow_mult
	if _update_dodge(delta * pace):
		return _dash_dir * (DASH_DISTANCE / DASH_TIME) * pace
	if target == null:
		_windup = 0.0
		return Vector2.ZERO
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
		return super(target, delta)
	if dist < KEEP_AWAY:
		return target.global_position.direction_to(global_position) * speed * _slow_mult
	return Vector2.ZERO


func _clear_line(point: Vector2) -> bool:
	return _ray_clear(global_position, point, LINE_BLOCKERS)


func _ray_clear(from: Vector2, to: Vector2, mask: int) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _update_dodge(step: float) -> bool:
	if _dash_left > 0.0:
		_dash_left -= step
		if _dash_left > 0.0:
			return true
		_set_dashing(false)
	if step <= 0.0:
		return false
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


static func _aim_of(player: Variant) -> Vector2:
	if player is Player:
		if not player.aiming or player.is_dead():
			return Vector2.ZERO
		return Vector2.from_angle(player.body.rotation)
	if player.has_method("aim_angle"):
		return Vector2.from_angle(player.aim_angle())
	return Vector2.ZERO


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


func _dash_clear(side: Vector2) -> bool:
	var end := global_position + side * (DASH_DISTANCE + half_extent())
	if move_bounds.has_area() and not move_bounds.has_point(end):
		return false
	return _ray_clear(global_position, end, DASH_BLOCKERS)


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


func net_state() -> int:
	var step := posmod(roundi(_aim.angle() / TAU * AIM_STEPS), AIM_STEPS)
	return int(_windup > 0.0) | (_shots << 1) | (int(_dashing) << 2) | (step << 3)


## Our copy of the shot is what hurts our players.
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


func _animate(delta: float) -> void:
	var moved := global_position.distance_to(_last_position) / maxf(delta, 0.001)
	_last_position = global_position
	if is_frozen():
		return
	_anim += delta
	if moved > MOVING_SPEED * absf(scale.x) and _windup <= 0.0:
		_sprite.texture = WALK_LOOK
		_sprite.position.y = -roundf(absf(sin(_anim * HOP_RATE * PI)) * HOP_HEIGHT)
	else:
		_sprite.texture = ActTheme.frame_at(STAND_FRAMES, _anim, STAND_FRAME_TIME)
		_sprite.position.y = 0.0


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
