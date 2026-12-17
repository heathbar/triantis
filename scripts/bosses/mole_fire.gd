extends Node2D
## The Great Mole's grass fire (scripts/bosses/mole.gd): its second stage.
## Once the Mole is down to half health the meadow catches fire round the
## edge of the arena, and the fire creeps inwards as the Mole gets weaker:
## how much of the arena has burnt goes with its health, not time
## (START_COVER as stage two starts, HALF_COVER at a quarter health,
## END_COVER as it dies; between those in step with the damage done; the
## fire catches up at no more than LEVEL_RATE a second). So a strong team
## and a weak one fight over the same shrinking ground, however long it
## takes them (asked 2026-12-13; it was timed, over 90 s, before).
##
## Its shape is lopsided (asked 2026-12-13): the last grass left is round a
## core well off the middle (up to CORE_SHIFT of the way to an edge), the
## grass round it is stretched one way (STRETCH_MIN..MAX), ARMS fingers of
## grass reach out from it (fire crosses them slowly), and the ground's
## noise makes it run fast through some places and crawl through others.
## The edge nearest the core is the last to catch. The grass left is all in
## one piece (the fire only ever spreads from cells already burning).
##
## Standing in it costs DAMAGE (the player's hit cooldown sets the pace).
## Earth puts it out: the Mole bursting up smothers DOUSE_RADIUS round its
## hole, and each clod it throws a little round where it lands, for
## DOUSE_TIME (the middle of a smothered patch stays out longest, so it
## creeps back in from the edges). Burnt ground that's been put out shows
## as scorched, and is safe until it relights. The squirrels' pinecones
## (grenadiers) light a small patch for SPOT_TIME where they land.
##
## The arena is a grid of CELL-pixel cells. The order they catch in is
## worked out once, from the run's seed, so every squad's copy burns the same
## cells, with nothing sent but the start time and the Mole's health. Smothering comes from the Mole's eruptions and clods, which every
## copy plays out; pinecone fires are each squad's own (so are its enemies).
##
## Floor beyond the grid (in Campaign, the room's lane mouths and the lanes
## behind them) is ash from the moment the fire starts, as if the fire came
## in from there, and burns like caught ground (asked 2026-12-13: green
## meadow showed past the ash). It's drawn at OUTSIDE_Z, over the floor and
## its decals but under walls, their shadows and the shop.
##
## Drawn from the meadow's wildfire art (assets/meadow/environment/tide-*,
## the Campaign tide's fire, scripts/braid/tide_looks/fire_look.gd): burnt
## ground with glowing embers, a heat glow on the grass ahead of every edge
## and flames standing along it.

const ActTheme := preload("res://scripts/act_theme.gd")
const FireLook := preload("res://scripts/braid/tide_looks/fire_look.gd")

const CELL := 16.0
## A diagonal step across the grid.
const DIAGONAL := 1.4142136
## How much of the arena has burnt (0..1): as stage two starts, at a
## quarter of the Mole's health left, and as it dies; and how fast the fire
## catches up with that (share of the arena a second).
const START_COVER := 0.08
const HALF_COVER := 0.5
const END_COVER := 0.8
const LEVEL_RATE := 0.04
## The ground: the fire crosses a cell FAST..SLOW times as quick as average
## (a smooth noise, a lattice every NOISE_CELLS cells), and each cell a little
## more on its own (CELL_VARY either way).
const FAST := 0.25
const SLOW := 3.0
const NOISE_CELLS := 5
const CELL_VARY := 0.25
## The core the last grass is round: up to this share of the way from the
## middle to each edge (across, down).
const CORE_SHIFT := Vector2(0.45, 0.35)
## The grass round it is stretched this much along a random line.
const STRETCH_MIN := 1.2
const STRETCH_MAX := 1.9
## Fingers of grass from the core (as many as ARMS, ARM_WIDTH radians either
## side of a random way out, the fire crossing them ARM_EASE as fast at their
## middle; none within ARM_FROM cells of the core).
const ARMS := 2
const ARM_WIDTH := 0.4
const ARM_EASE := 0.4
const ARM_FROM := 2.0
## The Mole keeps this far (px) from anywhere that's caught.
const CLEAR_RADIUS := 24.0
## Half hearts for standing in it.
const DAMAGE := 1
## Smothered ground stays out this long (DOUSE_EDGE_LAG longer in the middle
## of the patch than at its edge).
const DOUSE_TIME := 12.0
const DOUSE_EDGE_LAG := 5.0
## A pinecone fire: this far round where it lands, this long.
const SPOT_RADIUS := 18.0
const SPOT_TIME := 6.0
## How far each grid corner is nudged, so the fire's edge isn't square.
const JITTER := 5.0
## How often the drawn shape is brought up to date (seconds).
const REBUILD_EVERY := 0.12
## The fire dies down over this long once the Mole is dead.
const DIE_TIME := 1.5
## The ash beyond the grid: its z (over BraidDecal.FLOOR_Z, under
## BraidBlock.SHADOW_Z), and the tiles it's drawn in (px: short spans keep
## its texture coordinates small).
const OUTSIDE_Z := -1108
const OUTSIDE_TILE := 256.0

