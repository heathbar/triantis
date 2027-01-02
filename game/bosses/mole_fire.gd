extends Node2D
## How much has burnt goes with the Mole's health, not time, so a strong team and
## a weak one fight over the same shrinking ground, however long it takes them.
## The order cells catch in comes from the run's seed, so every squad's copy
## burns the same cells with nothing sent but the start time and the Mole's
## health; pinecone fires are each squad's own, as its enemies are. The fire only
## spreads from cells already burning, so the grass left is all in one piece.
## Floor beyond the grid catches as stage two starts, or green meadow would show
## past the ash.
## A cell warms up before it burns, and only next to one that's warm. The fire's
## edge is drawn, and hurts, where the heat between cells' middles passes HOT, so
## it slides over the grass and never jumps a cell.

const ActTheme := preload("res://game/visuals/act_theme.gd")
const FireLook := preload("res://game/braid/tide_looks/fire_look.gd")

const CELL := 16.0
const DIAGONAL := 1.4142136
const START_COVER := 0.08
const HALF_COVER := 0.5
const END_COVER := 0.8
const LEVEL_RATE := 0.04
## From a cell's first warmth until all of it burns.
const CATCH_TIME := 3.5
const CATCH_EVERY := 0.1
const HOT := 0.5
## How hot a cell gets before its neighbours start to warm. Any later and the
## fire can't keep up with the Mole's health in the Campaign's big room.
const SPREADS_AT := 0.3
## How much hotter it is past the grid's edge than in the cell beside it, so the
## fire comes in from there.
const BORDER_HEAT := 4.0
const FAST := 0.25
const SLOW := 3.0
const NOISE_CELLS := 5
const CELL_VARY := 0.25
const CORE_SHIFT := Vector2(0.45, 0.35)
const STRETCH_MIN := 1.2
const STRETCH_MAX := 1.9
const ARMS := 2
const ARM_WIDTH := 0.4
const ARM_EASE := 0.4
const ARM_FROM := 2.0
const CLEAR_RADIUS := 24.0
const DAMAGE := 1
## Longer in the middle of the patch than at its edge, so the fire creeps back in
## from the edges.
const DOUSE_TIME := 12.0
const DOUSE_EDGE_LAG := 5.0
const SPOT_RADIUS := 18.0
const SPOT_TIME := 6.0
## So the fire's edge isn't square.
const JITTER := 5.0
const REBUILD_EVERY := 0.12
const DIE_TIME := 1.5
## Over BraidDecal.FLOOR_Z, under BraidBlock.SHADOW_Z. In tiles: short spans keep
## the texture coordinates small, and far-out ones smear on some renderers.
const OUTSIDE_Z := -1108
const OUTSIDE_TILE := 256.0

## The same as fire_look.gd's; keep them in step.
const FLAME_FRAMES := 8
const FLAME_FPS := 12.0
const FLAME_GAP := 9.0
const HEAT_GLOW := Color(1.0, 0.52, 0.14, 0.38)
const HEAT_DEPTH := 12.0
const SMOULDER_GLOW := Color(1.0, 0.36, 0.08, 0.45)
const SMOULDER_DEPTH := 16.0
const EMBER_PULSE := 2.3
const SCORCHED := Color(1, 1, 1, 0.55)
const ASH := Color(1, 1, 1, 0.94)
const CHAR := Color(0.09, 0.05, 0.03, 0.75)
const SMOKE_LIFE := 2.8
const SMOKE_RISE := 16.0
const SMOKE_ALPHA := 0.55
const SPARK_HOT := Color(1.0, 0.78, 0.3)
const SPARK_DIM := Color(0.6, 0.14, 0.05)

var origin := Vector2.ZERO
var cols := 0
var rows := 0
var started_at := -1.0
var out_at := -1.0
var level := 0.0
var _order := PackedFloat32Array()
var _clear := PackedFloat32Array()
var _douse := PackedFloat32Array()
var _spot := PackedFloat32Array()
var _heat := PackedFloat32Array()
var _hot := PackedByteArray()
## The hottest each cell has been: what's smothered stays black.
var _burnt := PackedFloat32Array()
var _catch_in := 0.0
# Only these are gone through as it spreads: a boss room has thousands of cells.
var _by_order := PackedInt32Array()
var _caught := 0
var _waiting := PackedInt32Array()
var _warming := PackedInt32Array()
var _spots := {}
var _scorched := {}
var now := 0.0

## The flame sheets are packed into one texture so all the flames are drawn in
## one batch.
var _look: FireLook
var _ash: Texture2D
var _flames: Array[Texture2D] = []
var _flame_atlas: Texture2D
var _flame_rows := PackedFloat32Array()
var _smoke: Array[Texture2D] = []
var _embers: Array[Texture2D] = []

