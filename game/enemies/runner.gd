extends Enemy
## The random legs make its turns hard to call. It straightens up as it closes
## in, so it still lands its hit. Whole-pixel sprite offsets, so odd sizes don't
## land on half pixels.

const ActTheme := preload("res://game/visuals/act_theme.gd")

const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/runner-1a.png"),
	preload("res://assets/meadow/enemies/runner-1b.png"),
	preload("res://assets/meadow/enemies/runner-1c.png"),
	preload("res://assets/meadow/enemies/runner-1d.png"),
	preload("res://assets/meadow/enemies/runner-1e.png"),
	preload("res://assets/meadow/enemies/runner-1f.png"),
]
const FRAME_TIME := 0.07
const THEMED_FRAME_TIME := 0.1
const SWERVE_ANGLE_MIN := deg_to_rad(20.0)
const SWERVE_ANGLE_MAX := deg_to_rad(55.0)
const SWERVE_LEG_MIN := 0.15
const SWERVE_LEG_MAX := 0.75
const SWERVE_REPEAT_CHANCE := 0.2
const SWERVE_TURN_RATE := deg_to_rad(400.0)
const SWERVE_FADE := 36.0

var _sprite: Sprite2D
var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME
var _leg_left := 0.0
var _leg_angle := 0.0
var _swerve_angle := 0.0


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
		_frames = ActTheme.enemy_frames("runner")
		if _frames.is_empty():
			_frames = FRAMES
		else:
			_frame_time = THEMED_FRAME_TIME
		var texture: Texture2D = _frames[0]
		var size := texture.get_size()
		var offset := -(size / 2.0).floor()
		_sprite.texture = texture
		_sprite.offset = offset
		var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape_node:
			var rect := RectangleShape2D.new()  # Own copy: the scene's is shared.
			rect.size = size
			shape_node.shape = rect
			shape_node.position = offset + size / 2.0
	super()
	_walk = randf() * _frame_time * _frames.size()
	_leg_angle = randf_range(SWERVE_ANGLE_MIN, SWERVE_ANGLE_MAX) * (1.0 if randf() < 0.5 else -1.0)
	_swerve_angle = _leg_angle
	_leg_left = randf_range(0.0, SWERVE_LEG_MAX)


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	var v := super(target, delta)
	_leg_left -= delta
	if _leg_left <= 0.0:
		_leg_left = randf_range(SWERVE_LEG_MIN, SWERVE_LEG_MAX)
		var side := signf(_leg_angle)
		if randf() >= SWERVE_REPEAT_CHANCE:
			side = -side
		_leg_angle = randf_range(SWERVE_ANGLE_MIN, SWERVE_ANGLE_MAX) * side
	_swerve_angle = move_toward(_swerve_angle, _leg_angle, SWERVE_TURN_RATE * delta)
	if v == Vector2.ZERO or target == null or unstick_left > 0.0:
		return v
	var d := global_position.distance_to(target.global_position)
	var strength := clampf((d - SWERVE_FADE / 3.0) / (SWERVE_FADE * 2.0 / 3.0), 0.0, 1.0)
	return v.rotated(_swerve_angle * strength)


## self_modulate, so it stacks with the Freeze Ray's modulate.
func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.self_modulate = elite_color


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_walk += anim_delta(delta)
	_sprite.texture = ActTheme.frame_at(_frames, _walk, _frame_time)
	# Face the way it's walking, not the way a hit knocked it.
	var facing := facing_x()
	if facing != 0.0:
		_sprite.flip_h = facing < 0.0