## The look's art and numbers (as fire_look.gd's).
const FLAME_FRAMES := 8
const FLAME_FPS := 12.0
const FLAME_GAP := 9.0
const HEAT_GLOW := Color(1.0, 0.52, 0.14, 0.38)
const HEAT_DEPTH := 12.0
const SMOULDER_GLOW := Color(1.0, 0.36, 0.08, 0.45)
const SMOULDER_DEPTH := 16.0
const EMBER_PULSE := 2.3
const SCORCHED := Color(1, 1, 1, 0.55)
const SMOKE_LIFE := 2.8
const SMOKE_RISE := 16.0
const SMOKE_ALPHA := 0.55
const SPARK_HOT := Color(1.0, 0.78, 0.3)
const SPARK_DIM := Color(0.6, 0.14, 0.05)

## The grid: its top-left corner (our coordinates), and its size in cells.
var origin := Vector2.ZERO
var cols := 0
var rows := 0
## Wave seconds it started (-1: not yet), and when it began dying down
## (-1: it hasn't).
var started_at := -1.0
var out_at := -1.0
## How much of the arena has caught (0..1, it only grows).
var level := 0.0
## Per cell: its place in the order they catch (the share of the arena that
## has caught before it); the least of that within CLEAR_RADIUS; the wave
## second it's smothered until; the wave second a pinecone fire burns until.
var _order := PackedFloat32Array()
var _clear := PackedFloat32Array()
var _douse := PackedFloat32Array()
var _spot := PackedFloat32Array()
## Wave seconds now (the Mole keeps it up to date).
var now := 0.0

## The look (for its drawing helpers: smoke) and its art. The flame sheets
## are packed into one texture (_flame_atlas, each sheet's top row in
## _flame_rows) so all the flames are drawn in one batch.
var _look: FireLook
var _ash: Texture2D
var _flames: Array[Texture2D] = []
var _flame_atlas: Texture2D
var _flame_rows := PackedFloat32Array()
var _smoke: Array[Texture2D] = []
var _embers: Array[Texture2D] = []
## The nudged grid corners ((cols + 1) x (rows + 1), row by row; _corner).
var _corners := PackedVector2Array()

## What's drawn. It's worked out again every REBUILD_EVERY, and only if a
## cell has changed since (_state): burning and scorched ground (one mesh
## each), the glow bands along the fronts (one mesh), the flames
## (Vector4(y, x, sheet, frame offset), back to front), and the spots
## sparks and smoke rise from ([spot, forward, hash]).
var _state := PackedByteArray()
var _burning_mesh := _Mesh.new()
var _scorched_mesh := _Mesh.new()
var _band_mesh := _Mesh.new()
var _flame_list: Array[Vector4] = []
var _spark_spots: Array = []
var _smoke_spots: Array = []
var _rebuild_in := 0.0
var _fronts_due := false
## The layers, bottom to top: ground (ash and scorched), one per ember
## texture (pulsed by fading the node, never redrawn for it), the glow
## bands, the flames (redrawn FLAME_FPS times a second), and the sparks and
## smoke (every frame). Only what has changed is redrawn (the fade and
## flame frame each was last drawn at).
var _ground_layer: Node2D
var _ember_layers: Array[Node2D] = []
var _band_layer: Node2D
var _flame_layer: Node2D
var _fx_layer: Node2D
var _drawn_fade := -1.0
var _drawn_tick := -1
## Floor beyond the grid that's ash once the fire starts (our coordinates),
## the same cut into OUTSIDE_TILE tiles (one mesh), and what draws it (its
## ash, with a child per ember texture).
var outside: Array[Rect2] = []
var _outside_mesh := _Mesh.new()
var _outer: Node2D
var _outer_embers: Array[Node2D] = []
var _outer_fade := -1.0


