extends Node2D
## Siege mode's map (scripts/siege/siege_game.gd): a hub with the crystal at
## (0, 0) and lanes running out of it, east, west, north and south, one per
## squad (a local game: east and west).
##
## The hub is one of a few hand-made layouts (HUB_LAYOUTS, picked by the run
## seed). Each lane is built by seed from pieces (see _piece): a neck (the
## stretch every squad may enter; the gate stands across its hub end), middle
## pieces, and a mouth where enemies come in. Every lane in a run gets the
## same kinds of middle piece in the same order (fair), each mirrored and
## shifted its own way. Lanes start with START_PIECES middle pieces and grow
## by one each act (set_act), so the mouth moves out.
##
## Everything is laid out on a grid of CELL px cells: floor cells (in a hub,
## lane or piece rectangle, not in a piece's block), and walls: BraidBlocks
## filling every other cell within WALL_CELLS of the floor, merged into as
## few rectangles as it takes. The floor is the act theme's ground tiled
## under it. Beyond the walls is the black backdrop.
##
## Lane coordinates: u runs from 0 at the hub's edge out along the lane, v
## across it (0 = the lane's middle line where it leaves the hub).

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const BraidBlock := preload("res://scripts/braid/braid_block.gd")
const SunShadows := preload("res://scripts/sun_shadows.gd")
const ActTheme := preload("res://scripts/act_theme.gd")
const FLOOR_TEXTURE := preload("res://assets/meadow/environment/background-1.png")

const CELL := 16.0
## Wall thickness round the floor, in cells.
const WALL_CELLS := 2
const HUB := Rect2(-360, -240, 720, 480)
const LANE_HALF := 80.0
const NECK_LENGTH := 320.0
const PIECE_LENGTH := 320.0
const MOUTH_LENGTH := 192.0
## Middle pieces at the start, and the most a lane ever has (after the last act).
const START_PIECES := 2
const MAX_PIECES := 5
## The kinds of middle piece (see _piece).
const PIECE_KINDS := ["straight", "shift", "choke", "fork", "field", "bumps"]
## How far a "shift" piece moves the lane sideways (it stays within one of
## -SHIFT, 0, +SHIFT of the lane's middle line).
const SHIFT := 64.0
## Where a lane's gate stands (u), and how thick it is.
const GATE_U := 8.0
const GATE_THICKNESS := 16.0
## Directions, in the order lanes are handed out: east and west first (a
## local game's two), then north and south.
const DIRECTIONS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]
## Hand-made hubs: obstacle blocks (world rects) in the hub, by layout. The
## middle (round the crystal) and the four lane mouths are kept clear.
const HUB_LAYOUTS := [
	# Four corner pillars.
	[Rect2(-232, -152, 48, 48), Rect2(184, -152, 48, 48), Rect2(-232, 104, 48, 48), Rect2(184, 104, 48, 48)],
	# Corner L-walls round the crystal.
	[Rect2(-200, -168, 96, 32), Rect2(-200, -136, 32, 64), Rect2(104, -168, 96, 32), Rect2(168, -136, 32, 64),
		Rect2(-200, 136, 96, 32), Rect2(-200, 72, 32, 64), Rect2(104, 136, 96, 32), Rect2(168, 72, 32, 64)],
	# Low cover rows above and below.
	[Rect2(-264, -176, 128, 32), Rect2(136, -176, 128, 32), Rect2(-264, 144, 128, 32), Rect2(136, 144, 128, 32),
		Rect2(-40, -200, 80, 24), Rect2(-40, 176, 80, 24)],
	# Rubble scatter.
	[Rect2(-296, -184, 32, 32), Rect2(-168, -120, 48, 32), Rect2(128, -184, 32, 48), Rect2(232, -104, 48, 32),
		Rect2(-264, 104, 48, 32), Rect2(-136, 152, 32, 32), Rect2(152, 120, 48, 32), Rect2(264, 168, 32, 32)],
]