## Cells' middles, with a ring of points round them on the grid's edge.
var _points := PackedVector2Array()
var _beyond := PackedByteArray()
var _field := PackedFloat32Array()
var _fronts: Array[Array] = []
var _burning_mesh := _Mesh.new()
var _scorched_mesh := _Mesh.new()
var _char_mesh := _Mesh.new()
var _band_mesh := _Mesh.new()
var _flame_list: Array[Vector4] = []
var _spark_spots: Array = []
var _smoke_spots: Array = []
var _rebuild_in := 0.0
var _fronts_due := false
## Separate layers so that only what has changed is redrawn: embers pulse by
## fading their node, and only the sparks and smoke are drawn every frame.
var _ground_layer: Node2D
var _ember_layers: Array[Node2D] = []
var _band_layer: Node2D
var _flame_layer: Node2D
var _fx_layer: Node2D
var _drawn_fade := -1.0
var _drawn_tick := -1
var outside: Array[Rect2] = []
var _outside_mesh := _Mesh.new()
var _outer: Node2D
var _outer_embers: Array[Node2D] = []
var _outer_fade := -1.0


func setup(rect: Rect2, seed: int) -> void:
	origin = rect.position
	cols = maxi(ceili(rect.size.x / CELL), 1)
	rows = maxi(ceili(rect.size.y / CELL), 1)
	var n := cols * rows
	_douse.resize(n)
	_douse.fill(-1.0)
	_spot.resize(n)
	_spot.fill(-1.0)
	_heat.resize(n)
	_hot.resize(n)
	_burnt.resize(n)
	_order = burn_order(cols, rows, seed)
	_clear = _order.duplicate()
	_by_order.resize(n)
	for i in n:
		_by_order[roundi(_order[i] * n)] = i
	var reach := int(CLEAR_RADIUS / CELL)
	for y in rows:
		for x in cols:
			var least := _order[y * cols + x]
			for dy in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and ny >= 0 and nx < cols and ny < rows \
							and Vector2(dx, dy).length() * CELL <= CLEAR_RADIUS:
						least = minf(least, _order[ny * cols + nx])
			_clear[y * cols + x] = least
	var around := (cols + 2) * (rows + 2)
	_points.resize(around)
	_beyond.resize(around)
	for y in rows + 2:
		for x in cols + 2:
			_points[y * (cols + 2) + x] = _nudged_point(x - 1, y - 1)
	_load_art()


func set_outside(floor_rects: Array[Rect2]) -> void:
	outside.clear()
	_outside_mesh = _Mesh.new()
	var grid := Rect2(origin, Vector2(cols, rows) * CELL)
	for r in floor_rects:
		for piece in _cut(r, grid):
			outside.append(piece)
			var x := piece.position.x
			while x < piece.end.x:
				var y := piece.position.y
				while y < piece.end.y:
					var tile := Rect2(x, y, minf(OUTSIDE_TILE, piece.end.x - x),
						minf(OUTSIDE_TILE, piece.end.y - y))
					_outside_mesh.strip(
						PackedVector2Array([tile.position, Vector2(tile.end.x, tile.position.y)]),
						PackedVector2Array([Vector2(tile.position.x, tile.end.y), tile.end]))
					y += OUTSIDE_TILE
				x += OUTSIDE_TILE
	for y in rows + 2:
		for x in cols + 2:
			# Two cells out: there's floor under a wall, but only void past it.
			var out := Vector2(int(x > cols) - int(x == 0), int(y > rows) - int(y == 0))
			_beyond[y * (cols + 2) + x] = int(_outside_at(origin + (Vector2(x - 0.5, y - 0.5) + out) * CELL))
	if _outer == null and not outside.is_empty():
		_outer = Node2D.new()
		_outer.name = "Outside"
		_outer.z_as_relative = false
		_outer.z_index = OUTSIDE_Z
		_outer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_outer.draw.connect(_draw_outside)
		add_child(_outer)
		for i in _embers.size():
			var layer := Node2D.new()
			layer.name = "OutsideEmbers%d" % i
			layer.draw.connect(_draw_outside_embers.bind(i))
			_outer.add_child(layer)
			_outer_embers.append(layer)
	_outer_fade = -1.0


