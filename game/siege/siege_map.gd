extends Node2D
## Lane coordinates: u runs from 0 at the hub's edge out along the lane, v
## across it (0 = the lane's middle line where it leaves the hub).

const BraidBlock := preload("res://game/braid/braid_block.gd")
const SiegeStrip := preload("res://game/siege/siege_strip.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const FLOOR_TEXTURE := preload("res://assets/meadow/environment/background-1.png")

const STRIP_DIR := "res://levels/siege/strips/"
const CELL := SiegeStrip.CELL
const WALL_CELLS := 2
# Its edges are on the grid, or strips wouldn't come out as they were drawn.
const HUB := Rect2(-368, -240, 736, 480)
const LANE_HALF := SiegeStrip.LANE_HALF
const NECK_LENGTH := 320.0
const MOUTH_LENGTH := 192.0
const START_STRIPS := 2
const MAX_STRIPS := 5
const HUB_PLATES := [Vector2(-96, -48), Vector2(-96, 48)]
const NECK_PLATES := [Vector2(96, -64), Vector2(96, 64), Vector2(192, -16), Vector2(192, 16)]
const DIRECTIONS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]
const HUB_LAYOUTS := [
	[Rect2(-232, -152, 48, 48), Rect2(184, -152, 48, 48), Rect2(-232, 104, 48, 48), Rect2(184, 104, 48, 48)],
	[Rect2(-200, -168, 96, 32), Rect2(-200, -136, 32, 64), Rect2(104, -168, 96, 32), Rect2(168, -136, 32, 64),
		Rect2(-200, 136, 96, 32), Rect2(-200, 72, 32, 64), Rect2(104, 136, 96, 32), Rect2(168, 72, 32, 64)],
	[Rect2(-264, -176, 128, 32), Rect2(136, -176, 128, 32), Rect2(-264, 144, 128, 32), Rect2(136, 144, 128, 32),
		Rect2(-40, -200, 80, 24), Rect2(-40, 176, 80, 24)],
	[Rect2(-296, -184, 32, 32), Rect2(-168, -120, 48, 32), Rect2(128, -184, 32, 48), Rect2(232, -104, 48, 32),
		Rect2(-264, 104, 48, 32), Rect2(-136, 152, 32, 32), Rect2(152, 120, 48, 32), Rect2(264, 168, 32, 32)],
]

static var _strips := {}

var lanes: Array[Dictionary] = []
var hub_blocks: Array = []
var origin := Vector2.ZERO
var cols := 0
var rows := 0
var floor_cells := PackedByteArray()
var lane_of := PackedInt32Array()
var u_of := PackedFloat32Array()
var plates: Array[Dictionary] = []
var floor_rects: Array = []
var wall_rects: Array = []

var _built: Array[Node] = []


static func strips() -> Dictionary:
	if _strips.is_empty():
		var files := Array(ResourceLoader.list_directory(STRIP_DIR))
		# Every squad's game has to build the same lanes from the run's seed.
		files.sort()
		for file: String in files:
			if not file.ends_with(".tscn"):
				continue
			var strip: Node = (load(STRIP_DIR + file) as PackedScene).instantiate()
			if strip is SiegeStrip:
				for problem: String in strip.problems():
					push_warning("%s%s: %s" % [STRIP_DIR, file, problem])
				_strips[file.get_basename()] = strip.shape()
			strip.free()
	return _strips


func setup(rng_seed: int, squads: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	hub_blocks = HUB_LAYOUTS[rng.randi() % HUB_LAYOUTS.size()]
	var names: Array = []
	for i in MAX_STRIPS:
		var options := strips().keys()
		if not names.is_empty() and options.size() > 1:
			options.erase(names[-1])
		names.append(options[rng.randi() % options.size()])
	lanes.clear()
	for i in clampi(squads, 1, DIRECTIONS.size()):
		var dir: Vector2i = DIRECTIONS[i]
		var turned: Array = []
		for k in MAX_STRIPS:
			turned.append(rng.randf() < 0.5)
		lanes.append({
			"dir": dir,
			"strips": names,
			"turned": turned,
			"strip_count": START_STRIPS,
			"xform": _lane_xform(dir),
		})
	_size_grid()
	set_act(0)


func set_act(act: int) -> void:
	for lane in lanes:
		lane["strip_count"] = clampi(START_STRIPS + act, 1, MAX_STRIPS)
	_rebuild()


static func _lane_xform(dir: Vector2i) -> Transform2D:
	match dir:
		Vector2i(1, 0):
			return Transform2D(Vector2(1, 0), Vector2(0, 1), Vector2(HUB.end.x, 0))
		Vector2i(-1, 0):
			return Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(HUB.position.x, 0))
		Vector2i(0, -1):
			return Transform2D(Vector2(0, -1), Vector2(1, 0), Vector2(0, HUB.position.y))
	return Transform2D(Vector2(0, 1), Vector2(-1, 0), Vector2(0, HUB.end.y))


static func lane_rect(xform: Transform2D, r: Rect2) -> Rect2:
	var a := xform * r.position
	var b := xform * r.end
	return Rect2(a.min(b), (a - b).abs())