## Lays the grid over `rect` (our coordinates) and works out the order the
## cells catch in from `seed` (the same on every copy).
func setup(rect: Rect2, seed: int) -> void:
	origin = rect.position
	cols = maxi(ceili(rect.size.x / CELL), 1)
	rows = maxi(ceili(rect.size.y / CELL), 1)
	var n := cols * rows
	_douse.resize(n)
	_douse.fill(-1.0)
	_spot.resize(n)
	_spot.fill(-1.0)
	_order = burn_order(cols, rows, seed)
	_clear = _order.duplicate()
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
	_corners.resize((cols + 1) * (rows + 1))
	for y in rows + 1:
		for x in cols + 1:
			_corners[y * (cols + 1) + x] = _nudged_corner(x, y)
	_load_art()


## The floor round the grid (our coordinates; any overlap with the grid is
## cut away): ash once the fire starts.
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


## The parts of `r` outside `hole` (up to four rects).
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


## Whether `pos` is on the floor beyond the grid.
func _outside_at(pos: Vector2) -> bool:
	for r in outside:
		if r.has_point(pos):
			return true
	return false


## The order the cells of a cols x rows grid catch in, from `seed` (row by
## row): for each, the share of the grid that has caught before it.
static func burn_order(c: int, r: int, seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := c * r
	# The ground: a smooth noise from a coarse lattice, plus a little per cell.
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
	# The core, the stretch and the arms.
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
	# How far (in fire-crossing time) every cell is from the core: a step
	# along the stretch costs less.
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
	# The fire comes in from the edge, always catching next the cell farthest
	# from the core of those beside what's burning (so the grass left stays
	# in one piece and is round the core at the last).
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


## The share of the arena burnt with `progress` (0..1) of stage two's damage
## done.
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


## A min-heap of [time, cell].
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


# --- State --------------------------------------------------------------------------

func start(at: float) -> void:
	if started_at < 0.0:
		started_at = at
		_rebuild_in = 0.0


## Creeps on towards `target` (share of the arena burnt; never back).
func advance(target: float, delta: float) -> void:
	if is_started() and out_at < 0.0 and target > level:
		level = minf(target, level + LEVEL_RATE * delta)


func is_started() -> bool:
	return started_at >= 0.0


## Dies down (the Mole is dead).
func put_out(at: float) -> void:
	if out_at < 0.0:
		out_at = at


func _cell_at(pos: Vector2) -> int:
	var g := ((pos - origin) / CELL).floor()
	if g.x < 0 or g.y < 0 or g.x >= cols or g.y >= rows:
		return -1
	return int(g.y) * cols + int(g.x)


## Whether cell `i` has caught by now (whether or not it's smothered).
func _caught(i: int) -> bool:
	return is_started() and _order[i] < level


func _burning(i: int) -> bool:
	if not is_started() or out_at >= 0.0 or now < _douse[i]:
		return false
	return _order[i] < level or now < _spot[i]


## Whether the ground at `pos` (our coordinates) is on fire (the floor
## beyond the grid is, while the fire burns).
func burning_at(pos: Vector2) -> bool:
	var i := _cell_at(pos)
	if i < 0:
		return is_started() and out_at < 0.0 and _outside_at(pos)
	return _burning(i)


## Earth smothers the fire `radius` round `at` (our coordinates).
func douse(at: Vector2, radius: float) -> void:
	_each_cell_near(at, radius, func(i: int, k: float) -> void:
		_douse[i] = maxf(_douse[i], now + DOUSE_TIME + (1.0 - k) * DOUSE_EDGE_LAG)
		_spot[i] = -1.0)
	_rebuild_in = 0.0


## A pinecone lands burning at `at` (our coordinates).
func light_spot(at: Vector2) -> void:
	if not is_started() or out_at >= 0.0:
		return
	_each_cell_near(at, SPOT_RADIUS, func(i: int, _k: float) -> void:
		_spot[i] = maxf(_spot[i], now + SPOT_TIME))
	_rebuild_in = 0.0


## Calls `f(cell, how far out from `at`, 0..1)` for each cell whose middle is
## within `radius` of `at`.
func _each_cell_near(at: Vector2, radius: float, f: Callable) -> void:
	var lo := ((at - Vector2.ONE * radius - origin) / CELL).floor()
	var hi := ((at + Vector2.ONE * radius - origin) / CELL).floor()
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y), rows - 1) + 1):
		for x in range(maxi(int(lo.x), 0), mini(int(hi.x), cols - 1) + 1):
			var mid := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			var d := mid.distance_to(at)
			if d <= radius:
				f.call(y * cols + x, d / radius)


