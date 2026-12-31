extends Enemy
## Runner: a plain chaser, drawn as a jackrabbit (dark-outlined so it stands
## out on the grass) bounding through its run frames (runner-1a..f).
## Act-themed art (ActTheme) is a still image or frames (Braid act 2's tuna
## flicks its tail). The collision rectangle is resized to match the art. The Sprite2D is
## uncentered with a whole-pixel offset, so odd sizes don't land on half
## pixels. (The meadow splitter's mole bursts into these.)
##
## It zigzags as it runs: it cuts off to one side of the way to its target,
## then the other, each leg a random length (SWERVE_LEG_MIN..MAX seconds) at
## a random angle (SWERVE_ANGLE_MIN..MAX), now and then cutting the same way
## twice (SWERVE_REPEAT_CHANCE), so its turns are hard to call. It swings
## round to each new heading at SWERVE_TURN_RATE rather than snapping. It
## straightens up as it closes in (SWERVE_FADE) so it still lands its hit,
## and while it's working its way round a wall (unsticking). Its pace is
## unchanged, so it closes in a little slower on average.

const ActTheme := preload("res://game/visuals/act_theme.gd")

## The default (meadow) run frames.
const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/runner-1a.png"),
	preload("res://assets/meadow/enemies/runner-1b.png"),
	preload("res://assets/meadow/enemies/runner-1c.png"),
	preload("res://assets/meadow/enemies/runner-1d.png"),
	preload("res://assets/meadow/enemies/runner-1e.png"),
	preload("res://assets/meadow/enemies/runner-1f.png"),
]
## Seconds per run frame, and per frame of act-themed art.
const FRAME_TIME := 0.07
const THEMED_FRAME_TIME := 0.1
## Zigzag: how far off straight each leg cuts (picked per leg), how long a
## leg lasts (seconds, picked per leg), the chance a leg cuts the same way as
## the last one, and how fast it swings to a new leg's heading (radians/s).
const SWERVE_ANGLE_MIN := deg_to_rad(20.0)
const SWERVE_ANGLE_MAX := deg_to_rad(55.0)
const SWERVE_LEG_MIN := 0.15
const SWERVE_LEG_MAX := 0.75
const SWERVE_REPEAT_CHANCE := 0.2
const SWERVE_TURN_RATE := deg_to_rad(400.0)
## Swerving fades out from this far from its target (px) down to none at the
## closest third of it.
const SWERVE_FADE := 36.0

var _sprite: Sprite2D
var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME
## Seconds left on this leg, its heading off straight, and the heading now
## (swinging toward the leg's).
var _leg_left := 0.0
var _leg_angle := 0.0
var _swerve_angle := 0.0


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
		# Act-themed art (Braid act 2: a tuna), else the jackrabbit.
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


## Walks at its target like any chaser, turned by the zigzag.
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


## Elites tint the sprite (there's no ColorRect for the base class to recolour).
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
	# The art faces right: mirror it while heading left. Face the way it's
	# walking, not the way a hit knocked it (see facing_x).
	var facing := facing_x()
	if facing != 0.0:
		_sprite.flip_h = facing < 0.0