func _lane_shape(lane: Dictionary, count: int) -> Dictionary:
	var floors: Array = [Rect2(0, -LANE_HALF, NECK_LENGTH, LANE_HALF * 2.0)]
	var blocks: Array = []
	var lane_plates: Array = HUB_PLATES + NECK_PLATES
	var at := NECK_LENGTH
	var o := 0.0
	for i in count:
		var strip: Dictionary = strips()[lane["strips"][i]]
		var way := -1.0 if lane["turned"][i] else 1.0
		if absf(o + strip["exit"] * way) > SiegeStrip.MAX_EXIT:
			way = -way  # Or the lane would wander off to one side.
		var place := func(r: Rect2) -> Rect2:
			return Rect2(at + r.position.x, o + (r.position.y if way > 0.0 else -r.end.y), r.size.x, r.size.y)
		floors.append_array(strip["floors"].map(place))
		blocks.append_array(strip["blocks"].map(place))
		lane_plates.append_array(strip["plates"].map(func(p: Vector2) -> Vector2: return Vector2(at + p.x, o + p.y * way)))
		o += strip["exit"] * way
		at += strip["length"]
	floors.append(Rect2(at, o - LANE_HALF, MOUTH_LENGTH, LANE_HALF * 2.0))
	return {"floors": floors, "blocks": blocks, "plates": lane_plates,
		"length": at + MOUTH_LENGTH, "end_o": o}


## Sizes the grid for every lane at its longest, so growing never moves it.
func _size_grid() -> void:
	var box := HUB
	for lane in lanes:
		var shape := _lane_shape(lane, MAX_STRIPS)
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


func lane_at(world: Vector2) -> int:
	var c := cell_of(world)
	return lane_of[c.y * cols + c.x] if in_grid(c) else -1


func u_at(world: Vector2) -> float:
	var c := cell_of(world)
	return u_of[c.y * cols + c.x] if in_grid(c) else 0.0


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


func _fill(arr: Variant, r: Rect2, value: Variant) -> void:
	var lo := cell_of(r.position + Vector2(0.5, 0.5))
	var hi := cell_of(r.end - Vector2(0.5, 0.5))
	for cy in range(maxi(lo.y, 0), mini(hi.y, rows - 1) + 1):
		for cx in range(maxi(lo.x, 0), mini(hi.x, cols - 1) + 1):
			arr[cy * cols + cx] = value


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
	plates.clear()
	floor_rects = [HUB]
	_fill(floor_cells, HUB, 1)
	var blocks: Array = hub_blocks.duplicate()
	for i in lanes.size():
		var lane := lanes[i]
		var xform: Transform2D = lane["xform"]
		var shape := _lane_shape(lane, lane["strip_count"])
		lane["length"] = shape["length"]
		for r: Rect2 in shape["floors"]:
			var w := lane_rect(xform, r)
			floor_rects.append(w)
			_fill(floor_cells, w, 1)
			_fill(lane_of, w, i)
		for r: Rect2 in shape["blocks"]:
			blocks.append(lane_rect(xform, r))
		var end_o: float = shape["end_o"]
		var length: float = shape["length"]
		lane["spawn"] = lane_rect(xform, Rect2(length - 144, end_o - LANE_HALF + 24, 96, LANE_HALF * 2.0 - 48))
		lane["end_o"] = end_o
		for p: Vector2 in shape["plates"]:
			plates.append({"at": ((xform * p) / CELL).round() * CELL, "lane": i})
	for r: Rect2 in blocks:
		_fill(floor_cells, r, 0)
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
	_build_floor()
	_build_walls()


func _floor_cells_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Rect2 in floor_rects:
		var from := (r.position / CELL).floor() * CELL
		out.append(Rect2(from, (r.end / CELL).ceil() * CELL - from))
	return out


func _build_floor() -> void:
	var texture := ActTheme.environment("background", FLOOR_TEXTURE)
	for r: Rect2 in _floor_cells_rects():
		var ground := Sprite2D.new()
		ground.texture = texture
		ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		ground.centered = false
		ground.region_enabled = true
		# World-aligned and wrapped small: far-out regions smear on some
		# renderers.
		var size := texture.get_size()
		ground.region_rect = Rect2(Vector2(fposmod(r.position.x, size.x), fposmod(r.position.y, size.y)), r.size)
		ground.position = r.position
		ground.z_index = -1111
		add_child(ground)
		_built.append(ground)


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
		block.own_shadow = false  # light_walls() draws them all as one.
		add_child(block)
		_built.append(block)
		blocks.append(block)
	var ground: Array = _floor_cells_rects()
	var void_rects := SunShadows.outside(Rect2(origin, Vector2(cols, rows) * CELL), ground + wall_rects)
	SunShadows.light_walls(self, blocks, [], ActTheme.shadow_ink(), BraidBlock.SHADOW_Z, void_rects)


func spawn_point(index: int, rng: RandomNumberGenerator = null) -> Vector2:
	var r: Rect2 = lanes[index]["spawn"]
	for i in 12:
		var p := Vector2(
			r.position.x + (rng.randf() if rng else randf()) * r.size.x,
			r.position.y + (rng.randf() if rng else randf()) * r.size.y)
		if is_floor_at(p):
			return p
	return nearest_floor(r.get_center())


func bounds() -> Rect2:
	var box := HUB
	for r: Rect2 in floor_rects:
		box = box.merge(r)
	return box