static func _cut(r: Rect2, hole: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not r.intersects(hole):
		if r.has_area():
			out.append(r)
		return out
	var mid := r.intersection(hole)
	for piece in [
		Rect2(r.position.x, r.position.y, r.size.x, mid.position.y - r.position.y),
		Rect2(r.position.x, mid.end.y, r.size.x, r.end.y - mid.end.y),
		Rect2(r.position.x, mid.position.y, mid.position.x - r.position.x, mid.size.y),
		Rect2(mid.end.x, mid.position.y, r.end.x - mid.end.x, mid.size.y)]:
		if piece.size.x > 0.0 and piece.size.y > 0.0:
			out.append(piece)
	return out


func _outside_at(pos: Vector2) -> bool:
	for r in outside:
		if r.has_point(pos):
			return true
	return false


static func burn_order(c: int, r: int, seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := c * r
	var lc := int(c / float(NOISE_CELLS)) + 2
	var lr := int(r / float(NOISE_CELLS)) + 2
	var lattice := PackedFloat32Array()
	lattice.resize(lc * lr)
	for i in lattice.size():
		lattice[i] = rng.randf()
	var cost := PackedFloat32Array()
	cost.resize(n)
	for y in r:
		for x in c:
			var g := _smooth_noise(lattice, lc, float(x) / NOISE_CELLS, float(y) / NOISE_CELLS)
			cost[y * c + x] = lerpf(FAST, SLOW, g * g) * (1.0 + rng.randf_range(-CELL_VARY, CELL_VARY))
	var mid := Vector2(c, r) / 2.0
	var core := mid + Vector2(rng.randf_range(-1.0, 1.0) * CORE_SHIFT.x,
		rng.randf_range(-1.0, 1.0) * CORE_SHIFT.y) * mid
	var core_cell := clampi(int(core.y), 0, r - 1) * c + clampi(int(core.x), 0, c - 1)
	var along := Vector2.from_angle(rng.randf() * PI)
	var stretch := rng.randf_range(STRETCH_MIN, STRETCH_MAX)
	var arms: Array[float] = []
	for i in ARMS:
		arms.append(rng.randf() * TAU)
	for y in r:
		for x in c:
			var off := Vector2(x, y) + Vector2(0.5, 0.5) - core
			if off.length() < ARM_FROM:
				continue
			for a in arms:
				var gap := absf(angle_difference(off.angle(), a))
				if gap < ARM_WIDTH:
					cost[y * c + x] *= lerpf(ARM_EASE, 1.0, gap / ARM_WIDTH)
	var steps := []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var v := Vector2(d)
		var a := v.dot(along) / stretch
		var b := v.dot(along.orthogonal())
		steps.append([d.x, d.y, sqrt(a * a + b * b)])
	var dist := PackedFloat32Array()
	dist.resize(n)
	dist.fill(INF)
	dist[core_cell] = 0.0
	var heap := _Heap.new()
	heap.push(0.0, core_cell)
	var done := PackedByteArray()
	done.resize(n)
	while not heap.is_empty():
		var top: Array = heap.pop()
		var cell: int = top[1]
		if done[cell] == 1:
			continue
		done[cell] = 1
		var cx := cell % c
		@warning_ignore("integer_division")
		var cy := cell / c
		for st: Array in steps:
			var nx: int = cx + st[0]
			var ny: int = cy + st[1]
			if nx < 0 or ny < 0 or nx >= c or ny >= r:
				continue
			var other := ny * c + nx
			var d2: float = top[0] + (cost[cell] + cost[other]) * 0.5 * float(st[2])
			if d2 < dist[other]:
				dist[other] = d2
				heap.push(d2, other)
	# Always next to what's burning, so the grass left stays in one piece.
	var order := PackedFloat32Array()
	order.resize(n)
	var queued := PackedByteArray()
	queued.resize(n)
	var front := _Heap.new()
	for y in r:
		for x in c:
			if x == 0 or y == 0 or x == c - 1 or y == r - 1:
				queued[y * c + x] = 1
				front.push(-dist[y * c + x], y * c + x)
	var rank := 0
	while not front.is_empty():
		var cell: int = front.pop()[1]
		order[cell] = float(rank) / n
		rank += 1
		var cx := cell % c
		@warning_ignore("integer_division")
		var cy := cell / c
		for st: Array in steps:
			var nx: int = cx + st[0]
			var ny: int = cy + st[1]
			if nx < 0 or ny < 0 or nx >= c or ny >= r:
				continue
			var other := ny * c + nx
			if queued[other] == 0:
				queued[other] = 1
				front.push(-dist[other], other)
	return order


static func cover_for(progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	if p < 0.5:
		return lerpf(START_COVER, HALF_COVER, p * 2.0)
	return lerpf(HALF_COVER, END_COVER, p * 2.0 - 1.0)


static func _smooth_noise(lattice: PackedFloat32Array, width: int, x: float, y: float) -> float:
	var x0 := int(x)
	var y0 := int(y)
	var tx := x - x0
	var ty := y - y0
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := lerpf(lattice[y0 * width + x0], lattice[y0 * width + x0 + 1], tx)
	var b := lerpf(lattice[(y0 + 1) * width + x0], lattice[(y0 + 1) * width + x0 + 1], tx)
	return lerpf(a, b, ty)


class _Heap:
	var items: Array = []

	func is_empty() -> bool:
		return items.is_empty()

	func push(t: float, cell: int) -> void:
		items.append([t, cell])
		var i := items.size() - 1
		while i > 0:
			@warning_ignore("integer_division")
			var parent := (i - 1) / 2
			if items[parent][0] <= items[i][0]:
				break
			var swap: Array = items[parent]
			items[parent] = items[i]
			items[i] = swap
			i = parent

	func pop() -> Array:
		var top: Array = items[0]
		var last: Array = items.pop_back()
		if not items.is_empty():
			items[0] = last
			var i := 0
			while true:
				var l := i * 2 + 1
				var r := l + 1
				var m := i
				if l < items.size() and items[l][0] < items[m][0]:
					m = l
				if r < items.size() and items[r][0] < items[m][0]:
					m = r
				if m == i:
					break
				var swap: Array = items[m]
				items[m] = items[i]
				items[i] = swap
				i = m
		return top


func start(at: float) -> void:
	if started_at < 0.0:
		started_at = at
		_rebuild_in = 0.0


func advance(target: float, delta: float) -> void:
	if not is_started() or out_at >= 0.0:
		return
	if target > level:
		level = minf(target, level + LEVEL_RATE * delta)
	_catch_in += delta
	while _catch_in >= CATCH_EVERY:
		_catch_in -= CATCH_EVERY
		_warm_up(CATCH_EVERY / CATCH_TIME)


func _warm_up(by: float) -> void:
	while _caught < _by_order.size() and _order[_by_order[_caught]] < level:
		_waiting.append(_by_order[_caught])
		_caught += 1
	var warming := PackedInt32Array()
	for i in _warming:
		if _heat[i] > 0.0:  # Or it was smothered.
			_warm(i, by, warming)
	var waiting := PackedInt32Array()
	for i in _waiting:
		if now >= _douse[i] and _fire_beside(i):
			_warm(i, by, warming)
		else:
			waiting.append(i)
	_warming = warming
	_waiting = waiting


func _warm(i: int, by: float, warming: PackedInt32Array) -> void:
	_heat[i] = minf(_heat[i] + by, 1.0)
	_hot[i] = int(_heat[i] >= HOT)
	if _heat[i] >= _burnt[i]:
		_burnt[i] = _heat[i]
		_scorched.erase(i)
	if _heat[i] < 1.0:
		warming.append(i)


func _fire_beside(i: int) -> bool:
	var x := i % cols
	@warning_ignore("integer_division")
	var y := i / cols
	if x == 0 or y == 0 or x == cols - 1 or y == rows - 1:
		return true
	for other: int in [i - 1, i + 1, i - cols, i + cols,
			i - cols - 1, i - cols + 1, i + cols - 1, i + cols + 1]:
		if _heat[other] >= SPREADS_AT:
			return true
	return false


func is_started() -> bool:
	return started_at >= 0.0


func put_out(at: float) -> void:
	if out_at < 0.0:
		out_at = at


func _cell_at(pos: Vector2) -> int:
	var g := ((pos - origin) / CELL).floor()
	if g.x < 0 or g.y < 0 or g.x >= cols or g.y >= rows:
		return -1
	return int(g.y) * cols + int(g.x)


func _heat_now(i: int) -> float:
	if not is_started() or out_at >= 0.0 or now < _douse[i]:
		return 0.0
	return 1.0 if now < _spot[i] else _heat[i]


## `x` and `y` can be one past the grid on any side.
func _heat_about(x: int, y: int) -> float:
	var cx := clampi(x, 0, cols - 1)
	var cy := clampi(y, 0, rows - 1)
	var h := _heat_now(cy * cols + cx)
	if cx == x and cy == y:
		return h
	h = minf(h * BORDER_HEAT, 1.0)
	return maxf(h, _outside_heat()) if _beyond[(y + 1) * (cols + 2) + x + 1] == 1 else h


## It's all alight at once, so it only burns once it has visibly caught.
func _outside_heat() -> float:
	if not is_started() or out_at >= 0.0:
		return 0.0
	return clampf((now - started_at) / CATCH_TIME * HOT, 0.0, 1.0)


func burning_at(pos: Vector2) -> bool:
	if _cell_at(pos) < 0:
		return _outside_heat() >= HOT and _outside_at(pos)
	var g := (pos - origin) / CELL - Vector2(0.5, 0.5)
	var x := floori(g.x)
	var y := floori(g.y)
	var above := lerpf(_heat_about(x, y), _heat_about(x + 1, y), g.x - x)
	var below := lerpf(_heat_about(x, y + 1), _heat_about(x + 1, y + 1), g.x - x)
	return lerpf(above, below, g.y - y) >= HOT


func douse(at: Vector2, radius: float) -> void:
	_each_cell_near(at, radius, func(i: int, k: float) -> void:
		_douse[i] = maxf(_douse[i], now + DOUSE_TIME + (1.0 - k) * DOUSE_EDGE_LAG)
		_spot[i] = -1.0
		if _heat[i] > 0.0:
			_heat[i] = 0.0
			_hot[i] = 0
			_waiting.append(i)
		if _burnt[i] > 0.0:
			_scorched[i] = true)
	_rebuild_in = 0.0


func light_spot(at: Vector2) -> void:
	if not is_started() or out_at >= 0.0:
		return
	_each_cell_near(at, SPOT_RADIUS, func(i: int, _k: float) -> void:
		_spot[i] = maxf(_spot[i], now + SPOT_TIME)
		if now >= _douse[i]:
			_spots[i] = true
			_burnt[i] = 1.0
			_scorched[i] = true)
	_rebuild_in = 0.0


func _each_cell_near(at: Vector2, radius: float, f: Callable) -> void:
	var lo := ((at - Vector2.ONE * radius - origin) / CELL).floor()
	var hi := ((at + Vector2.ONE * radius - origin) / CELL).floor()
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y), rows - 1) + 1):
		for x in range(maxi(int(lo.x), 0), mini(int(hi.x), cols - 1) + 1):
			var mid := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			var d := mid.distance_to(at)
			if d <= radius:
				f.call(y * cols + x, d / radius)