## One per lane: {"dir": Vector2i, "kinds": [middle piece kinds], "flip":
## +-1 (mirrors v), "shifts": [-1/1 per shift piece], "pieces": how many
## middle pieces show now, "length": u where the lane ends now, "gate":
## Rect2 (world), "spawn": Rect2 (world), "xform": Transform2D (u, v) ->
## world}.
var lanes: Array[Dictionary] = []
var hub_blocks: Array = []
## The grid: origin of cell (0, 0), size.
var origin := Vector2.ZERO
var cols := 0
var rows := 0
## Per cell: 1 = floor.
var floor_cells := PackedByteArray()
## Per cell: the lane it's in (-1: the hub, or not floor).
var lane_of := PackedInt32Array()
## Per cell: how far along its lane (u) it is (0 in the hub).
var u_of := PackedFloat32Array()
## Per cell: 1 = no building (round the crystal, gates, spawn areas).
var no_build := PackedByteArray()
## Every floor rectangle (world) of the current layout.
var floor_rects: Array = []
## The wall rectangles (world) of the current layout.
var wall_rects: Array = []

var _built: Array[Node] = []


## Lays out `lane_count` lanes (2 to 4) from `rng_seed`, then builds act 0.
func setup(rng_seed: int, lane_count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	hub_blocks = HUB_LAYOUTS[rng.randi() % HUB_LAYOUTS.size()]
	# One run of middle pieces every lane shares (no two of a kind in a row).
	var kinds: Array = []
	for i in MAX_PIECES:
		var options := PIECE_KINDS.duplicate()
		if not kinds.is_empty():
			options.erase(kinds[-1])
		kinds.append(options[rng.randi() % options.size()])
	lanes.clear()
	for i in clampi(lane_count, 1, DIRECTIONS.size()):
		var dir: Vector2i = DIRECTIONS[i]
		var shifts: Array = []
		for k in MAX_PIECES:
			shifts.append(-1 if rng.randf() < 0.5 else 1)
		lanes.append({
			"dir": dir,
			"kinds": kinds,
			"flip": -1.0 if rng.randf() < 0.5 else 1.0,
			"shifts": shifts,
			"pieces": START_PIECES,
			"xform": _lane_xform(dir),
		})
	_size_grid()
	set_act(0)


## Grows every lane to START_PIECES + `act` middle pieces and rebuilds the
## floor, walls and grid.
func set_act(act: int) -> void:
	for lane in lanes:
		lane["pieces"] = clampi(START_PIECES + act, 1, MAX_PIECES)
	_rebuild()


## (u, v) along lane `dir` -> world.
static func _lane_xform(dir: Vector2i) -> Transform2D:
	match dir:
		Vector2i(1, 0):
			return Transform2D(Vector2(1, 0), Vector2(0, 1), Vector2(HUB.end.x, 0))
		Vector2i(-1, 0):
			return Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(HUB.position.x, 0))
		Vector2i(0, -1):
			return Transform2D(Vector2(0, -1), Vector2(1, 0), Vector2(0, HUB.position.y))
	return Transform2D(Vector2(0, 1), Vector2(-1, 0), Vector2(0, HUB.end.y))


## A rect in lane coordinates -> world.
static func lane_rect(xform: Transform2D, r: Rect2) -> Rect2:
	var a := xform * r.position
	var b := xform * r.end
	return Rect2(a.min(b), (a - b).abs())


# --- Pieces -------------------------------------------------------------------

