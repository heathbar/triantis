extends Enemy

const ActTheme := preload("res://game/visuals/act_theme.gd")

const SPLIT_KICK := 52.0
const SPLIT_SPREAD := 10.0

const FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/splitter-1a.png"),
	preload("res://assets/meadow/enemies/splitter-1b.png"),
	preload("res://assets/meadow/enemies/splitter-1c.png"),
	preload("res://assets/meadow/enemies/splitter-1b.png"),
]
const FRAME_TIME := 0.22
const THEMED_FRAME_TIME := 0.15

@export var child_scene: PackedScene = preload("res://game/enemies/runner.tscn")
@export var split_count := 3

var _frames: Array = []
var _anim := 0.0
var _frame_time := FRAME_TIME
var _sprite: Sprite2D


func _ready() -> void:
	_frames = ActTheme.enemy_frames("splitter")
	if _frames.is_empty():
		_frames = FRAMES
	else:
		_frame_time = THEMED_FRAME_TIME
	var rect := get_node_or_null("ColorRect")
	if rect:
		remove_child(rect)
		rect.free()
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	add_child(_sprite)
	ActTheme.apply_look(self, _frames[0])
	if is_elite:
		_sprite.self_modulate = elite_color
	super()
	_anim = randf() * _frame_time * _frames.size()


func _process(delta: float) -> void:
	_anim += anim_delta(delta)
	_sprite.texture = ActTheme.frame_at(_frames, _anim, _frame_time)
	var facing := facing_x()
	if facing != 0.0:
		_sprite.flip_h = facing < 0.0


## self_modulate, so it stacks with the Freeze Ray's modulate.
func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.self_modulate = elite_color


func _on_death(_killer: Node) -> void:
	var game := get_parent() as GameBase
	if child_scene == null or game == null:
		return
	var count := split_count + (2 if is_elite else 0)
	var start := randf() * TAU
	var spots := []
	var kicks := []
	for i in count:
		var dir := Vector2.from_angle(start + TAU * i / count)
		spots.append(global_position + dir * SPLIT_SPREAD)
		kicks.append(dir * SPLIT_KICK)
	# Deferred: it may be dying in the middle of a physics query.
	game.spawn_pieces.call_deferred(child_scene, spots, kicks, get_instance_id())
