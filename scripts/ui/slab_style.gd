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
## Mixed into the slab's seed, which picks its weathering (a slightly
## different stone, brown iron staining and striations across it, a chip, a
## hairline crack or a stain by an end). Each button has its own seed (new
## each game, the same for all its looks: StonePanelStyle.layout_for()), so
## this is for telling slabs apart on purpose.
@export var variation := 0:
	set(value):
		if variation != value:
			variation = value
			emit_changed()
## The slab stands in the meadow's grass (the main menu): a contact shadow,
## soil and grass round its foot. Off where buttons sit on a stone board.
@export var grounded := false:
	set(value):
		if grounded != value:
			grounded = value
			emit_changed()

const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const Kit := preload("res://scripts/ui/stone_kit.gd")
## The theme's Button styles vary() copies (focus, the rim alone, isn't).
const VARIED_STYLES := ["normal", "hover", "pressed", "disabled", "hover_pressed"]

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

## How strongly the iron staining and striations show (text sits on them).
const MARKS := 0.9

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


## Gives each of `buttons` its own copies of its slab styles (variation 1,
## 2, ...), standing in the grass if `in_grass`.
static func vary(buttons: Array, in_grass: bool) -> void:
	for i in buttons.size():
		var button: Button = buttons[i]
		for state: String in VARIED_STYLES:
			if not button.has_theme_stylebox(state):
				continue
			var style := button.get_theme_stylebox(state)
			if not ("variation" in style and "grounded" in style):
				continue  # not a slab
			var copy := style.duplicate() as StyleBox
			copy.set("variation", i + 1)
			copy.set("grounded", in_grass)
			button.add_theme_stylebox_override(state, copy)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var o := rect.position
	var w := maxi(roundi(rect.size.x / TEXEL), 4)
	var h := maxi(roundi(rect.size.y / TEXEL), 4)
	var key := ["slab", variation, grounded]
	var entry := StonePanelStyle.layout_for(to_canvas_item, w, h, key,
		func(layout_seed: int) -> Dictionary: return _build(layout_seed, w, h, variation, grounded))
	var layout: Dictionary = entry[3]
	var t := Vector2(rect.size.x / entry[0], rect.size.y / entry[1])
	if grounded and look != Look.PRESSED:
		StonePanelStyle.draw_shadow(to_canvas_item, o, t, layout["shadow"], 0.8)
	StonePanelStyle.draw_ops(to_canvas_item, layout["under"], o, t, Color.WHITE)
	var size_name: String = SIZES[-1][1]
	var body: int = SIZES[-1][0]
	for s: Array in SIZES:
		if rect.size.y >= s[0] * TEXEL * MIN_FILL:
			body = s[0]
			size_name = s[1]
			break
	var outer := rect.grow(PAD * TEXEL)
	var side := Vector2((PAD + CAP) * TEXEL, (body + 2 * PAD - MID) / 2.0 * TEXEL)
	var face_tint: Color = tint * layout["tone"]
	_patch(to_canvas_item, outer, _texture(size_name, LOOK_NAMES[look]), side, face_tint)
	if look != Look.FOCUS:
		# A pressed slab sinks a texel; its marks go with it. A disabled one
		# is washed out and see-through, its marks with it.
		var sunk := Vector2(0, TEXEL) if look == Look.PRESSED else Vector2.ZERO
		var marks := face_tint if look != Look.DISABLED else Color(face_tint, face_tint.a * 0.6)
		StonePanelStyle.draw_ops(to_canvas_item, layout["face"], o + sunk, t, marks)
	if rim_color.a > 0.0:
		_patch(to_canvas_item, outer, _texture(size_name, "rim"), side, rim_color)
	StonePanelStyle.draw_ops(to_canvas_item, layout["over"], o, t, Color.WHITE)


func _patch(ci: RID, rect: Rect2, tex: Texture2D, side: Vector2, modulate: Color) -> void:
	if tex == null:
		return
	RenderingServer.canvas_item_add_nine_patch(ci, rect, Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), side, side, RenderingServer.NINE_PATCH_TILE_FIT,
		RenderingServer.NINE_PATCH_TILE_FIT, true, modulate)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow((StonePanelStyle.REACH if grounded else PAD) * TEXEL)


