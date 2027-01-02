extends Enemy

const ActTheme := preload("res://game/visuals/act_theme.gd")

const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/brute-1a.png"),
	preload("res://assets/meadow/enemies/brute-1b.png"),
	preload("res://assets/meadow/enemies/brute-1c.png"),
	preload("res://assets/meadow/enemies/brute-1d.png"),
	preload("res://assets/meadow/enemies/brute-1e.png"),
	preload("res://assets/meadow/enemies/brute-1f.png"),
]
const FRAME_TIME := 0.16
const THEMED_FRAME_TIME := 0.15

var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME


func _ready() -> void:
	_frames = ActTheme.enemy_frames("brute")
	if _frames.is_empty():
		_frames = FRAMES
	else:
		_frame_time = THEMED_FRAME_TIME
	ActTheme.apply_look(self, _frames[0])
	super()
	_walk = randf() * _frame_time * _frames.size()


## self_modulate, so it stacks with the Freeze Ray's modulate.
func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.self_modulate = elite_color


func _process(delta: float) -> void:
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		return
	_walk += anim_delta(delta)
	sprite.texture = ActTheme.frame_at(_frames, _walk, _frame_time)
	var facing := facing_x()
	if facing != 0.0:
		sprite.flip_h = facing < 0.0
