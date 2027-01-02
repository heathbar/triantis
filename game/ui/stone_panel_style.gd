@tool
extends StyleBox
## Laid out from a random seed of its own, so panels differ from each other and
## from one game to the next, but a tablet keeps its look while it's on screen,
## even when it changes size. Field marks may cross the text, so there they're
## drawn fainter (FAINT); other decorations keep to the panel's own padding, so
## they never sit under text.

enum Ground {
	AUTO,
	ON,
	OFF,
}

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
## Each control's tablet has its own seed already; this is for telling layouts
## apart on purpose.
@export var variation := 0:
	set(value):
		if variation != value:
			variation = value
			emit_changed()
@export var ground := Ground.AUTO:
	set(value):
		if ground != value:
			ground = value
			emit_changed()
## For panels packed close together (the modifier tiles) or with text just above.
@export var short_grass := false:
	set(value):
		if short_grass != value:
			short_grass = value
			emit_changed()

const Kit := preload("res://game/ui/stone_kit.gd")
const ATLAS: Texture2D = preload("res://assets/ui/panel/stone-kit.png")
const SHADOW: Texture2D = preload("res://assets/ui/panel/stone-shadow.png")
const TEXEL := 5.0
const SMALL_BELOW := 180.0
const MEADOW_MENUS := &"meadow_menus"
const REACH := 20
## Faint enough to read text over.
const FAINT := {"vein": 0.6, "fracture": 0.65, "enclave": 0.7, "pits": 0.6, "streak": 0.75, "damp": 0.85,
	"rust": 0.85, "rust_specks": 0.8, "stria": 0.85}

## A panel that shifts by a few units as its contents change keeps its stone
## exactly.
const NEAR := 2
const RECENT := 8
const CONTROLS := 256

static var _game_seed := randi()
## Keyed by control, not by style, so a button's looks (normal, hover, pressed:
## separate styles, or copies of one) all draw the same stone, as does a style
## swapped for another.
static var _drawn := {}
static var _named := {}


static func make(margin: float, variation := 0) -> StyleBox:
	var style = load("res://game/ui/stone_panel_style.gd").new()
	style.set_content_margin_all(margin)
	style.variation = variation
	return style


## Grass at its foot would be brighter than the dimmed grass round it.
static func floating(margin: float) -> StyleBox:
	var style = make(margin)
	style.ground = Ground.OFF
	return style


## So it reads over the grass. Set as the label's own "normal" style, so fading
## or clicking the label works as before.
static func back_hint(label: RichTextLabel, margin_x := 40.0, margin_y := 14.0) -> RichTextLabel:
	var style := make(0)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	label.add_theme_stylebox_override("normal", style)
	return label


static func in_meadow() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return false
	return tree.current_scene.is_in_group(MEADOW_MENUS)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var small := minf(rect.size.x, rect.size.y) < SMALL_BELOW
	var w := maxi(roundi(rect.size.x / TEXEL), 4)
	var h := maxi(roundi(rect.size.y / TEXEL), 4)
	var grounded := ground == Ground.ON or (ground == Ground.AUTO and in_meadow())
	var safe := [_safe(SIDE_LEFT), _safe(SIDE_TOP), _safe(SIDE_RIGHT), _safe(SIDE_BOTTOM)]
	var key := ["panel", small, variation, grounded, safe, short_grass]
	var entry := layout_for(to_canvas_item, w, h, key,
		func(layout_seed: int) -> Dictionary:
			return _build(layout_seed, w, h, small, grounded, safe, variation, short_grass))
	var layout: Dictionary = entry[3]
	# Stretched so the layout's whole texels fill the rect.
	var t := Vector2(rect.size.x / entry[0], rect.size.y / entry[1])
	var o := rect.position
	var stone_tint: Color = tint * layout["tone"]
	draw_shadow(to_canvas_item, o, t, layout["shadow"], layout["shadow_alpha"])
	draw_ops(to_canvas_item, layout["under"], o, t, Color.WHITE)
	draw_ops(to_canvas_item, layout["body"], o, t, stone_tint)
	draw_ops(to_canvas_item, layout["stone"], o, t, stone_tint)
	if rim_color.a > 0.0:
		draw_ops(to_canvas_item, layout["rim"], o, t, rim_color)
	draw_ops(to_canvas_item, layout["over"], o, t, Color.WHITE)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(REACH * TEXEL)