## A w x h (texels) slab's weathering ("face", "tone") and, `in_grass`, the
## ground round it ("under", "over", "shadow"; empty otherwise). Each part
## from its own stream, marks measured from the slab's ends, so it keeps its
## looks if its width changes (as StonePanelStyle's layouts do).
static func _build(layout_seed: int, w: int, h: int, variant: int, in_grass: bool) -> Dictionary:
	var sd := hash([layout_seed, variant, "slab"])
	var out := {"face": [], "under": [], "over": []}
	var r := StonePanelStyle._stream(sd, "tone")
	var v := r.randf_range(-0.06, 0.06)
	var warm := r.randf_range(-0.03, 0.05)
	out["tone"] = Color(1 + v + warm, 1 + v, 1 + v - warm)
	var face: Array = out["face"]
	# Iron staining and striations are in the stone, so they run anywhere
	# across it (under the label too, a little fainter): brown splotches,
	# rusty specks, a rust bleed, a set of fine lines along the slab, about
	# `per` of each per 100 texels of slab (`low`: in its upper part only).
	# Cut to the face inside its chamfered corners.
	var on_face := Rect2i(2, 1, w - 4, h - 2)
	var across := func(group: String, per: float, low: float, fits: Callable) -> void:
		var ar := StonePanelStyle._stream(sd, group)
		var n := StonePanelStyle._per_side(per)
		for i in ceili(n):
			var kept := ar.randf() < minf(1.0, n - i)
			var x := StonePanelStyle._along(ar, w, 2.0, 2.0)
			var y := 1 + roundi(ar.randf() * (h - 3) * low)
			var d := StonePanelStyle._pick(group, ar, fits)
			if kept and x >= 0.0:
				StonePanelStyle.put_clipped(face, d, Vector2i(roundi(x), y), on_face, MARKS)
	across.call("rust", 1.9, 1.0, func(rr: Rect2i, _a: Vector2i) -> bool:
		return rr.size.x <= 40 and rr.size.y <= h + 6)
	across.call("rust_specks", 0.57, 1.0, Callable())
	across.call("rust_bleed", 0.27, 0.5, Callable())
	across.call("stria", 1.07, 1.0, func(rr: Rect2i, _a: Vector2i) -> bool: return rr.size.x >= 3 * rr.size.y)
	# Chips and cracks keep to the ends (CAP texels), clear of the label.
	var end_at := func(right: bool, inset: float) -> int:
		return roundi(w - 1 - inset) if right else roundi(inset)
	r = StonePanelStyle._stream(sd, "spall")
	var many := r.randi_range(1, 3)
	for i in 3:
		var right := r.randf() < 0.5
		var inset := r.randf_range(3, CAP - 4)
		var y := r.randi_range(3, h - 4)
		var d := StonePanelStyle._pick("spall", r)
		if i < many:
			StonePanelStyle._put(face, d, Vector2i(end_at.call(right, inset), y))
	r = StonePanelStyle._stream(sd, "crack")
	if r.randf() < 0.6:
		var right := r.randf() < 0.5
		var from_top := r.randf() < 0.5
		var inset := r.randf_range(4, CAP - 5)
		var d := StonePanelStyle._pick("crack_top" if from_top else "crack_bottom", r,
			func(rr: Rect2i, _a: Vector2i) -> bool: return rr.size.y <= h / 2 and rr.size.x <= CAP - 2)
		if not d.is_empty():
			StonePanelStyle._put(face, d, Vector2i(end_at.call(right, inset), 0 if from_top else h - 1))
	r = StonePanelStyle._stream(sd, "stain")
	if r.randf() < 0.5:
		var right := r.randf() < 0.5
		var down := r.randf()
		var d := StonePanelStyle._pick("stain", r, func(rr: Rect2i, _a: Vector2i) -> bool:
			return rr.size.x <= 2 * CAP and rr.size.y <= h)
		if not d.is_empty():
			var rr: Rect2i = d[0]
			face.append([rr, Vector2i(w - rr.size.x if right else 0, roundi(down * maxi(0, h - rr.size.y)))])
	if in_grass:
		out["shadow"] = StonePanelStyle.ground_shadow(w, h, PAD - 1)
		StonePanelStyle.add_ground(out, w, h, PAD - 1, [CAP / 2, 3, CAP / 2, 4], sd, true, false, true)
	return out