## A piece of kind `kind` starting at u = `at` with the lane's middle line at
## v = `o` (`flip` mirrors it, `shift` picks a shift's way):
## {"floors": [Rect2], "blocks": [Rect2], "out": the middle line after it}.
static func _piece(kind: String, at: float, o: float, flip: float, shift: int) -> Dictionary:
	var h := LANE_HALF
	var L := PIECE_LENGTH
	var floors: Array = []
	var blocks: Array = []
	var out := o
	match kind:
		"shift":
			out = o + SHIFT * shift
			if absf(out) > SHIFT:
				out = o - SHIFT * shift
			floors.append(Rect2(at, o - h, L / 2.0 + 32.0, h * 2.0))
			floors.append(Rect2(at + L / 2.0 - 32.0, out - h, L / 2.0 + 32.0, h * 2.0))
		"choke":
			floors.append(Rect2(at, o - h, L, h * 2.0))
			blocks.append(Rect2(at + 112, o - h, 96, h - 32))
			blocks.append(Rect2(at + 112, o + 32, 96, h - 32))
		"fork":
			floors.append(Rect2(at, o - h, L, h * 2.0))
			blocks.append(Rect2(at + 64, o - 24, L - 128, 48))
		"field":
			floors.append(Rect2(at, o - h, L, h * 2.0))
			floors.append(Rect2(at + 48, o - 144, L - 96, 288))
			blocks.append(Rect2(at + 144, o - 16, 32, 32))
		"bumps":
			floors.append(Rect2(at, o - h, L, h * 2.0))
			blocks.append(Rect2(at + 80, o + 32 * flip - (0.0 if flip > 0 else h - 32), 48, h - 32))
			blocks.append(Rect2(at + 192, o - (h if flip > 0 else -32), 48, h - 32))
		_:  # "straight"
			floors.append(Rect2(at, o - h, L, h * 2.0))
	return {"floors": floors, "blocks": blocks, "out": out}


## Every floor and block rect of lane `lane` with `pieces` middle pieces, in
## lane coordinates: {"floors", "blocks", "length", "end_o" (the middle line
## at the mouth)}.
func _lane_shape(lane: Dictionary, pieces: int) -> Dictionary:
	var floors: Array = [Rect2(0, -LANE_HALF, NECK_LENGTH, LANE_HALF * 2.0)]
	var blocks: Array = []
	var at := NECK_LENGTH
	var o := 0.0
	for i in pieces:
		var piece := _piece(lane["kinds"][i], at, o, lane["flip"], lane["shifts"][i])
		floors.append_array(piece["floors"])
		blocks.append_array(piece["blocks"])
		o = piece["out"]
		at += PIECE_LENGTH
	floors.append(Rect2(at, o - LANE_HALF, MOUTH_LENGTH, LANE_HALF * 2.0))
	return {"floors": floors, "blocks": blocks, "length": at + MOUTH_LENGTH, "end_o": o}


# --- Grid ---------------------------------------------------------------------

## Sizes the grid for every lane at its longest, so growing never moves it.
func _size_grid() -> void:
	var box := HUB
	for lane in lanes:
		var shape := _lane_shape(lane, MAX_PIECES)
		for r: Rect2 in shape["floors"]:
			box = box.merge(lane_rect(lane["xform"], r))
	box = box.grow(CELL * (WALL_CELLS + 2))
	origin = (box.position / CELL).floor() * CELL
	cols = ceili((box.end.x - origin.x) / CELL)
	rows = ceili((box.end.y - origin.y) / CELL)


func cell_of(world: Vector2) -> Vector2i:
	return Vector2i(floori((world.x - origin.x) / CELL), floori((world.y - origin.y) / CELL))


func cell_center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows


func is_floor(c: Vector2i) -> bool:
	return in_grid(c) and floor_cells[c.y * cols + c.x] == 1


func is_floor_at(world: Vector2) -> bool:
	return is_floor(cell_of(world))


## The lane `world` is in (-1: the hub or nowhere).
func lane_at(world: Vector2) -> int:
	var c := cell_of(world)
	return lane_of[c.y * cols + c.x] if in_grid(c) else -1


## How far along its lane `world` is (0 in the hub).
func u_at(world: Vector2) -> float:
	var c := cell_of(world)
	return u_of[c.y * cols + c.x] if in_grid(c) else 0.0


## The nearest floor cell's centre to `world` (itself if it's floor).
func nearest_floor(world: Vector2) -> Vector2:
	var c := cell_of(world)
	if is_floor(c):
		return world
	for r in range(1, 12):
		var best := Vector2.INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if is_floor(n):
					var p := cell_center(n)
					if best == Vector2.INF or p.distance_squared_to(world) < best.distance_squared_to(world):
						best = p
		if best != Vector2.INF:
			return best
	return Vector2.ZERO


