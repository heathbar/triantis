@tool
extends StyleBox
## The menus' board (panel) background: a dark carved stone tablet that goes
## with the granite slab buttons (scripts/ui/slab_style.gd). Art from
## pixel-art/meadow/panel_hd.py, installed in assets/ui/panel/ at 5 UI units
## per texel.
##
## Used by the menu theme's PanelContainer style (data/ui/menu_theme.tres),
## so the title screen's boards, the pause menu, the controls diagram and the
## custom game page, and by the character select cards and modifier tiles,
## which tint it and put a coloured rim round it.
##
## Also behind the menus' controls hints (back_hint), in its small version.
##
## A nine-patch: the corners are drawn once, the middle
## repeats both ways. A rect too short (or narrow) for the big corners gets
## the small tablet (smaller corners, narrower band). The drop shadow and the rim are drawn outside the
## control's rect (PAD texels each side).

## Multiplies the tablet's colours (not the rim): e.g. darker for an empty
## character slot or a modifier that's off, a squad's colour mixed in.
@export var tint := Color.WHITE:
	set(value):
		if tint != value:
			tint = value
			emit_changed()
## A rim round the tablet in this colour; transparent for none.
@export var rim_color := Color(1, 1, 1, 0):
	set(value):
		if rim_color != value:
			rim_color = value
			emit_changed()

const TEXEL := 5.0
## panel_hd.py's PAD and CORNER.
const PAD := 3
const CORNER := 18
const PANEL := preload("res://assets/ui/panel/panel.png")
const RIM := preload("res://assets/ui/panel/panel-rim.png")
## panel_hd.py's SMALL_CORNER, and its small tablet.
const SMALL_CORNER := 8
const SMALL_PANEL := preload("res://assets/ui/panel/panel-small.png")
const SMALL_RIM := preload("res://assets/ui/panel/panel-small-rim.png")


## A tablet with every content margin `margin`, for panels built in code.
static func make(margin: float) -> StyleBox:
	var style = load("res://scripts/ui/stone_panel_style.gd").new()
	style.set_content_margin_all(margin)
	return style


## Puts the small dark tablet behind a line of controls hints (a
## ButtonPrompts label), so it reads over the grass. Set as the label's own
## "normal" style, so fading or clicking the label works as before.
static func back_hint(label: RichTextLabel, margin_x := 40.0, margin_y := 14.0) -> RichTextLabel:
	var style := make(0)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	label.add_theme_stylebox_override("normal", style)
	return label


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var outer := rect.grow(PAD * TEXEL)
	var small := minf(rect.size.x, rect.size.y) < 2 * CORNER * TEXEL
	var corner := SMALL_CORNER if small else CORNER
	_patch(to_canvas_item, outer, SMALL_PANEL if small else PANEL, corner, tint)
	if rim_color.a > 0.0:
		_patch(to_canvas_item, outer, SMALL_RIM if small else RIM, corner, rim_color)


func _patch(ci: RID, rect: Rect2, tex: Texture2D, corner: int, modulate: Color) -> void:
	var side := Vector2.ONE * (PAD + corner) * TEXEL
	RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), side, side, RenderingServer.NINE_PATCH_TILE_FIT,
		RenderingServer.NINE_PATCH_TILE_FIT, true, modulate)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(PAD * TEXEL)