## The share of the grid burning now (for tests and tuning).
func burning_share() -> float:
	var count := 0
	for i in cols * rows:
		if _burning(i):
			count += 1
	return float(count) / maxf(cols * rows, 1)


## Whether the Mole may be at `pos` (our coordinates): on the grid, and
## nothing within CLEAR_RADIUS has caught (smothered or not).
func clear_at(pos: Vector2) -> bool:
	var i := _cell_at(pos)
	return i >= 0 and (not is_started() or _clear[i] >= level)


## A way from `from` to `to` (our coordinates) through ground the Mole may
## be on: points to head for in turn, ending at `to` (or, if it can't get
## there, the nearest it can). Short cuts are taken where the line is clear.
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
	# Short cuts.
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


## The nearest place to `pos` inside `within` (our coordinates) the Mole may
## be (`pos` itself if there's nowhere).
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


# --- Drawing ------------------------------------------------------------------------
#
# Kept cheap for the web build (it fell to 30 fps once the fire came): each
# layer is one triangle mesh drawn in one call, built only when the cells
# change, and the per-frame work is just fading layers, the flames' frames
# (FLAME_FPS) and the sparks and smoke.

## Triangles to draw in one call: strips of quads, each strip its own run
## (textures are laid on world-aligned from the run's first point, kept near
## 0 as TideLook.world_uvs does: far-out UVs smear on the mobile renderer).
class _Mesh:
	var points := PackedVector2Array()
	## Per-point colours (only kept if `coloured`; draw_coloured).
	var coloured := false
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	## Where each run starts in `points`.
	var runs := PackedInt32Array()
	var _uvs := {}
	var _white := PackedColorArray()

	func is_empty() -> bool:
		return indices.is_empty()

	## Adds the strip between polylines `top` and `bottom` (as many points
	## each), coloured `top_color` along the top and `bottom_color` along the
	## bottom.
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
			# Split each quad along whichever diagonal keeps both halves
			# inside it (corners are nudged, so a quad can be a little bent).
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

	## UVs laying a texture of `size` on world-aligned.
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

	## Draws it on `item` in one call, `texture` tinted `color`.
	func draw(item: CanvasItem, texture: Texture2D, color: Color) -> void:
		if indices.is_empty():
			return
		if _white.size() != points.size():
			_white.resize(points.size())
		_white.fill(color)
		RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, points,
			_white, uvs(texture.get_size()), PackedInt32Array(), PackedFloat32Array(),
			texture.get_rid())

	## Draws it on `item` in one call, untextured, in its own colours.
	func draw_coloured(item: CanvasItem) -> void:
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices,
				points, colors)


func _load_art() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # (the ash tiles; long runs smeared without)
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


## Packs the flame sheets one above the other (2 px apart) in one texture.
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
	# The ground one frame, the fronts the next (halves the longest frame).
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
		if fade != _outer_fade:
			_outer_fade = fade
			_outer.queue_redraw()
			for layer in _outer_embers:
				layer.queue_redraw()
		for i in _outer_embers.size():
			_outer_embers[i].visible = live
			_outer_embers[i].self_modulate.a = _ember_glow(i, time) * fade


## A grid corner, nudged (the same on every copy; corners on the grid's
## outside edge stay on it).
func _corner(x: int, y: int) -> Vector2:
	return _corners[y * (cols + 1) + x]


func _nudged_corner(x: int, y: int) -> Vector2:
	var h := FireLook.hash_of(x * 7919 + y * 104729 + 17)
	var j := Vector2(float(h % 1000) / 500.0 - 1.0, float((h >> 10) % 1000) / 500.0 - 1.0) * JITTER
	if x == 0 or x == cols:
		j.x = -JITTER if x == 0 else JITTER
	if y == 0 or y == rows:
		j.y = -JITTER if y == 0 else JITTER
	return origin + Vector2(x, y) * CELL + j