## Fills cells whose centres are inside `r` (world) with `value` in `arr`.
func _fill(arr: Variant, r: Rect2, value: Variant) -> void:
	var lo := cell_of(r.position + Vector2(0.5, 0.5))
	var hi := cell_of(r.end - Vector2(0.5, 0.5))
	for cy in range(maxi(lo.y, 0), mini(hi.y, rows - 1) + 1):
		for cx in range(maxi(lo.x, 0), mini(hi.x, cols - 1) + 1):
			arr[cy * cols + cx] = value


# --- Building ---------------------------------------------------------------------

func _rebuild() -> void:
	for node in _built:
		if is_instance_valid(node):
			node.queue_free()
	_built.clear()
	var n := cols * rows
	floor_cells = PackedByteArray()
	floor_cells.resize(n)
	floor_cells.fill(0)
	lane_of = PackedInt32Array()
	lane_of.resize(n)
	lane_of.fill(-1)
	u_of = PackedFloat32Array()
	u_of.resize(n)
	u_of.fill(0.0)
	no_build = PackedByteArray()
	no_build.resize(n)
	no_build.fill(0)
	floor_rects = [HUB]
	_fill(floor_cells, HUB, 1)
	var blocks: Array = hub_blocks.duplicate()
	for i in lanes.size():
		var lane := lanes[i]
		var xform: Transform2D = lane["xform"]
		var shape := _lane_shape(lane, lane["pieces"])
		lane["length"] = shape["length"]
		for r: Rect2 in shape["floors"]:
			var w := lane_rect(xform, r)
			floor_rects.append(w)
			_fill(floor_cells, w, 1)
			_fill(lane_of, w, i)
		for r: Rect2 in shape["blocks"]:
			blocks.append(lane_rect(xform, r))
		lane["gate"] = lane_rect(xform, Rect2(GATE_U, -LANE_HALF, GATE_THICKNESS, LANE_HALF * 2.0))
		var end_o: float = shape["end_o"]
		var length: float = shape["length"]
		lane["spawn"] = lane_rect(xform, Rect2(length - 144, end_o - LANE_HALF + 24, 96, LANE_HALF * 2.0 - 48))
		lane["end_o"] = end_o
		# No building by the gate or in the spawn area.
		_fill(no_build, lane_rect(xform, Rect2(-SiegeTuning.GATE_CLEAR, -LANE_HALF - 16,
			GATE_U + GATE_THICKNESS + SiegeTuning.GATE_CLEAR * 2.0, LANE_HALF * 2.0 + 32)), 1)
		_fill(no_build, lane_rect(xform, Rect2(length - 176, end_o - 144, 176, 288)), 1)
	for r: Rect2 in blocks:
		_fill(floor_cells, r, 0)
	# How far along its lane each lane cell is.
	for cy in rows:
		for cx in cols:
			var i := cy * cols + cx
			var lane_index := lane_of[i]
			if floor_cells[i] == 0:
				lane_of[i] = -1
				continue
			if lane_index >= 0:
				var local: Vector2 = lanes[lane_index]["xform"].affine_inverse() * cell_center(Vector2i(cx, cy))
				u_of[i] = local.x
	_fill(no_build, Rect2(-SiegeTuning.CRYSTAL_CLEAR, -SiegeTuning.CRYSTAL_CLEAR,
		SiegeTuning.CRYSTAL_CLEAR * 2.0, SiegeTuning.CRYSTAL_CLEAR * 2.0), 1)
	_build_floor()
	_build_walls()


## floor_rects out to whole cells, as far as the walls start (_fill; the hub's
## sides are half-way through one).
func _floor_cells_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Rect2 in floor_rects:
		var from := (r.position / CELL).floor() * CELL
		out.append(Rect2(from, (r.end / CELL).ceil() * CELL - from))
	return out


