@tool
extends StyleBox
## The shop's chalkboard look (scripts/ui/shop.gd): a pine-framed slate board
## for each player's column, chalk-ruled item rows, a chalk box round the
## chosen row (no fill behind it), chalked-in price tags, a plank sign behind
## the SHOP title and slate strips for the hint and the countdown. Every
## pixel is solid (or a hard drop shadow), so nothing looks see-through.
##
## Photo-real pixel art from pixel-art/shop-menu-options/shop_art.py (its
## "chalk" look), installed in assets/ui/shop/ at 5 UI units per texel.
##
## Each piece is a nine-patch: its edges are drawn once, the middles repeat
## (whole tiles, stretched a little to fit). The pad round each piece (drop
## shadow, rim, the tag's string) is drawn outside the control's rect.

enum Piece { PANEL, ROW, TAB, PLAQUE, STRIP, TAG }

const TEXEL := 5.0
## Per piece: file name, then pad, left, top, right and bottom edges in
## texels (shop_art.py's Patch geometry; it prints them on --install).
const PIECES := {
	Piece.PANEL: ["panel", 3, 16, 16, 16, 16],
	Piece.ROW: ["row", 2, 8, 6, 8, 6],
	Piece.TAB: ["tab", 1, 4, 4, 4, 4],
	Piece.PLAQUE: ["plaque", 3, 12, 10, 12, 10],
	Piece.STRIP: ["strip", 2, 6, 4, 6, 4],
	Piece.TAG: ["tag", 1, 7, 3, 2, 3],
}
## The picture a piece shows when `lit`: the active tab chalked in (tinted
## with the player's colour).
const LIT := {Piece.TAB: "tab-active"}
## A white rim, tinted rim_color: round the board (the player's colour, full
## once they're ready) and the chalk box round a row.
const RIM := {Piece.PANEL: "panel-rim", Piece.ROW: "row-rim"}
const PATH := "res://assets/ui/shop/%s.png"

@export var piece: Piece = Piece.PANEL:
	set(value):
		if piece != value:
			piece = value
			emit_changed()
## Shows the piece's LIT picture (if it has one).
@export var lit := false:
	set(value):
		if lit != value:
			lit = value
			emit_changed()
## Multiplies the picture's colours (not the rim).
@export var tint := Color.WHITE:
	set(value):
		if tint != value:
			tint = value
			emit_changed()
## The rim's colour (pieces with a RIM); transparent for none.
@export var rim_color := Color(1, 1, 1, 0):
	set(value):
		if rim_color != value:
			rim_color = value
			emit_changed()

static var _textures := {}


## A `piece` style with content margins `margin_x` (left and right) and
## `margin_y` (top and bottom), for panels built in code.
static func make(piece_: Piece, margin_x: float, margin_y: float) -> StyleBox:
	var style = load("res://scripts/ui/chalk_style.gd").new()
	style.piece = piece_
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style


static func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(PATH % file)
	return _textures[file]


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var g: Array = PIECES[piece]
	var pad: float = g[1]
	var outer := rect.grow(pad * TEXEL)
	var top_left := Vector2(pad + g[2], pad + g[3]) * TEXEL
	var bottom_right := Vector2(pad + g[4], pad + g[5]) * TEXEL
	var file: String = LIT[piece] if lit and LIT.has(piece) else g[0]
	_patch(to_canvas_item, outer, _texture(file), top_left, bottom_right, tint)
	if RIM.has(piece) and rim_color.a > 0.0:
		_patch(to_canvas_item, outer, _texture(RIM[piece]), top_left, bottom_right, rim_color)


func _patch(ci: RID, rect: Rect2, tex: Texture2D, top_left: Vector2, bottom_right: Vector2,
		modulate: Color) -> void:
	if tex == null:
		return
	RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), top_left, bottom_right, RenderingServer.NINE_PATCH_TILE_FIT,
		RenderingServer.NINE_PATCH_TILE_FIT, true, modulate)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(PIECES[piece][1] * TEXEL)
