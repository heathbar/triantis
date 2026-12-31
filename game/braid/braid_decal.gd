@tool
extends Node2D
## A floor decal in a Braid level piece (strip or junction): a picture
## painted onto the ground (weeds, flowers, an oil stain...), centred on the
## node. It has no body: players, enemies and shots pass over it, and the
## level's walls, pathing and checks never see it. It draws just above the
## floor and under everything else, so it reads as part of the ground.
##
## In the editor: add a Node2D to the strip, give it this script (or
## duplicate a decal already there), drag it into place, pick `variant`.
## Keep decals as direct children of the strip, like blocks and vents: the
## level turns those into place when a lane runs up or down (the picture
## itself stays upright).
##
## `variant` picks the act's decal-<variant>.png (assets/<theme>/environment;
## lettered alternatives decal-1a.png, decal-1b.png, ... mix by position, as
## block pictures do). An act with no picture for that variant draws nothing
## there, so the strips every act shares can carry decals only some acts
## paint. In the editor (no act set) a decal borrows the first theme that has
## a picture for its variant, so it can still be seen and placed.

const ActTheme := preload("res://game/visuals/act_theme.gd")
## Above the floor (braid_level.gd draws it at -1111) and under everything
## else (spawn vents are at -10).
const FLOOR_Z := -1110
const EDITOR_MARK := Color(1.0, 0.85, 0.3, 0.7)

## Which of the act's decal pictures: decal-<variant>.png.
@export_range(1, 9) var variant := 1:
	set(value):
		variant = value
		queue_redraw()
## Mirror the picture left to right, for variety.
@export var flip_h := false:
	set(value):
		flip_h = value
		queue_redraw()


func _ready() -> void:
	z_as_relative = false
	z_index = FLOOR_Z
	# The lettered pick follows the world position.
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw()


## The picture this decal shows, or null if the current art has none.
func texture() -> Texture2D:
	var options := ActTheme.optional_environment_options("decal", variant)
	if options.is_empty() and Engine.is_editor_hint():
		for theme: Dictionary in ActTheme.THEMES:
			options = ActTheme.theme_environment_options(theme["id"], "decal", variant)
			if not options.is_empty():
				break
	if options.is_empty():
		return null
	return options[posmod(hash(Vector2i(global_position.round())), options.size())]


func _draw() -> void:
	var picture := texture()
	if picture == null:
		if Engine.is_editor_hint():  # Nothing to show anywhere: mark the spot.
			draw_arc(Vector2.ZERO, 6.0, 0.0, TAU, 12, EDITOR_MARK, 1.0)
			draw_line(Vector2(-3, 0), Vector2(3, 0), EDITOR_MARK, 1.0)
		return
	var size := picture.get_size()
	# Centred on the node, on whole pixels.
	var corner := -(size / 2.0).floor()
	if flip_h:
		# Mirrored about the node, covering the same pixels.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		corner.x = -(corner.x + size.x)
	draw_texture(picture, corner)
	draw_set_transform(Vector2.ZERO)
