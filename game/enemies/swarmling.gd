extends Enemy
## Whole-pixel sprite offsets, so odd sizes don't land on half pixels.

const ActTheme := preload("res://game/visuals/act_theme.gd")

const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/swarmling-1a.png"),
	preload("res://assets/meadow/enemies/swarmling-1b.png"),
	preload("res://assets/meadow/enemies/swarmling-1c.png"),
]
const FRAME_TIME := 0.06
const THEMED_FRAME_TIME := 0.1

var _walk := 0.0
var _sprite: Sprite2D
var _frames: Array = []
var _frame_time := FRAME_TIME


func _ready() -> void:
	_frames = ActTheme.enemy_frames("swarmling")
	if _frames.is_empty():
		_frames = FRAMES
	else:
		_frame_time = THEMED_FRAME_TIME
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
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
	# So a swarm doesn't step in lockstep.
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
	# Face the way it's walking, not the way a hit knocked it.
	var facing := facing_x()
	if facing != 0.0:
		_sprite.flip_h = facing < 0.0
	_walk += anim_delta(delta)
	_sprite.texture = ActTheme.frame_at(_frames, _walk, _frame_time)
