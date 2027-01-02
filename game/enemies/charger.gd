extends Enemy

const ActTheme := preload("res://game/visuals/act_theme.gd")

enum Phase { CHASE, WINDUP, CHARGE, RECOVER }

const CHARGE_RANGE := 150.0
const WINDUP_TIME := 0.8
const AIM_LOCK := 0.25
const CHARGE_DISTANCE := 220.0
const RECOVER_TIME := 0.9
const STUN_TIME := 2.0
const CHARGE_COOLDOWN := 1.5
const WINDUP_COLOR := Color(1.9, 1.9, 1.5)
const SHAKE_PIXELS := 1.0
const SHAKE_RATE := 14.0
const TURN_SPEED := 30.0
const UPRIGHT_SPEED := 10.0
const LANE_COLOR := Color(1.0, 0.3, 0.2, 0.12)
const LANE_LOCKED_COLOR := Color(1.0, 0.3, 0.2, 0.2)
const CHEVRON := preload("res://assets/misc/charger_chevron.png")
const CHEVRON_GAP := 30.0
const CHEVRON_SPEED := 90.0
const CHEVRON_LOCKED_SPEED := 220.0
const CHEVRON_FADE := 24.0
const AIM_STEPS := 64
const WALK_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/charger-1a.png"),
	preload("res://assets/meadow/enemies/charger-1b.png"),
	preload("res://assets/meadow/enemies/charger-1c.png"),
	preload("res://assets/meadow/enemies/charger-1d.png"),
]
const CHARGE_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/charger-charge-1a.png"),
	preload("res://assets/meadow/enemies/charger-charge-1b.png"),
	preload("res://assets/meadow/enemies/charger-charge-1c.png"),
	preload("res://assets/meadow/enemies/charger-charge-1d.png"),
]
const DUST := preload("res://assets/meadow/enemies/charger-dust-1.png")
const WALK_FRAME_TIME := 0.15
const CHARGE_FRAME_TIME := 0.06
const DUST_TIME := 0.45
const THEMED_FRAME_TIME := 0.15
const THEMED_WINDUP_FRAME_TIME := 0.08
const THEMED_CHARGE_FRAME_TIME := 0.05

@export var charge_speed := 300.0

var _phase: int = Phase.CHASE
var _timer := 0.0
var _cooldown := 1.0
var _aim := Vector2.RIGHT
var _blink := 0.0
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _sprite_color := Color.WHITE
var _lies_flat := false
var _animated := false
var _themed_frames: Array = []
var _themed_t := 0.0
var _anim := 0.0
var _drawn_phase: int = Phase.CHASE


func _ready() -> void:
	_themed_frames = ActTheme.enemy_frames("charger")
	_animated = _themed_frames.is_empty()
	var look: Texture2D = WALK_FRAMES[0] if _animated else _themed_frames[0]
	ActTheme.apply_look(self, look)
	if not _animated:
		_lies_flat = look.get_width() > look.get_height()
	_themed_t = randf() * THEMED_FRAME_TIME * _themed_frames.size()
	super()
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D


func apply_modifiers(health_multiplier: float, speed_multiplier: float) -> void:
	super(health_multiplier, speed_multiplier)
	charge_speed *= speed_multiplier


func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	charge_speed *= scaling.elite_speed_multiplier
	# self_modulate, so it stacks with the Freeze Ray's modulate.
	_sprite_color = elite_color
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.self_modulate = elite_color


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	if _slow_mult <= 0.0:
		return Vector2.ZERO
	_timer -= delta
	match _phase:
		Phase.WINDUP:
			if target and _timer > AIM_LOCK:
				_aim = global_position.direction_to(target.global_position)
				queue_redraw()
			if _timer <= 0.0:
				_set_phase(Phase.CHARGE, CHARGE_DISTANCE / maxf(charge_speed, 1.0))
			return Vector2.ZERO
		Phase.CHARGE:
			if _timer <= 0.0:
				_set_phase(Phase.RECOVER, RECOVER_TIME)
				return Vector2.ZERO
			return _aim * charge_speed * _slow_mult
		Phase.RECOVER:
			if _timer <= 0.0:
				_set_phase(Phase.CHASE, 0.0)
				_cooldown = CHARGE_COOLDOWN
			return Vector2.ZERO
	_cooldown -= delta
	if target and _cooldown <= 0.0 \
			and global_position.distance_to(target.global_position) <= CHARGE_RANGE \
			and _lane_is_clear(target):
		_aim = global_position.direction_to(target.global_position)
		_set_phase(Phase.WINDUP, WINDUP_TIME)
		return Vector2.ZERO
	return super(target, delta)


## Siege: with a defense in the way it would only stun itself on it, over and
## over, when there may be a way round.
func _lane_is_clear(target: Node2D) -> bool:
	if not target_picker.is_valid():
		return true
	var side := global_position.direction_to(target.global_position).orthogonal() * half_extent()
	for offset: Vector2 in [side, -side]:
		var query := PhysicsRayQueryParameters2D.create(global_position + offset,
			target.global_position + offset, PhysicsLayers.BARRICADES)
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit["collider"] != target \
				and hit["collider"].is_in_group("siege_structures"):
			return false
	return true


func _after_move(_delta: float) -> void:
	if _phase != Phase.CHARGE:
		return
	for i in get_slide_collision_count():
		var body := get_slide_collision(i).get_collider() as CollisionObject2D
		if body and body.collision_layer & PhysicsLayers.BARRICADES:
			_set_phase(Phase.RECOVER, maxf(STUN_TIME, body.stop_charge(self) if body.has_method("stop_charge") else 0.0))
			return


func is_charging() -> bool:
	return _phase == Phase.CHARGE