func burning_share() -> float:
	var count := 0
	for i in cols * rows:
		if _heat_now(i) >= HOT:
			count += 1
	return float(count) / maxf(cols * rows, 1)


## Smothered ground counts as burnt: the fire comes back to it.
func clear_at(pos: Vector2) -> bool:
	var i := _cell_at(pos)
	return i >= 0 and (not is_started() or _clear[i] >= level)


func path_clear(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _cell_at(from)
	var end := _cell_at(to)
	if not is_started() or start < 0 or end < 0 or _line_clear(from, to):
		return PackedVector2Array([to])
	var back := PackedInt32Array()
	back.resize(cols * rows)
	back.fill(-1)
	back[start] = start
	var queue: Array[int] = [start]
	var head := 0
	var best := start
	var best_d := INF
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		var d := _mid(cell).distance_squared_to(to)
		if d < best_d:
			best_d = d
			best = cell
		if cell == end:
			break
		var cx := cell % cols
		@warning_ignore("integer_division")
		var cy := cell / cols
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var nx: int = cx + dx
				var ny: int = cy + dy
				if (dx == 0 and dy == 0) or nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var other := ny * cols + nx
				if back[other] >= 0 or _clear[other] < level:
					continue
				back[other] = cell
				queue.append(other)
	var cells: Array[Vector2] = []
	var at := best
	while at != start:
		cells.push_front(_mid(at))
		at = back[at]
	if best == end:
		cells.append(to)
	var out := PackedVector2Array()
	var here := from
	var i := 0
	while i < cells.size():
		var far := i
		for j in range(cells.size() - 1, i, -1):
			if _line_clear(here, cells[j]):
				far = j
				break
		out.append(cells[far])
		here = cells[far]
		i = far + 1
	if out.is_empty():
		out.append(from)
	return out


func _mid(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return origin + (Vector2(cell % cols, cell / cols) + Vector2(0.5, 0.5)) * CELL


func _line_clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(ceili(a.distance_to(b) / (CELL * 0.5)), 1)
	for k in n + 1:
		if not clear_at(a.lerp(b, float(k) / n)):
			return false
	return true


func nearest_clear(pos: Vector2, within: Rect2) -> Vector2:
	var best := pos
	var best_d := INF
	for y in rows:
		for x in cols:
			var i := y * cols + x
			if is_started() and _clear[i] < level:
				continue
			var mid := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			if not within.has_point(mid):
				continue
			var d := mid.distance_squared_to(pos)
			if d < best_d:
				best_d = d
				best = mid
	return best


# Kept cheap for the web build, which fell to 30 fps once the fire came: each
# layer is one mesh drawn in one call, built only when the cells change.

## Textures are laid on world-aligned from each run's first point, kept near 0 as
## TideLook.world_uvs does: far-out UVs smear on the mobile renderer.
class _Mesh:
	var points := PackedVector2Array()
	var coloured := false
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var runs := PackedInt32Array()
	var _uvs := {}
	var _white := PackedColorArray()

	func is_empty() -> bool:
		return indices.is_empty()

	func strip(top: PackedVector2Array, bottom: PackedVector2Array,
			top_color := Color.WHITE, bottom_color := Color.WHITE) -> void:
		var base := points.size()
		var m := top.size()
		runs.append(base)
		points.append_array(top)
		points.append_array(bottom)
		if coloured:
			var tints := PackedColorArray()
			tints.resize(m * 2)
			tints.fill(top_color)
			for k in m:
				tints[m + k] = bottom_color
			colors.append_array(tints)
		var at := indices.size()
		indices.resize(at + (m - 1) * 6)
		for k in m - 1:
			var t := base + k
			var b := base + m + k
			# Along whichever diagonal keeps both halves inside it: corners are
			# nudged, so a quad can be a little bent.
			var c := top[k]
			var d := bottom[k + 1] - c
			var tb := d.cross(top[k + 1] - c) * d.cross(bottom[k] - c) < 0.0
			indices[at] = t
			indices[at + 1] = t + 1
			indices[at + 2] = b + 1 if tb else b
			indices[at + 3] = t if tb else t + 1
			indices[at + 4] = b + 1
			indices[at + 5] = b
			at += 6

	func fan(around: PackedVector2Array, tints := PackedColorArray()) -> void:
		var base := points.size()
		runs.append(base)
		points.append_array(around)
		colors.append_array(tints)
		for k in range(1, around.size() - 1):
			indices.append_array([base, base + k, base + k + 1])

	func uvs(size: Vector2) -> PackedVector2Array:
		if _uvs.has(size):
			return _uvs[size]
		var out := PackedVector2Array()
		out.resize(points.size())
		for r in runs.size():
			var from := runs[r]
			var to := runs[r + 1] if r + 1 < runs.size() else points.size()
			var at := (points[from] / size).floor() * size
			for k in range(from, to):
				out[k] = (points[k] - at) / size
		_uvs[size] = out
		return out

	func draw(item: CanvasItem, texture: Texture2D, color: Color) -> void:
		if indices.is_empty():
			return
		if _white.size() != points.size():
			_white.resize(points.size())
		_white.fill(color)
		RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, points,
			_white, uvs(texture.get_size()), PackedInt32Array(), PackedFloat32Array(),
			texture.get_rid())

	func draw_coloured(item: CanvasItem) -> void:
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices,
				points, colors)


