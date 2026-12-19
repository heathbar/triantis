@tool
extends StyleBox
## A shallow recess carved into a stone panel (scripts/ui/stone_panel_style.gd),
## for rows that sit on one: the Challenges page's rows. See-through, so the
## panel's own stone (and its stains) shows in the bottom of the cut, a little
## darker; lit from the top left like the rest, so the cut's top and left
## walls are in shade and its bottom and right edges catch the light.
##
## Drawn on whole texels (TEXEL UI units, stretched a little to fill the
## rect), with the corners nicked off.

## The bottom of the cut, over the stone: dark and see-through by default;
## a colour in it tints the row (an earned challenge's moss green).
@export var fill := Color(0, 0, 0, 0.28):
	set(value):
		if fill != value:
			fill = value
			emit_changed()
## A thin line round the cut's rim in this colour; transparent for none.
@export var rim_color := Color(1, 1, 1, 0):
	set(value):
		if rim_color != value:
			rim_color = value
			emit_changed()
## False draws nothing (a row used as a heading).
@export var carved := true:
	set(value):
		if carved != value:
			carved = value
			emit_changed()

const TEXEL := 5.0
const SHADE := Color(0.102, 0.125, 0.098)  # the meadow's INK
const LIGHT := Color(0.92, 0.9, 0.81)      # its cream


static func make(margin_x: float, margin_y: float) -> StyleBox:
	var style = load("res://scripts/ui/stone_inset_style.gd").new()
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style


func _draw(ci: RID, rect: Rect2) -> void:
	if not carved:
		return
	var w := maxi(roundi(rect.size.x / TEXEL), 4)
	var h := maxi(roundi(rect.size.y / TEXEL), 4)
	var t := Vector2(rect.size.x / w, rect.size.y / h)
	var o := rect.position
	var px := func(x: int, y: int, cw: int, ch: int, color: Color) -> void:
		RenderingServer.canvas_item_add_rect(ci, Rect2(o + Vector2(x, y) * t, Vector2(cw, ch) * t), color)
	# The bottom of the cut, its corners nicked.
	px.call(1, 0, w - 2, 1, fill)
	px.call(0, 1, w, h - 2, fill)
	px.call(1, h - 1, w - 2, 1, fill)
	# Top and left walls in shade (deeper at the rim), bottom and right lit.
	px.call(1, 0, w - 2, 1, Color(SHADE, 0.55))
	px.call(1, 1, w - 2, 1, Color(SHADE, 0.25))
	px.call(0, 1, 1, h - 2, Color(SHADE, 0.45))
	px.call(1, 2, 1, h - 3, Color(SHADE, 0.2))
	px.call(1, h - 1, w - 2, 1, Color(LIGHT, 0.12))
	px.call(w - 1, 1, 1, h - 2, Color(LIGHT, 0.08))
	if rim_color.a > 0.0:
		px.call(1, -1, w - 2, 1, rim_color)
		px.call(1, h, w - 2, 1, rim_color)
		px.call(-1, 1, 1, h - 2, rim_color)
		px.call(w, 1, 1, h - 2, rim_color)
		px.call(0, 0, 1, 1, rim_color)
		px.call(w - 1, 0, 1, 1, rim_color)
		px.call(0, h - 1, 1, 1, rim_color)
		px.call(w - 1, h - 1, 1, 1, rim_color)