func _set_phase(phase: int, seconds: float) -> void:
	_phase = phase
	_timer = seconds
	queue_redraw()


func net_state() -> int:
	var step := wrapi(roundi(_aim.angle() / TAU * AIM_STEPS), 0, AIM_STEPS)
	return _phase | (step << 2)


func mirror_state(state: int) -> void:
	var phase := state & 3
	var aim := Vector2.from_angle(float(state >> 2) / AIM_STEPS * TAU)
	if phase != _phase or aim != _aim:
		_phase = phase
		_aim = aim
		queue_redraw()


func _process(delta: float) -> void:
	if _sprite == null:
		return
	delta = anim_delta(delta)
	var shake := 0.0
	if _phase == Phase.WINDUP:
		_blink += delta
		queue_redraw()
		var rate := 0.08 if (is_mirror or _timer <= AIM_LOCK) else 0.16
		_sprite.self_modulate = WINDUP_COLOR if fmod(_blink, rate * 2.0) < rate else _sprite_color
		shake = roundf(sin(_blink * SHAKE_RATE * TAU) * SHAKE_PIXELS)
	elif _phase == Phase.RECOVER:
		_sprite.self_modulate = _sprite_color.darkened(0.35)
	else:
		_blink = 0.0
		_sprite.self_modulate = _sprite_color
	_sprite.position.x = shake
	if _animated:
		_animate(delta)
		return
	if _themed_frames.size() > 1:
		_themed_t += delta
		var frame_time := THEMED_FRAME_TIME
		if _phase == Phase.WINDUP:
			frame_time = THEMED_WINDUP_FRAME_TIME
		elif _phase == Phase.CHARGE:
			frame_time = THEMED_CHARGE_FRAME_TIME
		_sprite.texture = ActTheme.frame_at(_themed_frames, _themed_t, frame_time)
	var turn := 0.0
	var turn_speed := UPRIGHT_SPEED
	if _lies_flat:
		var aiming := _phase == Phase.WINDUP or _phase == Phase.CHARGE
		var facing := signf(_aim.x) if aiming else facing_x()
		if facing != 0.0:
			_sprite.flip_h = facing < 0.0
		if aiming:
			turn = _aim.angle() + (PI if _sprite.flip_h else 0.0)
			turn = wrapf(turn, -PI, PI)
			turn_speed = TURN_SPEED
	elif _phase == Phase.CHARGE:
		turn = _aim.angle() + PI / 2.0
		turn_speed = TURN_SPEED
	var angle := _sprite.rotation
	var gap := angle_difference(angle, turn)
	angle = turn if absf(gap) <= turn_speed * delta else angle + signf(gap) * turn_speed * delta
	_sprite.rotation = angle
	if _shape:
		_shape.rotation = angle


func _animate(delta: float) -> void:
	if _phase != _drawn_phase:
		_anim = 0.0
		if _phase == Phase.CHARGE:
			_kick_up_dust()
		_drawn_phase = _phase
	_anim += delta
	var aiming := _phase == Phase.WINDUP or _phase == Phase.CHARGE
	var facing := signf(_aim.x) if aiming else facing_x()
	if facing != 0.0:
		_sprite.flip_h = facing < 0.0
	match _phase:
		Phase.WINDUP:
			_sprite.texture = CHARGE_FRAMES[0]
		Phase.CHARGE:
			_sprite.texture = ActTheme.frame_at(CHARGE_FRAMES, _anim, CHARGE_FRAME_TIME)
		Phase.RECOVER:
			_sprite.texture = WALK_FRAMES[0]
		_:
			_sprite.texture = ActTheme.frame_at(WALK_FRAMES, _anim, WALK_FRAME_TIME)


func _kick_up_dust() -> void:
	var world := get_parent() as Node2D
	if world == null:
		return
	var dust := Sprite2D.new()
	dust.texture = DUST
	dust.flip_h = _aim.x < 0.0
	dust.scale = scale
	var feet := Vector2(-_aim.x * 10.0, ActTheme.used_rect(WALK_FRAMES[0]).size.y / 2.0 - 6.0)
	dust.position = world.to_local(global_position + feet * scale)
	world.add_child(dust)
	world.move_child(dust, get_index())
	var tween := dust.create_tween()
	tween.tween_property(dust, "modulate:a", 0.0, DUST_TIME)
	tween.tween_callback(dust.queue_free)


func _draw() -> void:
	if _phase != Phase.WINDUP:
		return
	var inv := 1.0 / maxf(absf(scale.x), 0.01)
	var width := roundf(half_extent() * 2.0 * inv)
	var length := CHARGE_DISTANCE * inv
	var locked := is_mirror or _timer <= AIM_LOCK
	var half := width / 2.0
	var angle := _aim.angle() - rotation
	draw_set_transform(Vector2.ZERO, angle, Vector2.ONE)
	var wash := PackedVector2Array([
		Vector2(0.0, -half), Vector2(length - half, -half), Vector2(length, 0.0),
		Vector2(length - half, half), Vector2(0.0, half), Vector2(half, 0.0),
	])
	draw_colored_polygon(wash, LANE_LOCKED_COLOR if locked else LANE_COLOR)
	var chevron_speed := CHEVRON_LOCKED_SPEED if locked else CHEVRON_SPEED
	var size := Vector2(CHEVRON.get_size())
	var x := fposmod(_blink * chevron_speed, CHEVRON_GAP)
	while x < length:
		var fade := clampf(minf(x, length - x) / CHEVRON_FADE, 0.0, 1.0)
		if fade > 0.0:
			draw_texture(CHEVRON, Vector2(roundf(x - size.x / 2.0), -floorf(size.y / 2.0)),
					Color(1.0, 1.0, 1.0, fade))
		x += CHEVRON_GAP
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