func _load_art() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # Long runs smear without it.
	var body := ActTheme.theme_environment_options("meadow", "tide-body")
	_ash = body[0] if not body.is_empty() else null
	for v in [1, 2]:
		for tex: Texture2D in ActTheme.theme_environment_options("meadow", "tide-flame", v):
			_flames.append(tex)
	for tex: Texture2D in ActTheme.theme_environment_options("meadow", "tide-smoke"):
		_smoke.append(tex)
	_smoke.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() > b.get_width())
	for tex: Texture2D in ActTheme.theme_environment_options("meadow", "tide-embers"):
		_embers.append(tex)
	_pack_flames()
	_ground_layer = _layer("Ground", _draw_ground)
	for i in _embers.size():
		_ember_layers.append(_layer("Embers%d" % i, _draw_embers.bind(i)))
	_band_layer = _layer("Bands", _draw_bands)
	_flame_layer = _layer("Flames", _draw_flames)
	_fx_layer = _layer("Sparks", _draw_fx)
	_look = FireLook.new(_fx_layer)


func _layer(layer_name: String, draw_with: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.name = layer_name
	layer.draw.connect(draw_with)
	add_child(layer)
	return layer


## 2 px apart, so they don't bleed into each other.
func _pack_flames() -> void:
	if _flames.is_empty():
		return
	var images: Array[Image] = []
	var width := 0
	var height := 0
	for tex in _flames:
		var image := tex.get_image()
		if image == null:
			return
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		images.append(image)
		_flame_rows.append(height)
		width = maxi(width, image.get_width())
		height += image.get_height() + 2
	var atlas := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for k in images.size():
		atlas.blit_rect(images[k], Rect2i(Vector2i.ZERO, images[k].get_size()),
			Vector2i(0, int(_flame_rows[k])))
	_flame_atlas = ImageTexture.create_from_image(atlas)


func _process(delta: float) -> void:
	if not is_started():
		return
	# On different frames: it halves the longest frame.
	_rebuild_in -= delta
	var ground_changed := false
	var fronts_changed := false
	if _rebuild_in <= 0.0:
		_rebuild_in = REBUILD_EVERY
		ground_changed = _rebuild_ground()
		_fronts_due = _fronts_due or ground_changed
	elif _fronts_due:
		_fronts_due = false
		_rebuild_fronts()
		fronts_changed = true
	var fade := _fade()
	var time := now - started_at
	var live := fade > 0.0
	if ground_changed or fade != _drawn_fade:
		_ground_layer.queue_redraw()
		for layer in _ember_layers:
			layer.queue_redraw()
	if fronts_changed or fade != _drawn_fade:
		_band_layer.queue_redraw()
	if fronts_changed:
		_drawn_tick = -1
	_drawn_fade = fade
	for i in _ember_layers.size():
		_ember_layers[i].visible = live
		_ember_layers[i].self_modulate.a = _ember_glow(i, time) * fade
	_band_layer.visible = live
	_band_layer.self_modulate.a = fade
	_flame_layer.visible = live
	_flame_layer.self_modulate.a = fade
	var tick := int(time * FLAME_FPS)
	if live and tick != _drawn_tick:
		_drawn_tick = tick
		_flame_layer.queue_redraw()
	_fx_layer.visible = live
	if live:
		_look.begin(time, 0.0)
		_fx_layer.queue_redraw()
	if _outer:
		var outer_fade := fade * minf(time / CATCH_TIME, 1.0)
		if outer_fade != _outer_fade:
			_outer_fade = outer_fade
			_outer.queue_redraw()
			for layer in _outer_embers:
				layer.queue_redraw()
		for i in _outer_embers.size():
			_outer_embers[i].visible = live
			_outer_embers[i].self_modulate.a = _ember_glow(i, time) * outer_fade


## The same on every copy.
func _nudged_point(x: int, y: int) -> Vector2:
	var h := FireLook.hash_of(x * 7919 + y * 104729 + 17)
	var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL \
		+ Vector2(float(h % 1000) / 500.0 - 1.0, float((h >> 10) % 1000) / 500.0 - 1.0) * JITTER
	if x < 0 or x == cols:
		at.x = -JITTER if x < 0 else cols * CELL + JITTER
	if y < 0 or y == rows:
		at.y = -JITTER if y < 0 else rows * CELL + JITTER
	return origin + at


func _rebuild_ground() -> bool:
	var heat := PackedFloat32Array()
	var hot := PackedByteArray()
	if out_at < 0.0:
		heat = _heat.duplicate()
		hot = _hot.duplicate()
		for i: int in _spots.keys():
			if now < _spot[i] and now >= _douse[i]:
				heat[i] = 1.0
				hot[i] = 1
			else:
				_spots.erase(i)
	else:
		heat.resize(_heat.size())
		hot.resize(_heat.size())
	var around := _with_ring(heat, hot, _outside_heat())
	if around[0] == _field:
		return false
	_field = around[0]
	_fronts = []
	var edges := {}
	_burning_mesh = _contour(_field, around[1], _fronts, edges)
	_char_mesh = _charred(edges)
	_scorched_mesh = _scorch()
	return true


func _with_ring(heat: PackedFloat32Array, hot: PackedByteArray, beyond: float) -> Array:
	var wide := cols + 2
	var field := PackedFloat32Array()
	var field_hot := PackedByteArray()
	for y in range(-1, rows + 1):
		var from := clampi(y, 0, rows - 1) * cols
		if y >= 0 and y < rows:
			field.append(heat[from])
			field.append_array(heat.slice(from, from + cols))
			field.append(heat[from + cols - 1])
			field_hot.append(0)
			field_hot.append_array(hot.slice(from, from + cols))
			field_hot.append(0)
			for k: int in [(y + 1) * wide, (y + 2) * wide - 1]:
				field[k] = _ring_heat(field[k], k, beyond)
				field_hot[k] = int(field[k] >= HOT)
		else:
			for x in range(-1, cols + 1):
				var h := _ring_heat(heat[from + clampi(x, 0, cols - 1)], field.size(), beyond)
				field.append(h)
				field_hot.append(int(h >= HOT))
	return [field, field_hot]


func _ring_heat(beside: float, k: int, beyond: float) -> float:
	var h := minf(beside * BORDER_HEAT, 1.0)
	return maxf(h, beyond) if _beyond[k] == 1 else h


## What's hotter than HOT. Notes the squares its edge runs through.
func _contour(field: PackedFloat32Array, hot: PackedByteArray, fronts: Array, edges: Dictionary) -> _Mesh:
	var mesh := _Mesh.new()
	var wide := cols + 2
	for y in rows + 1:
		var top := y * wide
		var bottom := top + wide
		var x := 0
		while x < wide:
			var on := hot[top + x]
			if on == hot[bottom + x]:
				var to := x
				x = mini(_change(hot, top, x, 1 - on), _change(hot, bottom, x, 1 - on))
				if on == 1 and x - to > 1:
					mesh.strip(_points.slice(top + to, top + x), _points.slice(bottom + to, bottom + x))
				x -= 1
			if x > cols:
				break
			var k := top + x
			edges[k] = true
			mesh.fan(_cut_square(field, [k, k + 1, k + wide + 1, k + wide], fronts))
			x += 1
	return mesh


func _change(hot: PackedByteArray, row: int, x: int, to: int) -> int:
	var at := hot.find(to, row + x)
	return mini(at - row, cols + 2) if at >= 0 else cols + 2


## Only where the ash isn't, and a cell further so there's no gap between them.
func _scorch() -> _Mesh:
	var some := PackedFloat32Array()
	if out_at >= 0.0:
		some = _burnt
	elif _scorched.is_empty():
		return _Mesh.new()
	else:
		some.resize(_burnt.size())
		for i: int in _scorched:
			@warning_ignore("integer_division")
			var cy := i / cols
			for y in range(maxi(cy - 1, 0), mini(cy + 2, rows)):
				for x in range(maxi(i % cols - 1, 0), mini(i % cols + 2, cols)):
					some[y * cols + x] = _burnt[y * cols + x]
	var hot := PackedByteArray()
	hot.resize(some.size())
	for i in some.size():
		if some[i] >= HOT:
			hot[i] = 1
	var around := _with_ring(some, hot, 0.0)
	return _contour(around[0], around[1], [], {})


## The hot part of a square whose corners aren't all hot. Each end of a front is
## named after the grid line it's on, so its neighbour knows it's the same one.
func _cut_square(field: PackedFloat32Array, corners: Array[int], fronts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := []
	var first_entry := []
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var a_hot := field[a] >= HOT
		if a_hot:
			out.append(_points[a])
		if a_hot == (field[b] >= HOT):
			continue
		var at := _points[a].lerp(_points[b], (HOT - field[a]) / (field[b] - field[a]))
		var crossing := [mini(a, b) * 2 + i % 2, at]
		out.append(at)
		if a_hot:
			left = crossing
		elif left.is_empty():
			first_entry = crossing
		else:
			fronts.append([left, crossing])
			left = []
	if not left.is_empty():
		fronts.append([left, first_entry])
	return out


func _charred(squares: Dictionary) -> _Mesh:
	var mesh := _Mesh.new()
	mesh.coloured = true
	var wide := cols + 2
	for i in _warming:
		@warning_ignore("integer_division")
		var k := i / cols * wide + i % cols
		for square: int in [k, k + 1, k + wide, k + wide + 1]:
			squares[square] = true
	for k: int in squares:
		var around := PackedVector2Array()
		var tints := PackedColorArray()
		for c: int in [k, k + 1, k + wide + 1, k + wide]:
			around.append(_points[c])
			tints.append(Color(CHAR, CHAR.a * _field[c]))
		mesh.fan(around, tints)
	return mesh


func _rebuild_fronts() -> void:
	_band_mesh = _Mesh.new()
	_band_mesh.coloured = true
	_flame_list.clear()
	_spark_spots.clear()
	_smoke_spots.clear()
	var ways: Array[Vector2] = []
	# Shared, so the glow doesn't split where two fronts meet at an angle.
	var bends := {}
	for f: Array in _fronts:
		var along: Vector2 = f[1][1] - f[0][1]
		var way := Vector2(along.y, -along.x).normalized()
		ways.append(way)
		for end: Array in f:
			bends[end[0]] = bends.get(end[0], Vector2.ZERO) + way
	for i in _fronts.size():
		var a: Array = _fronts[i][0]
		var b: Array = _fronts[i][1]
		var edge := PackedVector2Array([a[1], b[1]])
		var bend := PackedVector2Array([bends[a[0]].normalized(), bends[b[0]].normalized()])
		_band(edge, bend, HEAT_DEPTH, HEAT_GLOW)
		_band(edge, bend, -SMOULDER_DEPTH, SMOULDER_GLOW)
		_place_flames(edge, ways[i], a[0])
	_flame_list.sort()


func _place_flames(edge: PackedVector2Array, fwd: Vector2, key: int) -> void:
	var back := -fwd * (absf(fwd.x) * 6.0 + maxf(0.0, -fwd.y) * 14.0)
	var count := roundi(edge[0].distance_to(edge[1]) / FLAME_GAP)
	for j in count:
		var h := FireLook.hash_of(key * 4099 + j)
		var spot := edge[0].lerp(edge[1], (j + 0.5) / count) + back + fwd * (float(h % 5) - 2.0)
		var sheet := 0 if (h >> 3) % 3 != 0 or _flames.size() < 2 else 1
		_flame_list.append(Vector4(spot.y, spot.x, sheet, (h >> 6) % FLAME_FRAMES))
		if (h >> 10) % 100 < 45:
			var behind := spot - fwd * (10.0 + float((h >> 11) % 6))
			_flame_list.append(Vector4(behind.y, behind.x, 1 if _flames.size() > 1 else 0,
				(h >> 14) % FLAME_FRAMES))
		if (h >> 16) % 3 == 0:
			_spark_spots.append([spot, fwd, h])
		if (h >> 20) % 3 == 0:
			_smoke_spots.append([spot, fwd, h])


func _band(edge: PackedVector2Array, bend: PackedVector2Array, depth: float, color: Color) -> void:
	var far := PackedVector2Array([edge[0] + bend[0] * depth, edge[1] + bend[1] * depth])
	_band_mesh.strip(edge, far, color, Color(color, 0.0))


func _fade() -> float:
	return clampf(1.0 - (now - out_at) / DIE_TIME, 0.0, 1.0) if out_at >= 0.0 else 1.0


static func _ember_glow(i: int, time: float) -> float:
	return clampf(0.55 + 0.35 * sin(time * EMBER_PULSE + i * PI) + 0.1 * sin(time * 7.3 + i), 0.0, 1.0)


func _draw_outside() -> void:
	if not is_started() or _ash == null:
		return
	var caught := minf((now - started_at) / CATCH_TIME, 1.0)
	_outside_mesh.draw(_outer, _ash, Color(ASH, ASH.a * caught) if _fade() > 0.0 else SCORCHED)


func _draw_outside_embers(i: int) -> void:
	if is_started() and _ash != null:
		_outside_mesh.draw(_outer_embers[i], _embers[i], Color.WHITE)


func _draw_ground() -> void:
	if not is_started() or _ash == null:
		return
	var fade := _fade()
	_char_mesh.draw_coloured(_ground_layer)
	_scorched_mesh.draw(_ground_layer, _ash, Color(SCORCHED, SCORCHED.a * maxf(fade, 0.55)))
	_burning_mesh.draw(_ground_layer, _ash, ASH if fade > 0.0 else SCORCHED)


func _draw_embers(i: int) -> void:
	if is_started() and _ash != null:
		_burning_mesh.draw(_ember_layers[i], _embers[i], Color.WHITE)


func _draw_bands() -> void:
	if is_started() and _ash != null:
		_band_mesh.draw_coloured(_band_layer)


func _draw_flames() -> void:
	if not is_started() or _ash == null or _flame_atlas == null:
		return
	for e in _flame_list:
		var sheet := int(e.z)
		var tex := _flames[sheet]
		var w := float(tex.get_width()) / FLAME_FRAMES
		var hgt := float(tex.get_height())
		var frame := (_drawn_tick + int(e.w)) % FLAME_FRAMES
		var top := floorf(e.x - hgt + 2.0)
		# By the top wall, or they'd stand in the void behind it.
		var cut := 0.0
		if top < origin.y and not _outside_at(Vector2(e.y, origin.y - CELL * 1.5)):
			cut = minf(ceilf(origin.y - top), hgt)
		_flame_layer.draw_texture_rect_region(_flame_atlas,
			Rect2(floorf(e.y - w / 2.0), top + cut, w, hgt - cut),
			Rect2(frame * w, _flame_rows[sheet] + cut, w, hgt - cut))


## Each kind together, so they batch.
func _draw_fx() -> void:
	if not is_started() or _ash == null:
		return
	var fade := _fade()
	var time := now - started_at
	for a: Array in _spark_spots:
		_spark(a[0], a[2], time, fade)
	for a: Array in _smoke_spots:
		_look.rising(_smoke, a[0], a[1], a[2], SMOKE_LIFE, SMOKE_RISE, SMOKE_ALPHA * fade, 24.0)


func _spark(at: Vector2, h: int, time: float, fade: float) -> void:
	var life := 0.8 * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var age := phase * life
	var drift := (float((h >> 13) % 21) - 10.0) * age * 2.0
	var spot := at + Vector2(drift + sin(age * 9.0 + h) * 2.0, -12.0 - age * 70.0)
	var c := SPARK_HOT.lerp(SPARK_DIM, phase)
	c.a = (1.0 - phase * phase) * fade
	_fx_layer.draw_rect(Rect2(spot.floor(), Vector2.ONE), c)
