extends Enemy
## Grunt: a plain chaser, drawn as a meadow beetle (red or blue) scuttling
## through its walk frames (grunt-1a..f, grunt-2a..f). Act-themed art
## (ActTheme) is a look picked at random: a still image, or frames (Braid
## act 2's clownfish flicks its tail). The collision rectangle is resized to the art's opaque pixels, and
## the Sprite2D is uncentered with a whole-pixel offset that centres those
## pixels on the grunt, so odd sizes don't land on half pixels.
##
## Each grunt is a little quicker than the base speed, by a random amount up
## to SPEED_BOOST_MAX, so a stream of them bunches up instead of trailing the
## player in single file.

const ActTheme := preload("res://game/visuals/act_theme.gd")

## The default (meadow) walk frames: one body, its six legs stepping in two
## alternating tripods (front + rear on the near side with the middle on the
## far side, then the others), each foot planted for 4 frames and swung
## forward for 2. Two colours, one picked per beetle: red (grunt-1) and blue
## (grunt-2). The original green one hid in the grass.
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
## Seconds per walk frame (a scurry: quick little steps), and per frame of
## act-themed art.
const FRAME_TIME := 0.07
const THEMED_FRAME_TIME := 0.15
## The most extra speed one grunt can get (0.15 = up to 15% faster).
const SPEED_BOOST_MAX := 0.15

var _sprite: Sprite2D
var _frames: Array = []
var _walk := 0.0
var _frame_time := FRAME_TIME


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
		# Act-themed art (Braid act 2: fish), else the beetle's walk, red or
		# blue at random.
		_frames = ActTheme.enemy_frames("grunt")
		if _frames.is_empty():
			_frames = FRAMES if randi() % 2 == 0 else BLUE_FRAMES
		else:
			_frame_time = THEMED_FRAME_TIME
		ActTheme.apply_look(self, _frames[0])
	# (After apply_modifiers / make_elite, which arena_game.gd calls before this.)
	speed *= 1.0 + randf() * SPEED_BOOST_MAX
	super()
	# Out of step with the others.
	_walk = randf() * _frame_time * _frames.size()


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
