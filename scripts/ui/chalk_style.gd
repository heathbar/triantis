@tool
extends StyleBox
## The shop's chalkboard look (scripts/ui/shop.gd; the Class Mod picker,
## scripts/class_mods/class_mod_picker.gd, has it too): a pine-framed slate board
## for each player's column with a chalk tray along the bottom (an eraser and
## a stick of chalk in the player's colour on it), item rows with a chalk box
## round the chosen one (nothing behind it), tab names with the active one
## underlined in chalk, chalk-ruled MODS cards, a plank sign behind the SHOP
## title and slate strips for the hint and the countdown. The chalk is a
## little see-through and uneven, like real chalk; the boards and wood are
## solid. (Dot leaders, prices and SOLD strikes: chalk_leader.gd.)
##
## Photo-real pixel art from pixel-art/shop-menu-options/shop_art.py (its
## "chalk-soft" look), installed in assets/ui/shop/ at 5 UI units per texel.
##
## Each piece is a nine-patch: its edges are drawn once, the middles repeat
## (whole tiles, stretched a little to fit). The pad round each piece (drop
## shadow, rim) is drawn outside the control's rect.

enum Piece { PANEL, ROW, TAB, PLAQUE, STRIP, ITEM }

const TEXEL := 5.0
## Per piece: file name ("" for none), then pad, left, top, right and bottom
## edges in texels (shop_art.py's Patch geometry; it prints them on
## --install). ROW: a MODS card, chalk rule under it. ITEM: a shop row, no
## rule (its dot leaders do that job), just the chalk box when chosen.
const PIECES := {
	Piece.PANEL: ["panel", 3, 16, 16, 16, 16],
	Piece.ROW: ["row", 3, 8, 6, 8, 6],
	Piece.ITEM: ["", 3, 8, 6, 8, 6],
	Piece.TAB: ["", 3, 6, 4, 6, 4],
	Piece.PLAQUE: ["plaque", 3, 12, 10, 12, 10],
	Piece.STRIP: ["strip", 2, 6, 4, 6, 4],
}
## The picture a piece shows when `lit`: the active tab's chalk underline
## (tinted with the player's colour).
const LIT := {Piece.TAB: "tab-line"}
## A white rim, tinted rim_color: round the board (the player's colour, full
## once they're ready) and the chalk box round a row or card.
const RIM := {Piece.PANEL: "panel-rim", Piece.ITEM: "row-rim", Piece.ROW: "row-rim"}
const PATH := "res://assets/ui/shop/%s.png"
## The board's chalk tray (the bottom TRAY texels of a PANEL): things lie
## on its top, whose last row is TRAY_SURFACE texels up from the bottom.
const TRAY_SURFACE := 4
## Lying on the tray: [file, where along the board (0..1), tinted by
## `accent`]. Each picture has a 1-texel pad (its shadow) round it.
const TRAY_ITEMS := [["tray-eraser", 0.16, false], ["tray-stick", 0.62, true],
	["tray-stick", 0.74, false]]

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
## A PANEL's stick of coloured chalk on the tray (the player's colour).
@export var accent := Color.WHITE:
	set(value):
		if accent != value:
			accent = value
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
	if not file.is_empty():
		_patch(to_canvas_item, outer, _texture(file), top_left, bottom_right, tint)
	if RIM.has(piece) and rim_color.a > 0.0:
		_patch(to_canvas_item, outer, _texture(RIM[piece]), top_left, bottom_right, rim_color)
	# Over the rim: things lie in front of the line where the slate stops.
	if piece == Piece.PANEL:
		_draw_tray(to_canvas_item, rect)


## The eraser and chalk on the board's tray, on the texel grid.
func _draw_tray(ci: RID, rect: Rect2) -> void:
	var surface := rect.end.y - TRAY_SURFACE * TEXEL
	for item: Array in TRAY_ITEMS:
		var tex := _texture(item[0])
		if tex == null:
			continue
		var size := tex.get_size()
		var x := rect.position.x + snappedf(rect.size.x * item[1], TEXEL)
		# The picture's body sits on the surface; its pad (shadow) round it.
		var at := Vector2(x - TEXEL, surface - size.y + TEXEL)
		RenderingServer.canvas_item_add_texture_rect(ci, Rect2(at, size), tex.get_rid(), false,
			accent if item[2] else Color.WHITE)


func _patch(ci: RID, rect: Rect2, tex: Texture2D, top_left: Vector2, bottom_right: Vector2,
		modulate: Color) -> void:
	if tex == null:
		return
	RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), top_left, bottom_right, RenderingServer.NINE_PATCH_TILE_FIT,
		RenderingServer.NINE_PATCH_TILE_FIT, true, modulate)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(PIECES[piece][1] * TEXEL)
