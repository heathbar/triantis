@tool
extends StaticBody2D
## A solid wall block in a Braid level piece (tiled with the act's block texture). Its top-left corner is
## at the node's position and it is `size` big. Players, enemies and shots
## can't pass it (BraidTuning.WALL_LAYER).
##
## In the editor: drag it to move it, set `size` in the inspector.
##
## `style`: "wall" (solid), "glass" (a pane, e.g. a gun port: bodies can't
## pass, shots can, BraidTuning.WINDOW_LAYER), "window" (a pane in a window
## between lanes: like glass, drawn with the act's window-1.png tiled from the
## block's top-left, or as plain glass if the act has none) or "seal" (a
## junction exit closed to this squad only: like glass, drawn with the act's
## window art turned 90 degrees clockwise, or as a force field in `tint` if
## the act has none).

const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")

## The last-resort wall tile (the meadow's own lettered tiles are normally
## used: see ActTheme.environment_options), repeated on a world-aligned grid
## so the bricks line up across blocks that touch.
const TEXTURE := preload("res://assets/meadow/environment/block-1a.png")
## Lettered block art is mixed per cell of this size (TEXTURE's size).
const TILE := 24.0
## The act's own block texture replaces TEXTURE, when it has one.
const ActTheme := preload("res://scripts/act_theme.gd")
const OUTLINE := Color(0.14, 0.13, 0.16)
## Variant 1's outline in the robot act (#262854).
const ROBOT_OUTLINE := Color8(0x26, 0x28, 0x54)
## The floor shadow: the block's rectangle drawn at each offset (down and
## right, away from the light at the top left) at that alpha, so it is
## darkest by the wall and fades out. In the act's darkest colour
## (ActTheme.shadow_ink()).
const FLOOR_SHADOW := [[Vector2(1, 1), 0.16], [Vector2(2, 3), 0.14], [Vector2(4, 5), 0.11], [Vector2(6, 8), 0.07]]
## Above the floor and its decals (-1111, -1110), under everything else.
const SHADOW_Z := -1105
const GLASS := Color(0.55, 0.8, 1.0, 0.28)
const GLASS_SHINE := Color(0.85, 0.95, 1.0, 0.6)

@export var size := Vector2(64, 64):
	set(value):
		size = value.max(Vector2(4, 4)).round()
		_update_shape()
		queue_redraw()
		if _floor_shadow:
			_floor_shadow.size = size
			_floor_shadow.queue_redraw()

@export_enum("wall", "glass", "window", "seal") var style: String = "wall":
	set(value):
		style = value
		_update_layer()
		queue_redraw()
## Which of the act's block textures a wall uses: 1 = block-1.png,
## 2 = block-2.png, 3 = block-3.png (assets/<theme>/environment; if lettered
## ones like block-1a.png .. block-1d.png exist, a random mix of those: one
## per 24px cell for variant 1, one per picture for variants 2 and 3). Only
## the look changes; a missing file falls back to the meadow's, then block-1.
## Variant 1 tiles on the world grid (bricks line up across blocks);
## variants 2 and 3 start at the block's own top-left corner (a picture,
## tiling right and down if the block is bigger than it). Only variant 1 gets the
## outline (dark; light grey in the robot act), and not in photo-real acts
## (ActTheme.PHOTO_THEMES), where it casts a soft floor shadow instead.
## A `lane_wall` uses the act's wall art instead (wall-1.png, or lettered
## wall-1a.png ..., 64x16) when it has some: see _draw_wall_tiles.
@export_range(1, 3) var variant := 1:
	set(value):
		variant = value
		queue_redraw()
## A seal's colour.
@export var tint := Color(1, 1, 1)
## True for the walls the level builds round and between the lanes (set by
## braid_level.gd), not the blocks inside a strip or junction: these draw
## with the act's wall art when it has some.
var lane_wall := false

var _shape: CollisionShape2D
var _floor_shadow: FloorShadow


## Draws a block's floor shadow (photo-real acts), under everything else.
class FloorShadow extends Node2D:
	var size := Vector2.ZERO
	var steps: Array = []
	var color := Color.BLACK

	func _draw() -> void:
		for step: Array in steps:
			draw_rect(Rect2(step[0], size), Color(color, step[1]))


