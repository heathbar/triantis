extends Control
## The current act's floor behind a full-screen menu (the shop, the Class Mod
## picker): meadow grass outside the Campaign, tiled at its in-game pixel
## size, under a dark veil. Fills the screen. Lets the mouse through, unless its
## mouse_filter is set to stop it.

const ActTheme := preload("res://game/visuals/act_theme.gd")
## Dark enough that the menu's boards stand out sharply from the floor.
const DIM := Color(0, 0, 0, 0.85)

var _floor := TextureRect.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor.texture = ActTheme.environment("background", Global.MENU_GRASS)
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_floor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor.stretch_mode = TextureRect.STRETCH_TILE
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor.scale = Vector2.ONE * Global.MENU_GRASS_SCALE
	add_child(_floor)
	var dim := ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func() -> void: _floor.size = size / Global.MENU_GRASS_SCALE)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