func _safe(side: Side) -> int:
	return floori(get_content_margin(side) / TEXEL)


## For controls rebuilt while on screen: made again with the same name, a control
## keeps its look.
static func same_stone(control: CanvasItem, name: Variant) -> void:
	_named[control.get_canvas_item().get_id()] = hash([_game_seed, "named", name])
	if _named.size() > CONTROLS:
		_named.erase(_named.keys()[0])


static func layout_for(ci: RID, w: int, h: int, key: Array, build: Callable) -> Array:
	var id := ci.get_id()
	var recent: Array = _drawn.get(id, [])
	_drawn.erase(id)
	_drawn[id] = recent  # Now the latest.
	if _drawn.size() > CONTROLS:
		_drawn.erase(_drawn.keys()[0])
	var entry := recall(recent, w, h, key)
	if entry.is_empty():
		entry = remember(recent, w, h, key, build.call(_named.get(id, hash([_game_seed, id]))))
	return entry


static func recall(recent: Array, w: int, h: int, key: Array) -> Array:
	for i in recent.size():
		var e: Array = recent[i]
		if absi(int(e[0]) - w) <= NEAR and absi(int(e[1]) - h) <= NEAR and e[2] == key:
			if i > 0:
				recent.remove_at(i)
				recent.push_front(e)
			return e
	return []


static func remember(recent: Array, w: int, h: int, key: Array, layout: Dictionary) -> Array:
	var e := [w, h, key, layout]
	recent.push_front(e)
	if recent.size() > RECENT:
		recent.pop_back()
	return e


static func draw_ops(ci: RID, ops: Array, o: Vector2, t: Vector2, modulate: Color) -> void:
	var rid := ATLAS.get_rid()
	var s := float(Kit.ATLAS_SCALE)
	for op: Array in ops:
		var src: Rect2i = op[0]
		var pos: Vector2i = op[1]
		var m := modulate if op.size() < 3 else Color(modulate, modulate.a * float(op[2]))
		RenderingServer.canvas_item_add_texture_rect_region(ci,
			Rect2(o + Vector2(pos) * t, Vector2(src.size) * t),
			rid, Rect2(Vector2(src.position) * s, Vector2(src.size) * s), m, false, true)


static func draw_shadow(ci: RID, o: Vector2, t: Vector2, sh: Rect2, alpha: float) -> void:
	var c := float(Kit.SHADOW_CORNER * Kit.ATLAS_SCALE)
	RenderingServer.canvas_item_add_nine_patch(ci, Rect2(o + sh.position * t, sh.size * t),
		Rect2(Vector2.ZERO, SHADOW.get_size()), SHADOW.get_rid(), Vector2(c, c), Vector2(c, c),
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color(1, 1, 1, alpha))


static func ground_shadow(w: int, h: int, thick: int) -> Rect2:
	var spread: int = Kit.SHADOW_SPREAD
	return Rect2(1 - spread, 1 - spread, w + 2 * spread, h + thick + 2 * spread - 1)


# A layout depends on the tablet's size as little as it can, so a tablet that
# grows or shrinks on screen keeps its stone. Each part draws from its own
# random stream, always the same draws a candidate whether it's used or not.
# Marks sit some way in from one end of their side (or a corner of the field)
# and stay put by it; a longer side just has more of them, in the middle.

const ALONG := 300.0
const SPOT := Vector2(300, 200)
const NOWHERE := Vector2i(-99999, -99999)
## They'd be bare otherwise.
const SMALL_MORE := 3.0


