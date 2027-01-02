@tool
extends Node2D
## Keep decals as direct children of the strip, like blocks and vents: the level
## turns those into place when a lane runs up or down. An act with no picture for
## a variant draws nothing there, so the strips every act shares can carry decals
## only some acts paint. In the editor, where no act is set, a decal borrows the
## first theme that has one, so it can still be seen and placed.

const ActTheme := preload("res://game/visuals/act_theme.gd")
## Above the floor (braid_level.gd draws it at -1111) and under everything else
## (spawn vents are at -10).
const FLOOR_Z := -1110
const EDITOR_MARK := Color(1.0, 0.85, 0.3, 0.7)

@export_range(1, 9) var variant := 1:
	set(value):
		variant = value
		queue_redraw()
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
	# On whole pixels.
	var corner := -(size / 2.0).floor()
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		corner.x = -(corner.x + size.x)
	draw_texture(picture, corner)
	draw_set_transform(Vector2.ZERO)
