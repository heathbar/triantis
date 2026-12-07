@tool
extends StyleBox
## The menus' button background: a granite slab in the meadow's photo-real
## pixel art (pixel-art/meadow/buttons_hd.py, installed in
## assets/ui/buttons/slab-<size>-<look>.png at 5 UI units per texel).
##
## Used by the menu theme's Button styles (data/ui/menu_theme.tres, so every
## Button and OptionButton under it) and by panels that act as buttons: the
## pause menu's tabs, the modifiers' BEGIN. (Not the shop, which keeps its
## own dark rows.)
##
## The slab comes in three heights; the tallest that fits the control is
## drawn. It's a nine-patch: the ends (moss, lichen, clover) are drawn once,
## the middle repeats across (whole tiles, stretched a little to fit) and its
## middle rows stretch down. The shadow and the gold rim are drawn outside
## the control's rect (PAD texels each side).

enum Look { NORMAL, HOVER, PRESSED, DISABLED, FOCUS, LIT }
const LOOK_NAMES := ["normal", "hover", "pressed", "disabled", "focus", "lit"]

## Which picture: NORMAL, HOVER (sunlit + gold rim), PRESSED (sunk, gold rim),
## DISABLED (washed out), FOCUS (the gold rim alone), LIT (sunlit, no rim).
@export var look: Look = Look.NORMAL:
	set(value):
		if look != value:
			look = value
			emit_changed()
## A rim drawn round the slab in this colour; transparent for none.
@export var rim_color := Color(1, 1, 1, 0):
	set(value):
		if rim_color != value:
			rim_color = value
			emit_changed()

## Multiplies the slab's colours (not the rim).
@export var tint := Color.WHITE:
	set(value):
		if tint != value:
			tint = value
			emit_changed()

## UI units per texel of the slab art.
const TEXEL := 5.0
## Texels round the body (shadow, rim), each end's fixed texels, the
## repeating middle and the stretching middle rows (buttons_hd.py's PAD,
## CAP, TILE, MID).
const PAD := 3
const CAP := 14
const MID := 4
## [body height in texels, file size name], tallest first. A size is used
## once the control is at least MIN_FILL of its body tall.
const SIZES := [[28, "tall"], [18, "short"], [14, "slim"]]
const MIN_FILL := 0.9
const PATH := "res://assets/ui/buttons/slab-%s-%s.png"

## Text on a slab: cream with a thick dark outline (the theme's Button
## colours in data/ui/menu_theme.tres match these).
const TEXT_COLOR := Color(1, 0.94, 0.8)
const TEXT_OUTLINE := Color(0.2, 0.11, 0.04)
const TEXT_OUTLINE_SIZE := 12

static var _textures := {}


## Colours a label that sits on a slab (a panel acting as a button).
static func style_label(label: Label) -> void:
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", TEXT_OUTLINE)
	label.add_theme_constant_override("outline_size", TEXT_OUTLINE_SIZE)


static func _texture(size_name: String, look_name: String) -> Texture2D:
	var key := size_name + look_name
	if not _textures.has(key):
		_textures[key] = load(PATH % [size_name, look_name])
	return _textures[key]


## A slab style with the given look and content margins (left/right,
## top/bottom), for panels built in code.
static func make(look_: Look, margin_x: float, margin_y: float) -> StyleBox:
	var style = load("res://scripts/ui/slab_style.gd").new()
	style.look = look_
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var size_name: String = SIZES[-1][1]
	var body: int = SIZES[-1][0]
	for s: Array in SIZES:
		if rect.size.y >= s[0] * TEXEL * MIN_FILL:
			body = s[0]
			size_name = s[1]
			break
	var outer := rect.grow(PAD * TEXEL)
	var side := Vector2((PAD + CAP) * TEXEL, (body + 2 * PAD - MID) / 2.0 * TEXEL)
	_patch(to_canvas_item, outer, _texture(size_name, LOOK_NAMES[look]), side, tint)
	if rim_color.a > 0.0:
		_patch(to_canvas_item, outer, _texture(size_name, "rim"), side, rim_color)


func _patch(ci: RID, rect: Rect2, tex: Texture2D, side: Vector2, modulate: Color) -> void:
	if tex == null:
		return
	RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), side, side, RenderingServer.NINE_PATCH_TILE_FIT,
		RenderingServer.NINE_PATCH_TILE_FIT, true, modulate)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(PAD * TEXEL)