static func _build(layout_seed: int, w: int, h: int, small: bool, grounded: bool, safe: Array,
		variant: int, short: bool) -> Dictionary:
	var k: Dictionary = Kit.SMALL if small else Kit.BIG
	var sd := hash([layout_seed, variant])
	var out := {"under": [], "body": [], "stone": [], "rim": [], "over": []}
	var border: int = k["border"]
	var thick: int = k["thick"]
	var r := _stream(sd, "tone")
	var v := r.randf_range(-0.05, 0.05)
	var warm := r.randf_range(-0.025, 0.04)
	out["tone"] = Color(1 + v + warm, 1 + v, 1 + v - warm)
	var spread: int = Kit.SHADOW_SPREAD
	if grounded:
		out["shadow"] = ground_shadow(w, h, thick)
		out["shadow_alpha"] = 1.0
	else:
		out["shadow"] = Rect2(2 - spread, 3 - spread, w + 2 * spread, h + thick + 2 * spread)
		out["shadow_alpha"] = 0.9
	var lim := []
	for m: int in safe:
		lim.append(maxi(m, border))
	_body(out, k, w, h, lim, small, sd)
	_stone(out, k, w, h, lim, small, sd)
	if grounded:
		add_ground(out, w, h, thick, lim, sd, small or short, not short, not small and not short)
	return out


