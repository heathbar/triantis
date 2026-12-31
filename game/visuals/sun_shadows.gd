@tool
extends RefCounted
## Shadows on the ground, in every act (ActTheme.SUNLIT). There is one sun, at
## the top left, the light painted into the act's art, so every shadow falls
## down and to the right, in the act's shade, and is as long as its caster is
## tall:
##   walls, hedges and shops   wall_shadows(): one shadow for all of them, so
##                             two that touch or stand close don't darken the
##                             same ground twice
##   players and enemies       actor_shadow(): a blob from their feet, a
##                             little longer the taller they are
##   fish                      draw_swimmer(): their own shape, under them
##   what's seen from above    from_above(): its own outline
##   block pictures, fences    drawn with their art, at the same slant
##                             (block-shadow-2a.png ..., fence-shadow-1.png,
##                             fence-side-shadow-1.png in
##                             assets/<theme>/environment, made by
##                             pixel-art/<theme>/cast_shadows.py), by the
##                             block itself (braid_block.gd)
##
## Everything is on whole world pixels, and drawn once, not every frame.

## How far a wall's shadow reaches, down and right alike (the sun is 45
## degrees round): about 3/4 of how tall it looks.
const STONE_REACH := 11
const HEDGE_REACH := 13
const SHOP_REACH := 24

## Wall shadows: [how much shorter than the reach, px it draws in at each
## side, alpha], laid over one another, so the outer edge is soft: a paler rim
## RIM px wide. (A hedge's edge is drawn over it: wall-shadow-1.png, made for
## these numbers by cast_shadows.py.) The last is the darkest strip, FOOT px
## right at the foot of the wall whatever its reach.
const RIM := 2
const FOOT := 3
const AT_FOOT := -1
const WALL_LAYERS := [[0, 0, 0.22], [RIM, 1, 0.36], [AT_FOOT, 0, 0.2]]

## Wall shadows are cut into squares this big, so those off screen are skipped.
const CHUNK := 512

## Two walls closer together than this (px) are one wall with a crack in it: no
## edge of theirs is lit there, and nothing grows. (Beside a lane's edge or a
## prop, plants hide such a gap.)
const CRACK := 2.0

## Things seen from straight above that turn about (the Crusher, a drone):
## their own outline, at each of these shares of how far their shadow falls and
## at that alpha, laid over one another.
const ABOVE_LAYERS := [[0.5, 0.42], [1.0, 0.26]]

## How far right and down a shadow runs for each px its caster is tall (the
## props' art has the same: SLANT in pixel-art/shadows_common.py).
const SLANT := Vector2(0.55, 0.34)
## Actors: how dark their shadow is at the feet and at its far end.
const ACTOR_ALPHA := 0.64
const ACTOR_FAR_ALPHA := 0.32
## ...and how much narrower it is there.
const ACTOR_NARROWS := 0.35

## Fish: their shadow is their shape at this much of its height, as it lies on
## the ground, darker in the middle: [how much bigger or smaller, alpha], laid
## over one another.
const SWIMMER_FLAT := 0.42
const SWIMMER_LAYERS := [[Vector2(1.07, 1.4), 0.14], [Vector2(1.0, 1.0), 0.22], [Vector2(0.84, 0.66), 0.28]]

## Figure size -> [ImageTexture (white), its top-left from the feet]
## (actor_shadow).
static var _actor_art := {}


## Draws rectangles of shadow: [Rect2, alpha] each.
class Shade extends Node2D:
	var rects: Array = []
	var color := Color.BLACK

	func _draw() -> void:
		for r: Array in rects:
			draw_rect(r[0], Color(color, r[1]))


## Lights the walls under `root` (a level or map) as one scene: works out
## which of their edges are open ground, and casts one shadow for all of them
## (replacing the last one, so call it again when a wall is added). `blocks`:
## BraidBlocks, in any order; `shops`: buildings, drawn by themselves, as
## [Rect2, reach], or with a reach of 0 for things that only stand against a
## wall (a door). `beyond`: rectangles with no ground at all, where nothing
## grows and no shadow falls (outside()). Rectangles are in root's space.
static func light_walls(root: Node2D, blocks: Array, shops: Array, color: Color, z: int, beyond := []) -> void:
	var rects: Array[Rect2] = []
	var cracks: Array[bool] = []  # (is it one that can have a CRACK?)
	var casters := []
	var walls := []  # [block, its index in rects]
	for block: Node2D in blocks:
		if not block.visible:
			continue
		var r := Rect2(block.get_relative_transform_to_parent(root).origin.round(), block.size)
		var plain: bool = block.style == "wall" and block.variant == 1
		if plain:
			casters.append([r, block.shadow_reach()])
			block.own_shadow = false
		walls.append([block, rects.size()])
		rects.append(r)
		cracks.append(plain and not block.lane_wall)
	for s: Array in shops:
		rects.append(s[0])
		if s[1] > 0:
			casters.append(s)
	rects.append_array(beyond)
	cracks.resize(rects.size())
	# Which rectangles are near which: by CHUNK squares.
	var near := {}
	for i in rects.size():
		for key in _chunks(rects[i].grow(CRACK)):
			if not near.has(key):
				near[key] = PackedInt32Array()
			near[key].append(i)
	for w: Array in walls:
		w[0].open_edges = _open_edges(w[1], rects, cracks, near)
	clear_walls(root)
	for shade in wall_shadows(casters, color, z, beyond):
		root.add_child(shade, false, Node.INTERNAL_MODE_BACK)


