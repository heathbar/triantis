@tool
extends StyleBox

enum Piece { PANEL, ROW, TAB, PLAQUE, STRIP, ITEM }

const TEXEL := 5.0
## These numbers come from shop_art.py, which prints them on --install; keep them
## in step.
const PIECES := {
	Piece.PANEL: ["panel", 3, 16, 16, 16, 16],
	Piece.ROW: ["row", 3, 8, 6, 8, 6],
	Piece.ITEM: ["", 3, 8, 6, 8, 6],
	Piece.TAB: ["", 3, 6, 4, 6, 4],
	Piece.PLAQUE: ["plaque", 3, 12, 10, 12, 10],
	Piece.STRIP: ["strip", 2, 6, 4, 6, 4],
}
const LIT := {Piece.TAB: "tab-line"}
const RIM := {Piece.PANEL: "panel-rim", Piece.ITEM: "row-rim", Piece.ROW: "row-rim"}
const PATH := "res://assets/ui/shop/%s.png"
const TRAY_SURFACE := 4
## Each picture has a 1-texel pad (its shadow) round it.
const TRAY_ITEMS := [["tray-eraser", 0.16, false], ["tray-stick", 0.62, true],
	["tray-stick", 0.74, false]]

@export var piece: Piece = Piece.PANEL:
	set(value):
		if piece != value:
			piece = value
			emit_changed()
@export var lit := false:
	set(value):
		if lit != value:
			lit = value
			emit_changed()
@export var tint := Color.WHITE:
	set(value):
		if tint != value:
			tint = value
			emit_changed()
@export var rim_color := Color(1, 1, 1, 0):
	set(value):
		if rim_color != value:
			rim_color = value
			emit_changed()
@export var accent := Color.WHITE:
	set(value):
		if accent != value:
			accent = value
			emit_changed()

static var _textures := {}


static func make(piece_: Piece, margin_x: float, margin_y: float) -> StyleBox:
	var style = load("res://game/ui/chalk_style.gd").new()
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
