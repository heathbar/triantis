extends Enemy
## Whole-pixel sprite offsets, so odd sizes don't land on half pixels. Each
## grunt's speed varies, so a stream of them bunches up instead of trailing the
## player in single file.

const ActTheme := preload("res://game/visuals/act_theme.gd")

const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/grunt-1a.png"),
	preload("res://assets/meadow/enemies/grunt-1b.png"),
	preload("res://assets/meadow/enemies/grunt-1c.png"),
	preload("res://assets/meadow/enemies/grunt-1d.png"),
	preload("res://assets/meadow/enemies/grunt-1e.png"),
	preload("res://assets/meadow/enemies/grunt-1f.png"),
]
const BLUE_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/grunt-2a.png"),
	preload("res://assets/meadow/enemies/grunt-2b.png"),
	preload("res://assets/meadow/enemies/grunt-2c.png"),
	preload("res://assets/meadow/enemies/grunt-2d.png"),
	preload("res://assets/meadow/enemies/grunt-2e.png"),
	preload("res://assets/meadow/enemies/grunt-2f.png"),
]
const FRAME_TIME := 0.07
const THEMED_FRAME_TIME := 0.15
const SPEED_BOOST_MAX := 0.15

var _sprite: Sprite2D
var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
		_frames = ActTheme.enemy_frames("grunt")
		if _frames.is_empty():
			_frames = FRAMES if randi() % 2 == 0 else BLUE_FRAMES
		else:
			_frame_time = THEMED_FRAME_TIME
		ActTheme.apply_look(self, _frames[0])
	# After apply_modifiers and make_elite, which are called before this.
	speed *= 1.0 + randf() * SPEED_BOOST_MAX
	super()
	_walk = randf() * _frame_time * _frames.size()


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