## Works out the ground again, if any cell has changed (true if so; the
## fronts are then due).
func _rebuild_ground() -> bool:
	var n := cols * rows
	var state := PackedByteArray()  # 0 grass, 1 burning, 2 scorched
	state.resize(n)
	var lit := out_at < 0.0
	for i in n:
		var caught := _order[i] < level
		var spot := _spot[i]
		if lit and now >= _douse[i] and (caught or now < spot):
			state[i] = 1
		elif caught or (spot > 0.0 and now >= spot):
			state[i] = 2
	if state == _state:
		return false
	_state = state
	_burning_mesh = _Mesh.new()
	_scorched_mesh = _Mesh.new()
	var stride := cols + 1
	for y in rows:
		var x := 0
		while x < cols:
			var s := state[y * cols + x]
			if s == 0:
				x += 1
				continue
			var x1 := x
			while x1 + 1 < cols and state[y * cols + x1 + 1] == s:
				x1 += 1
			(_burning_mesh if s == 1 else _scorched_mesh).strip(
				_corners.slice(y * stride + x, y * stride + x1 + 2),
				_corners.slice((y + 1) * stride + x, (y + 1) * stride + x1 + 2))
			x = x1 + 1
	return true


## Works out the fronts again from the cells (_state): the glow bands,
## flames, sparks and smoke.
func _rebuild_fronts() -> void:
	var state := _state
	var stride := cols + 1
	_band_mesh = _Mesh.new()
	_band_mesh.coloured = true
	# Fronts: edges between a burning cell and one that isn't, in runs
	# [polyline, forward (towards the unburnt grass), key].
	var fronts := []
	for y in range(1, rows):
		var x := 0
		while x < cols:
			var a := state[(y - 1) * cols + x] == 1
			var b := state[y * cols + x] == 1
			if a == b:
				x += 1
				continue
			var x1 := x
			while x1 + 1 < cols and (state[(y - 1) * cols + x1 + 1] == 1) == a \
					and (state[y * cols + x1 + 1] == 1) == b:
				x1 += 1
			var line := _corners.slice(y * stride + x, y * stride + x1 + 2)
			fronts.append([line, Vector2.DOWN if a else Vector2.UP, y * 131 + x])
			x = x1 + 1
	for x in range(1, cols):
		var y := 0
		while y < rows:
			var a := state[y * cols + x - 1] == 1
			var b := state[y * cols + x] == 1
			if a == b:
				y += 1
				continue
			var y1 := y
			while y1 + 1 < rows and (state[(y1 + 1) * cols + x - 1] == 1) == a \
					and (state[(y1 + 1) * cols + x] == 1) == b:
				y1 += 1
			var line := PackedVector2Array()
			for cy in range(y, y1 + 2):
				line.append(_corner(x, cy))
			fronts.append([line, Vector2.RIGHT if a else Vector2.LEFT, 70001 + x * 131 + y])
			y = y1 + 1
	_edge_fronts(state, fronts)
	_place_flames(fronts)


## Fronts along the grid's own edge, where the burning floor beyond it
## meets a cell that isn't burning (added to `fronts`).
func _edge_fronts(state: PackedByteArray, fronts: Array) -> void:
	if outside.is_empty():
		return
	for side in 4:
		var out_dir: Vector2 = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][side]
		var across := side < 2  # (runs along x)
		var count := cols if across else rows
		var i := 0
		while i < count:
			if not _edge_hot(state, i, side):
				i += 1
				continue
			var i1 := i
			while i1 + 1 < count and _edge_hot(state, i1 + 1, side):
				i1 += 1
			var line := PackedVector2Array()
			for k in range(i, i1 + 2):
				match side:
					0: line.append(_corner(k, 0))
					1: line.append(_corner(k, rows))
					2: line.append(_corner(0, k))
					_: line.append(_corner(cols, k))
			fronts.append([line, -out_dir, 200001 + side * 9973 + i])
			i = i1 + 1


## Whether the `i`th cell along grid edge `side` (0 top, 1 bottom, 2 left,
## 3 right) isn't burning but the floor just beyond it is.
func _edge_hot(state: PackedByteArray, i: int, side: int) -> bool:
	var cell := Vector2i(i, 0 if side == 0 else rows - 1) if side < 2 \
		else Vector2i(0 if side == 2 else cols - 1, i)
	if state[cell.y * cols + cell.x] == 1:
		return false
	var out_dir: Vector2 = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][side]
	return _outside_at(origin + (Vector2(cell) + Vector2(0.5, 0.5) + out_dir) * CELL)