## The parts of `area` that none of the rectangles `ground` covers, as
## rectangles that don't overlap: past the edges of a map.
static func outside(area: Rect2, ground: Array) -> Array[Rect2]:
	var breaks := {area.position.y: true, area.end.y: true}
	for r: Rect2 in ground:
		breaks[clampf(r.position.y, area.position.y, area.end.y)] = true
		breaks[clampf(r.end.y, area.position.y, area.end.y)] = true
	var rows := breaks.keys()
	rows.sort()
	var out: Array[Rect2] = []
	for k in rows.size() - 1:
		var top: float = rows[k]
		var tall: float = rows[k + 1] - top
		var covered: Array[Vector2] = []
		for r: Rect2 in ground:
			if r.position.y <= top and r.end.y > top:
				covered.append(Vector2(r.position.x, r.end.x))
		covered.sort()
		var from := area.position.x
		for c in covered:
			if minf(c.x, area.end.x) > from:
				out.append(Rect2(from, top, minf(c.x, area.end.x) - from, tall))
			from = maxf(from, c.y)
		if area.end.x > from:
			out.append(Rect2(from, top, area.end.x - from, tall))
	return out


## Takes away the shadow light_walls gave `root`, if any.
static func clear_walls(root: Node2D) -> void:
	for child in root.get_children(true):
		if child is Shade:
			root.remove_child(child)
			child.queue_free()