func _ready() -> void:
	collision_mask = 0
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# The tiling follows the world position, so redraw when the block moves.
	set_notify_transform(true)
	_update_layer()
	_update_shape()
	if _casts_floor_shadow():
		_floor_shadow = FloorShadow.new()
		_floor_shadow.size = size
		_floor_shadow.steps = FLOOR_SHADOW
		_floor_shadow.color = ActTheme.shadow_ink()
		_floor_shadow.z_as_relative = false
		_floor_shadow.z_index = SHADOW_Z
		# Built at run time, never saved into the scene.
		add_child(_floor_shadow, false, Node.INTERNAL_MODE_FRONT)


## Plain brick walls in a photo-real act (not glass, windows, seals or
## pictures, which have their own look).
func _casts_floor_shadow() -> bool:
	return style == "wall" and variant == 1 and ActTheme.photo_real()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and style == "wall":
		queue_redraw()


func _update_layer() -> void:
	collision_layer = BraidTuning.WALL_LAYER if style == "wall" else BraidTuning.WINDOW_LAYER


func _update_shape() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		# Built at run time (and in the editor), never saved into the scene.
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = size / 2.0


## The block's rectangle in world space.
func world_rect() -> Rect2:
	return Rect2(global_position, size)


func _draw() -> void:
	if style == "window":
		var pane := ActTheme.optional_environment("window")
		if pane and size.y > size.x:
			# A pane in a wall running up and down (a vertical slice): the art
			# turned 90 degrees clockwise, as on a seal.
			_draw_turned(pane)
			return
		if pane:
			draw_texture_rect_region(pane, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
			return
	if style == "glass" or style == "window":
		draw_rect(Rect2(Vector2.ZERO, size), GLASS)
		draw_line(Vector2(2, size.y - 3), Vector2(minf(10.0, size.x), 3), GLASS_SHINE, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), GLASS_SHINE, false, 1.0)
		return
	if style == "seal":
		var art := ActTheme.optional_environment("window")
		if art:
			_draw_turned(art)
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.25))
		var y := 2.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(tint, 0.6), 1.0)
			y += 6.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.9), false, 1.0)
		return
	var walls := ActTheme.optional_environment_options("wall", 1) if lane_wall and variant == 1 else []
	var options := ActTheme.environment_options("block", TEXTURE, variant)
	if not walls.is_empty():
		_draw_wall_tiles(walls)
	elif variant != 1 and options.size() > 1:
		_draw_pictures(options)
	elif variant != 1:
		draw_texture_rect_region(options[0], Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
	elif options.size() == 1:
		# World-aligned, the offset wrapped into the texture (see _draw_tiles).
		var tex_size: Vector2 = options[0].get_size()
		var at := Vector2(fposmod(global_position.x, tex_size.x), fposmod(global_position.y, tex_size.y))
		draw_texture_rect_region(options[0], Rect2(Vector2.ZERO, size), Rect2(at, size))
	else:
		_draw_tiles(options)
	# Variants 2 and 3 have no outline (their art may be see-through), nor do
	# walls in a photo-real act (ActTheme.PHOTO_THEMES: an outline looks
	# pasted on; they cast a soft floor shadow instead).
	if variant == 1 and not ActTheme.photo_real():
		var outline := ROBOT_OUTLINE if ActTheme.current == "robot" else OUTLINE
		draw_rect(Rect2(Vector2.ZERO, size), outline, false, 1.0)


## The act's window art turned 90 degrees clockwise (its top edge on the
## right), tiling down from the top, centred across the block (it may be
## wider than the block: it overhangs both sides).
func _draw_turned(art: Texture2D) -> void:
	var art_h := art.get_size().y
	draw_set_transform(Vector2((size.x + art_h) / 2.0, 0.0), PI / 2.0)
	var turned := Rect2(0.0, 0.0, size.y, art_h)
	draw_texture_rect_region(art, turned, turned)
	draw_set_transform(Vector2.ZERO)


## Lettered block art (block-1a.png, ...): each TILE-sized cell of the world
## grid the block covers gets its own pick, from the cell's coordinates, so
## the mix is stable across redraws and the same for every player. Each cell
## shows its texture's world-aligned part, so the art lines up as before.
## Only drawn when the block appears or moves, not every frame.
func _draw_tiles(options: Array) -> void:
	var origin := global_position.round()
	var rect := Rect2(origin, size)
	var first := Vector2i((origin / TILE).floor())
	var last := Vector2i(((origin + size) / TILE).ceil())
	for cy in range(first.y, last.y):
		for cx in range(first.x, last.x):
			var cell := Rect2(Vector2(cx, cy) * TILE, Vector2(TILE, TILE)).intersection(rect)
			if cell.has_area():
				var texture: Texture2D = options[posmod(hash(Vector2i(cx, cy)), options.size())]
				# The cell's part of the texture, wrapped back into it: far from
				# the origin, sampling at world coordinates (thousands of
				# texels out, left to texture repeat) smeared some cells.
				var tex_size := texture.get_size()
				var src := Rect2(Vector2(fposmod(cell.position.x, tex_size.x), fposmod(cell.position.y, tex_size.y)),
					cell.size)
				draw_texture_rect_region(texture, Rect2(cell.position - origin, cell.size), src)


## Wall art (wall-1a.png, ... 64x16): laid in rows as tall as the art from
## the block's top edge, so a 16px lane wall is exactly one row, with the
## columns on the world grid so the tiles carry on across blocks side by
## side. A block taller than it is wide (a wall running up and down) lays
## the art transposed (mirrored across its diagonal: the art's top edge on
## the left, its left end at the top), so the light baked into it still
## comes from the top left: columns from its left edge, rows on the world
## grid. Each tile is its own pick (from its world cell, so stable and the
## same for every player); the block's edges crop the last ones.
func _draw_wall_tiles(options: Array) -> void:
	var art: Vector2 = options[0].get_size()
	var turned := size.y > size.x
	var origin := global_position.round()
	# Work in the art's own frame: `along` runs with the art's width.
	var length := size.y if turned else size.x
	var across := size.x if turned else size.y
	var start := origin.y if turned else origin.x  # world grid along the wall
	var first := floori(start / art.x)
	var last := ceili((start + length) / art.x)
	var rows := ceili(across / art.y)
	for row in rows:
		for col in range(first, last):
			var from := maxf(col * art.x, start)
			var to := minf((col + 1) * art.x, start + length)
			var thick := minf(art.y, across - row * art.y)
			if to <= from or thick <= 0.0:
				continue
			var texture: Texture2D = options[posmod(hash([col, row, origin.x if turned else origin.y]), options.size())]
			var src := Rect2(from - col * art.x, 0.0, to - from, thick)
			if turned:
				# Transposed: the art's x runs down the wall, its y across it
				# (top edge on the left).
				draw_set_transform_matrix(Transform2D(Vector2(0, 1), Vector2(1, 0), Vector2(row * art.y, from - start)))
				draw_texture_rect_region(texture, Rect2(Vector2.ZERO, src.size), src)
				draw_set_transform_matrix(Transform2D.IDENTITY)
			else:
				draw_texture_rect_region(texture,
					Rect2(from - start, row * art.y, to - from, thick), src)


## Lettered pictures (block-2a.png, block-3a.png, ...): laid out from the block's top-left
## in cells as big as the largest of them, each cell its own pick (from the
## block's position and the cell's, so stable and the same for every player).
## A picture smaller than the cell sits centred in it; the block's edges
## crop the last row and column.
func _draw_pictures(options: Array) -> void:
	var cell_size := Vector2.ZERO
	for texture: Texture2D in options:
		cell_size = cell_size.max(texture.get_size())
	var origin := Vector2i(global_position.round())
	var block := Rect2(Vector2.ZERO, size)
	var cells := Vector2i((size / cell_size).ceil())
	for cy in cells.y:
		for cx in cells.x:
			var texture: Texture2D = options[posmod(hash([origin, cx, cy]), options.size())]
			var at := (Vector2(cx, cy) * cell_size + ((cell_size - texture.get_size()) / 2.0).floor())
			var shown := Rect2(at, texture.get_size()).intersection(block)
			if shown.has_area():
				draw_texture_rect_region(texture, shown, Rect2(shown.position - at, shown.size))