## The glow bands, flames, sparks and smoke along `fronts`.
func _place_flames(fronts: Array) -> void:
	_flame_list.clear()
	_spark_spots.clear()
	_smoke_spots.clear()
	for f: Array in fronts:
		var edge: PackedVector2Array = f[0]
		var fwd: Vector2 = f[1]
		var key: int = f[2]
		_band(edge, fwd * HEAT_DEPTH, HEAT_GLOW)
		_band(edge, -fwd * SMOULDER_DEPTH, SMOULDER_GLOW)
		var back := -fwd * (absf(fwd.x) * 6.0 + maxf(0.0, -fwd.y) * 14.0)
		var j := 0
		for at: Vector2 in FireLook.along(edge, FLAME_GAP):
			var h := FireLook.hash_of(key * 4099 + j)
			var spot := at + back + fwd * (float(h % 5) - 2.0)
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
			j += 1
	_flame_list.sort()


## A band from `edge` (colour `color`) fading out to nothing `offset` away
## from it (as TideLook.band).
func _band(edge: PackedVector2Array, offset: Vector2, color: Color) -> void:
	var far := PackedVector2Array()
	far.resize(edge.size())
	for i in edge.size():
		far[i] = edge[i] + offset
	_band_mesh.strip(edge, far, color, Color(color, 0.0))


## 1 while it burns, down to 0 as it dies.
func _fade() -> float:
	return clampf(1.0 - (now - out_at) / DIE_TIME, 0.0, 1.0) if out_at >= 0.0 else 1.0


## How bright ember layer `i` glows now (before fading).
static func _ember_glow(i: int, time: float) -> float:
	return clampf(0.55 + 0.35 * sin(time * EMBER_PULSE + i * PI) + 0.1 * sin(time * 7.3 + i), 0.0, 1.0)


## The ash on the floor beyond the grid (drawn by _outer; its embers by
## _outer_embers).
func _draw_outside() -> void:
	if not is_started() or _ash == null:
		return
	_outside_mesh.draw(_outer, _ash, Color(1, 1, 1, 0.94) if _fade() > 0.0 else SCORCHED)


func _draw_outside_embers(i: int) -> void:
	if is_started() and _ash != null:
		_outside_mesh.draw(_outer_embers[i], _embers[i], Color.WHITE)


func _draw_ground() -> void:
	if not is_started() or _ash == null:
		return
	var fade := _fade()
	_scorched_mesh.draw(_ground_layer, _ash, Color(SCORCHED, SCORCHED.a * maxf(fade, 0.55)))
	_burning_mesh.draw(_ground_layer, _ash, Color(1, 1, 1, 0.94) if fade > 0.0 else SCORCHED)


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
		_flame_layer.draw_texture_rect_region(_flame_atlas,
			Rect2(floorf(e.y - w / 2.0), floorf(e.x - hgt + 2.0), w, hgt),
			Rect2(frame * w, _flame_rows[sheet], w, hgt))


## The sparks, then the smoke (each kind together, so they batch).
func _draw_fx() -> void:
	if not is_started() or _ash == null:
		return
	var fade := _fade()
	var time := now - started_at
	for a: Array in _spark_spots:
		_spark(a[0], a[2], time, fade)
	for a: Array in _smoke_spots:
		_look.rising(_smoke, a[0], a[1], a[2], SMOKE_LIFE, SMOKE_RISE, SMOKE_ALPHA * fade, 24.0)


## A spark flying up off a flame (as fire_look.gd's).
func _spark(at: Vector2, h: int, time: float, fade: float) -> void:
	var life := 0.8 * (0.7 + 0.6 * float((h >> 3) % 10) / 10.0)
	var phase := fposmod(time / life + float((h >> 7) % 100) / 100.0, 1.0)
	var age := phase * life
	var drift := (float((h >> 13) % 21) - 10.0) * age * 2.0
	var spot := at + Vector2(drift + sin(age * 9.0 + h) * 2.0, -12.0 - age * 70.0)
	var c := SPARK_HOT.lerp(SPARK_DIM, phase)
	c.a = (1.0 - phase * phase) * fade
	_fx_layer.draw_rect(Rect2(spot.floor(), Vector2.ONE), c)