## The CHUNK squares `r` touches.
static func _chunks(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cy in range(floori(r.position.y / CHUNK), ceili(r.end.y / CHUNK)):
		for cx in range(floori(r.position.x / CHUNK), ceili(r.end.x / CHUNK)):
			out.append(Vector2i(cx, cy))
	return out


## The `deep` px just outside `r`'s edge.
static func _beside(r: Rect2, side: Side, deep: float) -> Rect2:
	match side:
		SIDE_TOP: return Rect2(r.position.x, r.position.y - deep, r.size.x, deep)
		SIDE_BOTTOM: return Rect2(r.position.x, r.end.y, r.size.x, deep)
		SIDE_LEFT: return Rect2(r.position.x - deep, r.position.y, deep, r.size.y)
	return Rect2(r.end.x, r.position.y, deep, r.size.y)


## Rectangle `index`'s edges with nothing against them: Side -> [Vector2(from,
## to), ...] along each, from its corner. `cracks`: see CRACK.
static func _open_edges(index: int, rects: Array[Rect2], cracks: Array[bool], near: Dictionary) -> Dictionary:
	var r := rects[index]
	var out := {}
	for side: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		var strip := _beside(r, side, 1.0)
		var flat := side == SIDE_TOP or side == SIDE_BOTTOM
		var covered: Array[Vector2] = []
		for key in _chunks(strip):
			for i: int in near.get(key, PackedInt32Array()):
				var o := rects[i].intersection(_beside(r, side, CRACK) if cracks[i] and cracks[index] else strip)
				if i != index and o.has_area():
					covered.append(Vector2(o.position.x, o.end.x) if flat else Vector2(o.position.y, o.end.y))
		covered.sort()
		var from := strip.position.x if flat else strip.position.y
		var zero := from
		var end := strip.end.x if flat else strip.end.y
		var open: Array[Vector2] = []
		for c in covered:
			if c.x > from:
				open.append(Vector2(from - zero, c.x - zero))
			from = maxf(from, c.y)
		if end > from:
			open.append(Vector2(from - zero, end - zero))
		out[side] = open
	return out


## The shadow of every caster ([Rect2 on the ground, reach in px]) as one, in
## Shade nodes that draw at `z` whatever they're added to (their rectangles
## are in the casters' space). None falls on `beyond` (see light_walls).
static func wall_shadows(casters: Array, color: Color, z: int, beyond := []) -> Array[Node2D]:
	var chunks := {}  # Vector2i -> [the casters whose shadow falls in it, the holes in it]
	for c: Array in casters:
		for key in _chunks(c[0].grow_individual(0, 0, c[1], c[1])):
			if not chunks.has(key):
				chunks[key] = [[], []]
			chunks[key][0].append(c)
	for hole: Rect2 in beyond:
		for key in _chunks(hole):
			if chunks.has(key):
				chunks[key][1].append(_box(hole))
	var out: Array[Node2D] = []
	for key: Vector2i in chunks:
		var shade := Shade.new()
		shade.name = "WallShadow"
		shade.color = color
		shade.z_as_relative = false
		shade.z_index = z
		shade.rects = shade_rects(chunks[key][0], Rect2i(key * CHUNK, Vector2i(CHUNK, CHUNK)), chunks[key][1])
		out.append(shade)
	return out


## The part of the casters' shadow (see wall_shadows) that falls in `window`, and
## not on `holes` (_box), as [Rect2, alpha] each: for a wall that draws its own.
static func shade_rects(casters: Array, window: Rect2i, holes := []) -> Array:
	var boxes: Array[Vector4i] = []
	for c: Array in casters:
		boxes.append(_box(c[0]))
	var out := []
	for layer: Array in WALL_LAYERS:
		var reaches := PackedInt32Array()
		for c: Array in casters:
			reaches.append(mini(FOOT, c[1]) if layer[0] == AT_FOOT else maxi(int(c[1]) - layer[0], 0))
		for r in _union(boxes, reaches, holes, window, layer[1]):
			out.append([Rect2(r), layer[2]])
	return out


## `r` as whole px: x0, y0, x1, y1.
static func _box(r: Rect2) -> Vector4i:
	return Vector4i(Vector2i(r.position).x, Vector2i(r.position).y, Vector2i(r.end).x, Vector2i(r.end).y)


## The ground in `window` that the shadows of `boxes` cover, each reaching its
## `reaches` px, drawn in `inset` px at both sides and none of it on `holes`,
## as rectangles that don't overlap.
static func _union(boxes: Array[Vector4i], reaches: PackedInt32Array, holes: Array, window: Rect2i,
		inset: int) -> Array[Rect2i]:
	# Between these rows nothing changes from one row to the next.
	var breaks := {window.position.y: true, window.end.y: true}
	for i in boxes.size():
		for k in reaches[i] + 1:
			breaks[boxes[i].y + k] = true
			breaks[boxes[i].w + k] = true
	for hole: Vector4i in holes:
		breaks[hole.y] = true
		breaks[hole.w] = true
	var rows := breaks.keys()
	rows.sort()
	var out: Array[Rect2i] = []
	var last := PackedInt32Array()  # the row above's spans: from, to, from, to...
	var last_from := 0
	for y: int in rows:
		if y < window.position.y or y > window.end.y:
			continue
		var spans := PackedInt32Array()
		if y < window.end.y:
			spans = _row_spans(boxes, reaches, holes, y, window, inset)
		if spans != last:
			for k in range(0, last.size(), 2):
				out.append(Rect2i(last[k], last_from, last[k + 1] - last[k], y - last_from))
			last = spans
			last_from = y
	return out


## Where row `y` is in shadow: from, to, from, to... left to right.
static func _row_spans(boxes: Array[Vector4i], reaches: PackedInt32Array, holes: Array, y: int, window: Rect2i,
		inset: int) -> PackedInt32Array:
	var found: Array[Vector2i] = []
	for i in boxes.size():
		var b := boxes[i]
		# The caster slid `t` px down and right covers this row for t in t0..t1.
		var t0 := maxi(0, y - b.w + 1)
		var t1 := mini(reaches[i], y - b.y)
		if t0 <= t1:
			found.append(Vector2i(b.x + t0, b.z + t1))
	found.sort()
	# Overlapping and touching ones joined up.
	var joined: Array[Vector2i] = []
	for s in found:
		if not joined.is_empty() and s.x <= joined[-1].y:
			joined[-1].y = maxi(joined[-1].y, s.y)
		else:
			joined.append(s)
	var gaps: Array[Vector2i] = []
	for hole: Vector4i in holes:
		if hole.y <= y and y < hole.w:
			gaps.append(Vector2i(hole.x, hole.z))
	gaps.sort()
	var out := PackedInt32Array()
	for s in joined:
		var a := maxi(s.x + inset, window.position.x)
		var b := mini(s.y - inset, window.end.x)
		for gap in gaps:
			if gap.y <= a or gap.x >= b:
				continue
			if gap.x > a:
				out.append(a)
				out.append(gap.x)
			a = gap.y
		if b > a:
			out.append(a)
			out.append(b)
	return out


## The shadow of something seen from straight above, which falls `reach` px down
## and right alike, in `color`: [how far off to draw its outline (on screen: turn
## it back for something drawn turned), in what colour], for each of them.
static func from_above(reach: float, color: Color) -> Array:
	return ABOVE_LAYERS.map(func(layer: Array) -> Array:
		return [Vector2(reach, reach) * layer[0], Color(color, layer[1])])


## An actor's shadow for a figure `size` px big: [texture, its top-left
## corner from the middle of the figure's feet]. A soft-edged ellipse round
## the feet that runs down and right and fades as it goes. White: draw it in
## the act's ink.
static func actor_shadow(size: Vector2i) -> Array:
	# (Sizes that differ by a pixel, one animation's frames, share one.)
	var key := Vector2i(ceili(size.x / 2.0) * 2, ceili(size.y / 2.0) * 2)
	if not _actor_art.has(key):
		_actor_art[key] = _make_actor_shadow(key)
	return _actor_art[key]


## Draws a fish's shadow on `canvas`: the shape `sprite` shows now, turned as
## it is, lying flat on the ground `away` from under its middle. `feet`: its
## opaque rectangle, in canvas's space.
static func draw_swimmer(canvas: Node2D, sprite: Sprite2D, feet: Rect2, away: Vector2, color: Color) -> void:
	var rect := sprite.get_rect()
	var middle := rect.get_center()
	var at := Vector2(sprite.position.x + middle.x, feet.end.y).round() + away
	for layer: Array in SWIMMER_LAYERS:
		var big: Vector2 = layer[0]
		canvas.draw_set_transform_matrix(Transform2D(0.0, Vector2(big.x, big.y * SWIMMER_FLAT), 0.0, at)
			* Transform2D(sprite.rotation, Vector2(-1.0 if sprite.flip_h else 1.0, 1.0), 0.0, Vector2.ZERO)
			* Transform2D(0.0, -middle))
		canvas.draw_texture(sprite.texture, rect.position, Color(color, layer[1]))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## The shadow is an ellipse slid from the feet to where the head's shadow
## falls, narrowing and fading as it goes. Each pixel gets the darkest it ever
## is under it, worked out directly: sizes turn up in the middle of a fight,
## so this has to be quick.
static func _make_actor_shadow(size: Vector2i) -> Array:
	var rx := maxf(size.x * 0.45, 3.0)
	var ry := maxf(rx * 0.42, 2.0)
	var fall := SLANT * maxf(size.y, 1.0)
	var corner := Vector2i((-Vector2(rx, ry) - Vector2(2, 2)).floor())
	var far := Vector2i((fall + Vector2(rx, ry) + Vector2(2, 2)).ceil())
	var width := far.x - corner.x
	var height := far.y - corner.y
	var data := PackedByteArray()
	data.resize(width * height * 4)
	data.fill(255)
	# With x squeezed by this much the ellipse is a circle `ry` round; it goes
	# `run` px along (ax, ay) and loses `loss` px of its radius on the way.
	var squeeze := ry / rx
	var run := Vector2(fall.x * squeeze, fall.y).length()
	var ax := fall.x * squeeze / run
	var ay := fall.y / run
	var loss := minf(ry * ACTOR_NARROWS, run * 0.9)
	var span := run * run - loss * loss
	var lean := loss / sqrt(span)
	var core := ry - 1.04  # (this far in it's fully dark)
	var i := 0
	for py in height:
		var y := corner.y + py + 0.5
		for px in width:
			var x := (corner.x + px + 0.5) * squeeze
			var along := x * ax + y * ay
			var off := absf(x * ay - y * ax)
			# How far along the circle covers the pixel best, and by how much.
			var t := clampf((along - off * lean) / run, 0.0, 1.0)
			var gap := along - run * t
			var inside := clampf((ry - loss * t - sqrt(gap * gap + off * off)) / 1.6 + 0.35, 0.0, 1.0)
			data[i + 3] = 0
			if inside > 0.0:
				if inside >= 1.0:
					# It was darkest before that: when the circle first got there.
					var b := along * run - core * loss
					var c := along * along + off * off - core * core
					t = maxf((b - sqrt(maxf(b * b - span * c, 0.0))) / span, 0.0)
				data[i + 3] = roundi(inside * lerpf(ACTOR_ALPHA, ACTOR_FAR_ALPHA, t) * 255.0)
			i += 4
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return [ImageTexture.create_from_image(image), Vector2(corner)]