static func _stream(layout_seed: int, part: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([layout_seed, part])
	return r


## Two draws, always, so it stays by that end when the line's length changes. -1
## when that's past the middle (the other end's spots go there): a longer line
## gets more spots, rather than moving them.
static func _along(r: RandomNumberGenerator, length: float, lo := 0.0, hi := 0.0, reach := ALONG) -> float:
	var from_end := r.randf() < 0.5
	var d := r.randf() * reach
	if d > (length - lo - hi) / 2.0:
		return -1.0
	return length - 1.0 - hi - d if from_end else lo + d


## Four draws, always: see _along().
static func _spot(r: RandomNumberGenerator, f: Rect2i) -> Vector2i:
	var x := _along(r, f.size.x, 0.0, 0.0, SPOT.x)
	var y := _along(r, f.size.y, 0.0, 0.0, SPOT.y)
	if x < 0.0 or y < 0.0:
		return NOWHERE
	return f.position + Vector2i(roundi(x), roundi(y))


static func _per_side(per: float) -> float:
	return per / 100.0 * 2.0 * ALONG


## One draw each, so the first ones are the same however many there are.
static func _segments(r: RandomNumberGenerator, n: int, kinds: int) -> Array:
	var out := []
	var last := -1
	for i in n:
		var m := r.randi() % kinds
		if m == last:
			m = (m + 1) % kinds
		out.append(m)
		last = m
	return out


static func _body(out: Dictionary, k: Dictionary, w: int, h: int, lim: Array, small: bool,
		sd: int) -> void:
	var border: int = k["border"]
	var corner: int = k["corner"]
	var edge: int = k["edge"]
	var margin: int = k["margin"]
	var depth: int = k["depth"]
	var body: Array = out["body"]
	var rim: Array = out["rim"]
	# Kept at the top left, so a bigger field just shows more of it.
	var fs: int = Kit.FIELD_SIZE
	var field := Rect2i(border, border, w - 2 * border, h - 2 * border)
	var r := _stream(sd, "field")
	var tile: Rect2i = Kit.FIELDS[r.randi() % Kit.FIELDS.size()]
	var ox := r.randi_range(0, fs - 1)
	var oy := r.randi_range(0, fs - 1)
	var y := field.position.y
	while y < field.end.y:
		var sy := (oy + y - field.position.y) % fs
		var th := mini(fs - sy, field.end.y - y)
		var x := field.position.x
		while x < field.end.x:
			var sx := (ox + x - field.position.x) % fs
			var tw := mini(fs - sx, field.end.x - x)
			body.append([Rect2i(tile.position + Vector2i(sx, sy), Vector2i(tw, th)), Vector2i(x, y)])
			x += tw
		y += th
	var inner := Rect2i(lim[0], lim[1], w - lim[0] - lim[2], h - lim[1] - lim[3])
	_field(body, field, inner, small, sd)

	var left := mini(corner, w / 2)
	var right := mini(corner, w - left)
	var top := mini(corner, h / 2)
	var bottom := mini(corner, h - top)
	var places := {
		"tl": [Vector2i(-margin, -margin), Rect2i(-margin, -margin, margin + left, margin + top)],
		"tr": [Vector2i(w - corner, -margin), Rect2i(w - right, -margin, right + margin, margin + top)],
		"bl": [Vector2i(-margin, h - corner), Rect2i(-margin, h - bottom, margin + left, bottom + margin)],
		"br": [Vector2i(w - corner, h - corner), Rect2i(w - right, h - bottom, right + margin, bottom + margin)],
	}
	for name: String in places:
		var pieces: Array = k[name]
		var m := _stream(sd, name).randi() % pieces.size()
		var pos: Vector2i = places[name][0]
		var clip: Rect2i = places[name][1]
		_add_clipped(body, pieces[m], pos, clip)
		_add_clipped(rim, k[name + "_rim"][m], pos, clip)

	# Each end in its own order, so they keep their places by their corner when
	# the side's length changes.
	for side: String in ["top", "bottom", "left", "right"]:
		var horizontal := side == "top" or side == "bottom"
		var length := (w if horizontal else h) - 2 * corner
		if length <= 0:
			continue
		var n := length / edge
		var rest := length % edge
		var pieces: Array = k[side]
		var rims: Array = k[side + "_rim"]
		var from_end := _segments(_stream(sd, [side, "end"]), n / 2, pieces.size())
		from_end.reverse()
		var order: Array = _segments(_stream(sd, [side, "start"]), n - n / 2, pieces.size()) \
			+ ([-1] if rest > 0 else []) + from_end
		var a := corner
		for m: int in order:
			var src: Rect2i = pieces[maxi(m, 0)]
			var rim_src: Rect2i = rims[maxi(m, 0)]
			var span := edge
			if m < 0:
				span = rest
				if horizontal:
					src.size.x = rest
					rim_src.size.x = rest
				else:
					src.size.y = rest
					rim_src.size.y = rest
			var pos: Vector2i
			match side:
				"top": pos = Vector2i(a, -margin)
				"bottom": pos = Vector2i(a, h - depth)
				"left": pos = Vector2i(-margin, a)
				_: pos = Vector2i(w - depth, a)
			body.append([src, pos])
			rim.append([rim_src, pos])
			a += span


static func _field(ops: Array, f: Rect2i, inner: Rect2i, small: bool, sd: int) -> void:
	var put := func(d: Array, at: Vector2i, faint: float) -> void:
		if d.is_empty() or at == NOWHERE:
			return
		var box := Rect2i(at - (d[1] as Vector2i), (d[0] as Rect2i).size)
		put_clipped(ops, d, at, f, faint if box.intersection(f).intersects(inner) else 1.0)
	var odds := (0.5 + _stream(sd, "busy").randf_range(0.4, 1.0)) / 1.5
	var count := func(per: float, more: bool) -> float:
		return per * (SMALL_MORE if small and more else 1.0) * 4.0 * SPOT.x * SPOT.y / 10000.0
	var keep := func(r: RandomNumberGenerator, n: float, i: int) -> bool:
		return r.randf() < minf(1.0, n - i) * odds

	var r := _stream(sd, "cloud")
	var n: float = count.call(4.5, false)
	for i in ceili(n):
		var kept: bool = keep.call(r, n, i)
		var group := "cloud" if r.randf() < 0.65 else "stain"
		var at := _spot(r, f)
		var d := _pick(group, r)
		if kept:
			put.call(d, at, 1.0)
	var scatter := func(group: String, per: float) -> void:
		var sr := _stream(sd, group)
		var sn: float = count.call(per, true)
		for i in ceili(sn):
			var kept: bool = keep.call(sr, sn, i)
			var at := _spot(sr, f)
			var d := _pick(group, sr)
			if kept:
				put.call(d, at, FAINT[group])
	scatter.call("vein", 0.42)
	scatter.call("fracture", 0.35)
	if not small:
		scatter.call("enclave", 0.5)
	# Pits weather out where the rain sits: the margins, mostly.
	r = _stream(sd, "pits")
	n = count.call(0.4, true)
	for i in ceili(n):
		var kept: bool = keep.call(r, n, i)
		var spots := []
		for tries in 6:
			spots.append(_spot(r, f))
		var d := _pick("pits", r)
		var at: Vector2i = spots[0]
		if at != NOWHERE and inner.has_point(at):
			for p: Vector2i in spots.slice(1):
				if p != NOWHERE and not inner.has_point(p):
					at = p
					break
		if kept:
			put.call(d, at, FAINT["pits"])
	r = _stream(sd, "streak")
	n = _per_side(0.61)
	for i in ceili(n):
		var kept: bool = keep.call(r, n, i)
		var x := _along(r, f.size.x, 4.0, 4.0)
		var on := kept and x >= 0.0
		var many := r.randi_range(1, 3)
		for j in 3:
			var d := _pick("streak", r)
			if on and j < many:
				put.call(d, Vector2i(f.position.x + roundi(x), f.position.y), FAINT["streak"])
			x += r.randi_range(3, 9)
	r = _stream(sd, "damp")
	n = _per_side(1.09)
	for i in ceili(n):
		var kept: bool = keep.call(r, n, i)
		var x := _along(r, f.size.x)
		var d := _pick("damp", r)
		if kept and x >= 0.0:
			put.call(d, Vector2i(f.position.x + roundi(x), f.end.y - 1), FAINT["damp"])
	# Few and very dark: brown reads as dirt on the menus.
	var sized := func(rr: Rect2i, _a: Vector2i) -> bool:
		return rr.size.x <= f.size.x * 0.6 and rr.size.y <= f.size.y * 0.7
	r = _stream(sd, "rust")
	n = count.call(0.25, false)
	for i in ceili(n):
		var kept: bool = keep.call(r, n, i)
		var at := _spot(r, f)
		var d := _pick("rust", r, sized)
		var specks := r.randf() < 0.4
		var off := Vector2i(r.randi_range(-14, 14), r.randi_range(-8, 8))
		var ds := _pick("rust_specks", r)
		if kept and at != NOWHERE:
			put.call(d, at, FAINT["rust"])
			if specks:
				put.call(ds, at + off, FAINT["rust_specks"])
	scatter.call("rust_specks", 0.1)
	scatter.call("stria", 0.5)


static func put_clipped(ops: Array, d: Array, at: Vector2i, clip: Rect2i, alpha := 1.0) -> void:
	if d.is_empty():
		return
	var r: Rect2i = d[0]
	var pos: Vector2i = at - (d[1] as Vector2i)
	var dest := Rect2i(pos, r.size).intersection(clip)
	if dest.size.x <= 0 or dest.size.y <= 0:
		return
	ops.append([Rect2i(r.position + dest.position - pos, dest.size), dest.position, alpha])


static func _add_clipped(ops: Array, src: Rect2i, pos: Vector2i, clip: Rect2i) -> void:
	var dest := Rect2i(pos, src.size).intersection(clip)
	if dest.size.x <= 0 or dest.size.y <= 0:
		return
	ops.append([Rect2i(src.position + dest.position - pos, dest.size), dest.position])


static func _put(ops: Array, d: Array, at: Vector2i) -> void:
	var r: Rect2i = d[0]
	var anchor: Vector2i = d[1]
	ops.append([r, at - anchor])


## Always one draw from `rng`, whatever fits.
static func _pick(group: String, rng: RandomNumberGenerator, fits := Callable()) -> Array:
	return _choose(group, rng.randi(), fits)


static func _choose(group: String, roll: int, fits := Callable()) -> Array:
	var all: Array = Kit.DECALS[group]
	var ok := []
	for d: Array in all:
		if not fits.is_valid() or fits.call(d[0], d[1]):
			ok.append(d)
	return ok[roll % ok.size()] if not ok.is_empty() else []


static func _edge_point(side: int, along: float, depth: float, w: int, h: int) -> Vector2i:
	match side:
		SIDE_TOP: return Vector2i(roundi(along), roundi(depth))
		SIDE_BOTTOM: return Vector2i(roundi(along), h - 1 - roundi(depth))
		SIDE_LEFT: return Vector2i(roundi(depth), roundi(along))
		_: return Vector2i(w - 1 - roundi(depth), roundi(along))


static func _within(r: Rect2i, a: Vector2i, at: Vector2i, w: int, h: int, lim: Array) -> bool:
	var box := Rect2i(at - a, r.size)
	var inner := Rect2i(lim[0], lim[1], w - lim[0] - lim[2], h - lim[1] - lim[3])
	return not box.intersects(inner)


static func _stone(out: Dictionary, k: Dictionary, w: int, h: int, lim: Array, small: bool,
		sd: int) -> void:
	var ops: Array = out["stone"]
	var border: int = k["border"]
	var sides := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
	var length_of := func(side: int) -> int: return w if side in [SIDE_TOP, SIDE_BOTTOM] else h
	var age := _stream(sd, "age").randf_range(0.6, 1.0)
	# Moss likes the shaded, damp sides (bottom, right; the sun is at the top
	# left), lichen the sunny ones.
	var even := {SIDE_LEFT: 1.0, SIDE_TOP: 1.0, SIDE_RIGHT: 1.0, SIDE_BOTTOM: 1.0}
	var mossy := {SIDE_BOTTOM: 1.71, SIDE_RIGHT: 1.14, SIDE_LEFT: 0.57, SIDE_TOP: 0.57}
	var sunny := {SIDE_TOP: 1.33, SIDE_LEFT: 1.33, SIDE_RIGHT: 0.67, SIDE_BOTTOM: 0.67}

	# Always one draw. Lichen is a crust on the stone, so it never hangs off its
	# edge.
	var stone := Rect2i(0, 0, w, h)
	var try_put := func(r: RandomNumberGenerator, group: String, side: int, along: float, depth: float) -> void:
		var at := _edge_point(side, along, depth, w, h)
		var crust := group.begins_with("lichen")
		var d := _pick(group, r, func(rr: Rect2i, a: Vector2i) -> bool:
			return _within(rr, a, at, w, h, lim) and (not crust
				or (stone.encloses(Rect2i(at - a, rr.size)) and (not small or rr.size.x <= 8))))
		if along >= 0.0 and not d.is_empty():
			_put(ops, d, at)
	# `each` must draw the same, used or not.
	var along_sides := func(part: String, per: float, likes: Dictionary, odds: float, lo: float,
			each: Callable) -> void:
		for side: int in sides:
			var r := _stream(sd, [part, side])
			var n := _per_side(per) * float(likes[side])
			var length: int = length_of.call(side)
			for i in ceili(n):
				var kept := r.randf() < minf(1.0, n - i) * odds
				var along := _along(r, length, lo, lo)
				each.call(r, side, along if kept else -1.0)

	var names := {SIDE_LEFT: "left", SIDE_TOP: "top", SIDE_RIGHT: "right", SIDE_BOTTOM: "bottom"}
	along_sides.call("crack", 0.15 if small else 0.19, even, 1.0, 8.0,
		func(r: RandomNumberGenerator, side: int, along: float) -> void:
			try_put.call(r, "crack_" + names[side], side, along, 0.0))
	if not small:
		along_sides.call("spall", 0.31, even, 1.0, 6.0,
			func(r: RandomNumberGenerator, side: int, along: float) -> void:
				var depth := r.randf_range(1, border - 2)
				try_put.call(r, "spall", side, along, depth))
	var kr := _stream(sd, "lichen kinds")
	var kinds := ["grey", "yellow", "orange", "grey", "yellow"]
	var mine := [kinds[kr.randi() % kinds.size()], kinds[kr.randi() % kinds.size()]]
	along_sides.call("lichen", 1.11 if small else 0.71, sunny, age, 3.0,
		func(r: RandomNumberGenerator, side: int, along: float) -> void:
			var length: int = length_of.call(side)
			var hug := r.randf() < 0.5
			var hug_at := r.randf_range(2, 14)
			if along >= 0.0 and hug:
				along = hug_at if along < length / 2.0 else length - 1 - hug_at
			var group: String = "lichen_" + mine[r.randi() % 2]
			var reach := maxf(1.0, minf(lim[sides.find(side)] - 2.0, border + 2.0))
			var many := r.randi_range(1, 3) if small else r.randi_range(2, 5)
			for j in 5:
				var jitter := r.randf_range(-5, 5)
				var depth := r.randf_range(0.5, reach)
				try_put.call(r, group, side, along + jitter if along >= 0.0 and j < many else -1.0, depth))
	if not small:
		along_sides.call("groove", 0.91, even, age, 10.0,
			func(r: RandomNumberGenerator, side: int, along: float) -> void:
				var vertical := side in [SIDE_LEFT, SIDE_RIGHT]
				try_put.call(r, "groove_v" if vertical else "groove_h", side, along, border + 0.5))
		along_sides.call("moss run", 0.25, mossy, 1.0, 6.0,
			func(r: RandomNumberGenerator, side: int, along: float) -> void:
				var on := along >= 0.0
				var dir := 1.0 if along < length_of.call(side) / 2.0 else -1.0
				var many := r.randi_range(3, 7)
				for j in 7:
					var group := "moss_m" if r.randf() < 0.4 else "moss_s"
					var depth := r.randf_range(0.5, border - 1.5)
					try_put.call(r, group, side, along if on and j < many else -1.0, depth)
					along += r.randf_range(3, 6) * dir)
	along_sides.call("moss", 1.43 if small else 0.91, mossy, age, 4.0,
		func(r: RandomNumberGenerator, side: int, along: float) -> void:
			var group := "moss_s" if small or r.randf() < 0.45 else "moss_m"
			var depth := r.randf_range(0.5, 2.5) if small else r.randf_range(1.5, border - 1.0)
			try_put.call(r, group, side, along, depth)
			if not small:
				var clump := r.randf() < 0.5
				var off := r.randf_range(4, 8) * (1 if r.randf() < 0.5 else -1)
				var depth2 := r.randf_range(1, border - 1.0)
				try_put.call(r, "moss_s", side, along + off if along >= 0.0 and clump else -1.0, depth2))
	var corners := [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]
	var corner_odds := [0.35, 0.5, 0.75, 0.9]
	for ci in 4:
		var r := _stream(sd, ["corner moss", ci])
		if r.randf() > corner_odds[ci] * (0.5 + 0.5 * age):
			continue
		var c: Vector2i = corners[ci]
		var inward := Vector2i(1 if c.x == 0 else -1, 1 if c.y == 0 else -1)
		var at := c + inward * (1 if small else r.randi_range(3, 5))
		for group: String in (["moss_s"] if small else ["moss_l", "moss_m", "moss_s"]):
			var d := _pick(group, r, func(rr: Rect2i, a: Vector2i) -> bool: return _within(rr, a, at, w, h, lim))
			if not d.is_empty():
				_put(ops, d, at)
				break
	if not small:
		for thing: Array in [["leaf", 0.1], ["bits", 0.05], ["critter", 0.019]]:
			along_sides.call(thing[0], thing[1], even, 1.0, 10.0,
				func(r: RandomNumberGenerator, side: int, along: float) -> void:
					var depth := r.randf_range(1, maxf(1.0, lim[sides.find(side)] - 3.0))
					try_put.call(r, thing[0], side, along, depth))


static func add_ground(out: Dictionary, w: int, h: int, thick: int, lim: Array, layout_seed: int,
		small: bool, back_row: bool, side_rows: bool) -> void:
	var under: Array = out["under"]
	var over: Array = out["over"]
	var lush := _stream(layout_seed, "lush").randf_range(0.45, 1.0)
	var foot := h + thick
	var narrower := func(rr: Rect2i, _a: Vector2i) -> bool: return rr.size.x < w
	var r := _stream(layout_seed, "soil")
	var n := _per_side(0.7)
	for i in ceili(n):
		var kept := r.randf() < minf(1.0, n - i)
		var x := _along(r, w)
		var y := foot + r.randi_range(0, 2)
		var d := _pick("soil", r, narrower)
		if kept and x >= 0.0 and not d.is_empty():
			_put(under, d, Vector2i(roundi(x), y))
	for e in 2:
		r = _stream(layout_seed, ["soil end", e])
		var kept := r.randf() < (0.3 if small else 0.5)
		var out_by := r.randi_range(0, 2)
		var up := r.randi_range(0, 10)
		var d := _pick("soil", r, narrower)
		if kept and not d.is_empty():
			_put(under, d, Vector2i(-out_by if e == 0 else w + out_by, foot - up))
	if not small:
		for side: int in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			r = _stream(layout_seed, ["rosette", side])
			var horizontal := side in [SIDE_TOP, SIDE_BOTTOM]
			n = _per_side(0.19)
			for i in ceili(n):
				var kept := r.randf() < minf(1.0, n - i)
				var along := _along(r, w if horizontal else h, 4.0, 4.0)
				var d := _pick("rosette" if r.randf() < 0.5 else "clover", r)
				if not kept or along < 0.0:
					continue
				var a := roundi(along)
				match side:
					SIDE_TOP: _put(under, d, Vector2i(a, -1))
					SIDE_BOTTOM: _put(under, d, Vector2i(a, foot))
					SIDE_LEFT: _put(under, d, Vector2i(0, a))
					_: _put(under, d, Vector2i(w - 1, a))
		r = _stream(layout_seed, "pebbles")
		n = _per_side(0.23)
		for i in ceili(n):
			var kept := r.randf() < minf(1.0, n - i)
			var x := _along(r, w)
			if kept and x >= 0.0:
				_put(under, Kit.DECALS["bits"][3], Vector2i(roundi(x), foot + 2))

	# A slowly varying chance, so growth comes in patches with bare stretches
	# between.
	var tall_front: int = thick + lim[3] - 1  # Front tufts stop below the text.
	var front_groups := ["fringe", "tuft_s", "tuft_m", "tuft_s", "tuft_m", "tuft_xs"] if not small \
		else ["fringe", "tuft_xs", "tuft_xs", "tuft_s"]
	_tuft_row(over, layout_seed, "front", lush, Vector2i(-3, foot), Vector2i(w + 3, foot), 0, 2, front_groups,
		func(_r: Rect2i, a: Vector2i) -> bool: return a.y <= tall_front, 4 if small else 5)
	var back_groups := ["fringe", "tuft_s", "tuft_xs", "tuft_m"] if not small else ["fringe", "tuft_xs"]
	if back_row:
		_tuft_row(over, layout_seed, "back", lush * 0.8, Vector2i(-2, -1), Vector2i(w + 2, -1), -2, 0,
			back_groups, Callable(), 6 if small else 7)
	if side_rows:
		var side_groups := ["tuft_s", "tuft_m", "tuft_xs", "tuft_s"]
		_tuft_row(over, layout_seed, "left", lush * 0.8, Vector2i(-1, 6), Vector2i(-1, foot - 2), -2, 0,
			side_groups, func(rr: Rect2i, a: Vector2i) -> bool: return rr.size.x - a.x - 1 <= lim[0] + 1, 6)
		_tuft_row(over, layout_seed, "right", lush * 0.8, Vector2i(w, 6), Vector2i(w, foot - 2), 0, 2,
			side_groups, func(_r: Rect2i, a: Vector2i) -> bool: return a.x <= lim[2] + 1, 6)
		for e in 2:
			r = _stream(layout_seed, ["clump", e])
			var grow := r.randf() < 0.55 * lush
			var d := _pick("tuft_l", r, func(_r: Rect2i, a: Vector2i) -> bool: return a.y <= tall_front + 4)
			var y := foot + r.randi_range(0, 1)
			if grow and not d.is_empty():
				_put(over, d, Vector2i(-2 if e == 0 else w + 1, y))


## Grown from each end to the middle, each its own stream, so a longer line keeps
## the tufts by its ends.
static func _tuft_row(ops: Array, layout_seed: int, part: String, lush: float, a: Vector2i, b: Vector2i,
		jitter_lo: int, jitter_hi: int, groups: Array, fits: Callable, step: int) -> void:
	var length := maxf((b - a).length(), 1.0)
	for e in 2:
		var from := Vector2(a) if e == 0 else Vector2(b)
		var dir := Vector2(b - a) / length * (1.0 if e == 0 else -1.0)
		var across := Vector2(dir.y, -dir.x).abs()
		var r := _stream(layout_seed, [part, e])
		# Its own stream, drawn as far as the line goes.
		var noise := _stream(layout_seed, [part, e, "levels"])
		var levels := [noise.randf()]
		var s := r.randf_range(0, step)
		while s < length / 2.0:
			var f := s / 24.0
			var i := floori(f)
			while levels.size() < i + 2:
				levels.append(noise.randf())
			var level := lerpf(levels[i], levels[i + 1], smoothstep(0.0, 1.0, f - i))
			var grow := r.randf() < (0.15 + 0.85 * level) * lush
			var group: String = groups[r.randi() % groups.size()]
			var roll := r.randi()
			var jitter := r.randi_range(jitter_lo, jitter_hi)
			if grow:
				var d := _choose(group, roll, fits)
				if d.is_empty():
					d = _choose("fringe", roll, fits)
				if not d.is_empty():
					_put(ops, d, Vector2i((from + dir * s + across * jitter).round()))
			s += r.randf_range(step * 0.6, step * 1.5)
