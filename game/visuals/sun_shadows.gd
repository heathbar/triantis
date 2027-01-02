@tool
extends RefCounted
## One shadow for all the walls, so two that touch or stand close don't darken
## the same ground twice. Drawn once, not every frame.

const STONE_REACH := 11
const HEDGE_REACH := 13
const SHOP_REACH := 24

## Laid over one another, so the outer edge is soft. wall-shadow-1.png is made
## for these numbers by cast_shadows.py; keep them in step.
const RIM := 2
const FOOT := 3
const AT_FOOT := -1
const WALL_LAYERS := [[0, 0, 0.22], [RIM, 1, 0.36], [AT_FOOT, 0, 0.2]]

## So those off screen are skipped.
const CHUNK := 512

## Plants would hide such a gap beside a lane's edge or a prop, so it only counts
## between walls.
const CRACK := 2.0

const ABOVE_LAYERS := [[0.5, 0.42], [1.0, 0.26]]

## SLANT in pixel-art/shadows_common.py is the same; keep them in step.
const SLANT := Vector2(0.55, 0.34)
const ACTOR_ALPHA := 0.64
const ACTOR_FAR_ALPHA := 0.32
const ACTOR_NARROWS := 0.35

const SWIMMER_FLAT := 0.42
const SWIMMER_LAYERS := [[Vector2(1.07, 1.4), 0.14], [Vector2(1.0, 1.0), 0.22], [Vector2(0.84, 0.66), 0.28]]

static var _actor_art := {}


class Shade extends Node2D:
	var rects: Array = []
	var color := Color.BLACK

	func _draw() -> void:
		for r: Array in rects:
			draw_rect(r[0], Color(color, r[1]))


static func light_walls(root: Node2D, blocks: Array, shops: Array, color: Color, z: int, beyond := []) -> void:
	var rects: Array[Rect2] = []
	var cracks: Array[bool] = []
	var casters := []
	var walls := []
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


static func clear_walls(root: Node2D) -> void:
	for child in root.get_children(true):
		if child is Shade:
			root.remove_child(child)
			child.queue_free()


static func _chunks(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cy in range(floori(r.position.y / CHUNK), ceili(r.end.y / CHUNK)):
		for cx in range(floori(r.position.x / CHUNK), ceili(r.end.x / CHUNK)):
			out.append(Vector2i(cx, cy))
	return out


static func _beside(r: Rect2, side: Side, deep: float) -> Rect2:
	match side:
		SIDE_TOP: return Rect2(r.position.x, r.position.y - deep, r.size.x, deep)
		SIDE_BOTTOM: return Rect2(r.position.x, r.end.y, r.size.x, deep)
		SIDE_LEFT: return Rect2(r.position.x - deep, r.position.y, deep, r.size.y)
	return Rect2(r.end.x, r.position.y, deep, r.size.y)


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


static func wall_shadows(casters: Array, color: Color, z: int, beyond := []) -> Array[Node2D]:
	var chunks := {}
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


static func _box(r: Rect2) -> Vector4i:
	return Vector4i(Vector2i(r.position).x, Vector2i(r.position).y, Vector2i(r.end).x, Vector2i(r.end).y)


static func _union(boxes: Array[Vector4i], reaches: PackedInt32Array, holes: Array, window: Rect2i,
		inset: int) -> Array[Rect2i]:
	# Nothing changes from one row to the next between these.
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
	var last := PackedInt32Array()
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


static func _row_spans(boxes: Array[Vector4i], reaches: PackedInt32Array, holes: Array, y: int, window: Rect2i,
		inset: int) -> PackedInt32Array:
	var found: Array[Vector2i] = []
	for i in boxes.size():
		var b := boxes[i]
		var t0 := maxi(0, y - b.w + 1)
		var t1 := mini(reaches[i], y - b.y)
		if t0 <= t1:
			found.append(Vector2i(b.x + t0, b.z + t1))
	found.sort()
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


static func from_above(reach: float, color: Color) -> Array:
	return ABOVE_LAYERS.map(func(layer: Array) -> Array:
		return [Vector2(reach, reach) * layer[0], Color(color, layer[1])])


## White: draw it in the act's ink.
static func actor_shadow(size: Vector2i) -> Array:
	# Sizes that differ by a pixel (one animation's frames) share one.
	var key := Vector2i(ceili(size.x / 2.0) * 2, ceili(size.y / 2.0) * 2)
	if not _actor_art.has(key):
		_actor_art[key] = _make_actor_shadow(key)
	return _actor_art[key]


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


## Worked out directly per pixel: sizes turn up in the middle of a fight, so this
## has to be quick.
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
	var core := ry - 1.04
	var i := 0
	for py in height:
		var y := corner.y + py + 0.5
		for px in width:
			var x := (corner.x + px + 0.5) * squeeze
			var along := x * ax + y * ay
			var off := absf(x * ay - y * ax)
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
