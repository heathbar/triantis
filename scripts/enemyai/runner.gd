extends Enemy
## Runner: a plain chaser, drawn as a jackrabbit (dark-outlined so it stands
## out on the grass) bounding through its run frames (runner-1a..f).
## Act-themed art (ActTheme) is a still image or frames (Braid act 2's tuna
## flicks its tail). The collision rectangle is resized to match the art. The Sprite2D is
## uncentered with a whole-pixel offset, so odd sizes don't land on half
## pixels. (The meadow splitter's mole bursts into these.)
##
## It swerves as it runs: its heading swings either side of the way to its
## target (SWERVE_ANGLE, every SWERVE_PERIOD seconds, each runner out of step
## with the rest), straightening up as it closes in (SWERVE_FADE) so it still
## lands its hit, and while it's working its way round a wall (unsticking).
## Its pace is unchanged, so it closes in about 10% slower on average.

const ActTheme := preload("res://scripts/act_theme.gd")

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
## Swerve: how far either side of straight it turns, and seconds per full
## left-right-left swing (a little either way per runner).
const SWERVE_ANGLE := deg_to_rad(45.0)
const SWERVE_PERIOD := 0.9
## Swerving fades out from this far from its target (px) down to none at the
## closest third of it.
const SWERVE_FADE := 36.0

var _sprite: Sprite2D
var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME
var _swerve_clock := 0.0
var _swerve_period := SWERVE_PERIOD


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
	_swerve_clock = randf() * SWERVE_PERIOD
	_swerve_period = SWERVE_PERIOD * randf_range(0.85, 1.15)


## Walks at its target like any chaser, turned by the swerve.
func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	var v := super(target, delta)
	_swerve_clock += delta
	if v == Vector2.ZERO or target == null or unstick_left > 0.0:
		return v
	var d := global_position.distance_to(target.global_position)
	var strength := clampf((d - SWERVE_FADE / 3.0) / (SWERVE_FADE * 2.0 / 3.0), 0.0, 1.0)
	return v.rotated(sin(_swerve_clock / _swerve_period * TAU) * SWERVE_ANGLE * strength)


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