## The act theme's ground under every floor rect, tiled on the world grid.
func _build_floor() -> void:
	var texture := ActTheme.environment("background", FLOOR_TEXTURE)
	for r: Rect2 in _floor_cells_rects():
		var ground := Sprite2D.new()
		ground.texture = texture
		ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		ground.centered = false
		ground.region_enabled = true
		# World-aligned, wrapped small (far-out regions smear on some renderers).
		var size := texture.get_size()
		ground.region_rect = Rect2(Vector2(fposmod(r.position.x, size.x), fposmod(r.position.y, size.y)), r.size)
		ground.position = r.position
		ground.z_index = -1111
		add_child(ground)
		_built.append(ground)


## Walls in every non-floor cell within WALL_CELLS of the floor, merged into
## rectangles (runs along each row, then runs stacked over the same columns).
func _build_walls() -> void:
	var wall := PackedByteArray()
	wall.resize(cols * rows)
	wall.fill(0)
	for cy in rows:
		for cx in cols:
			if floor_cells[cy * cols + cx] == 1:
				continue
			var near := false
			for dy in range(-WALL_CELLS, WALL_CELLS + 1):
				for dx in range(-WALL_CELLS, WALL_CELLS + 1):
					if is_floor(Vector2i(cx + dx, cy + dy)):
						near = true
						break
				if near:
					break
			if near:
				wall[cy * cols + cx] = 1
	# Row runs -> rectangles: {key "x0,x1" -> rect still growing down}.
	wall_rects = []
	var open := {}
	for cy in rows + 1:
		var runs := {}
		if cy < rows:
			var cx := 0
			while cx < cols:
				if wall[cy * cols + cx] == 0:
					cx += 1
					continue
				var start := cx
				while cx < cols and wall[cy * cols + cx] == 1:
					cx += 1
				runs["%d,%d" % [start, cx]] = Vector2i(start, cx)
		for key: String in open.keys():
			if not runs.has(key):
				wall_rects.append(open[key])
				open.erase(key)
		for key: String in runs:
			var run: Vector2i = runs[key]
			if open.has(key):
				var r: Rect2 = open[key]
				open[key] = Rect2(r.position, r.size + Vector2(0, CELL))
			else:
				open[key] = Rect2(origin + Vector2(run.x * CELL, cy * CELL), Vector2((run.y - run.x) * CELL, CELL))
	var blocks := []
	for r: Rect2 in wall_rects:
		var block := BraidBlock.new()
		block.position = r.position
		block.size = r.size
		block.own_shadow = false  # (light_walls, below)
		add_child(block)
		_built.append(block)
		blocks.append(block)
	var ground: Array = _floor_cells_rects()
	var void_rects := SunShadows.outside(Rect2(origin, Vector2(cols, rows) * CELL), ground + wall_rects)
	SunShadows.light_walls(self, blocks, [], ActTheme.shadow_ink(), BraidBlock.SHADOW_Z, void_rects)


## Whether a defense's footprint centred on `at` fits: on floor, clear of the
## crystal, gates and spawn areas. Returns the lane it's in (-1 the hub) or
## -2 if it doesn't fit.
func footprint_lane(at: Vector2) -> int:
	var half := SiegeTuning.FOOTPRINT / 2.0
	var lane := -2
	for dy in [-half + 1.0, half - 1.0]:
		for dx in [-half + 1.0, half - 1.0]:
			var c := cell_of(at + Vector2(dx, dy))
			if not is_floor(c) or no_build[c.y * cols + c.x] == 1:
				return -2
			lane = lane_of[c.y * cols + c.x]
	return lane


## A random point in lane `index`'s spawn area that's floor.
func spawn_point(index: int, rng: RandomNumberGenerator = null) -> Vector2:
	var r: Rect2 = lanes[index]["spawn"]
	for i in 12:
		var p := Vector2(
			r.position.x + (rng.randf() if rng else randf()) * r.size.x,
			r.position.y + (rng.randf() if rng else randf()) * r.size.y)
		if is_floor_at(p):
			return p
	return nearest_floor(r.get_center())


## The whole map's floor bounds (world).
func bounds() -> Rect2:
	var box := HUB
	for r: Rect2 in floor_rects:
		box = box.merge(r)
	return box
