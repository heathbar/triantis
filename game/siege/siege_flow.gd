extends RefCounted

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")

const UNREACHED := 1 << 30
const _AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
# An elite brute, the widest there is, takes four cells.
const WIDEST := 4


## The way for bodies up to so many cells wide. A gap between defenses that
## only smaller ones fit through is `tight`: as shut as a wall.
class Route:
	var dist := PackedInt32Array()
	var tight := {}
	var way := {}


var map: Node2D
var occupant := {}
var _routes: Array[Route] = []
var _coming: Array[Route] = []
var _goal := Rect2()
var _floor := PackedByteArray()
var _open_cost := PackedInt32Array()
var _walls_before := PackedInt32Array()
var _blocked := {}
var _cost := PackedInt32Array()
var _tight_near := {}


func _init(siege_map: Node2D) -> void:
	map = siege_map


func set_occupied(rect: Rect2, node: Node) -> void:
	var lo: Vector2i = map.cell_of(rect.position + Vector2(0.5, 0.5))
	var hi: Vector2i = map.cell_of(rect.end - Vector2(0.5, 0.5))
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			if not map.in_grid(Vector2i(cx, cy)):
				continue
			var i: int = cy * map.cols + cx
			if node == null:
				occupant.erase(i)
			else:
				occupant[i] = node


func occupant_at(world: Vector2) -> Node:
	var c: Vector2i = map.cell_of(world)
	if not map.in_grid(c):
		return null
	var node: Variant = occupant.get(c.y * map.cols + c.x)
	return node if node != null and is_instance_valid(node) else null


func rebuild(crystal_rect: Rect2) -> void:
	begin(crystal_rect)
	while not step():
		pass


## With step(), rebuild() spread over a few frames: all of it in one is long
## enough to see. The old ways hold until the last step.
func begin(crystal_rect: Rect2) -> void:
	_goal = crystal_rect
	_coming = []
	_read_floor()
	_blocked = {}
	for i: int in occupant:
		if is_instance_valid(occupant[i]) and _floor[i] == 1:
			_blocked[i] = true
	_cost = _open_cost.duplicate()
	var cols: int = map.cols
	for i: int in _blocked:
		_cost[i] = _open_cost[i] + SiegeTuning.BLOCKER_COST
		for d: Vector2i in _AROUND:
			var j := i + d.y * cols + d.x
			if _floor[j] == 1 and not _blocked.has(j):
				_cost[j] = SiegeTuning.WALL_SIDE_COST
	_find_tight()


## True once the new ways are in use.
func step() -> bool:
	var cells := _coming.size() + 1
	if cells > 1 and _tight_near[cells].size() == _tight_near[cells - 1].size():
		_coming.append(_coming[-1])
	else:
		_coming.append(_solve(_tight_near[cells]))
	if _coming.size() < WIDEST:
		return false
	_routes = _coming
	_coming = []
	return true


func _read_floor() -> void:
	if _floor == map.floor_cells:
		return
	_floor = map.floor_cells.duplicate()
	var cols: int = map.cols
	var rows: int = map.rows
	_open_cost = PackedInt32Array()
	_open_cost.resize(cols * rows)
	_walls_before = PackedInt32Array()
	_walls_before.resize((cols + 1) * (rows + 1))
	for cy in rows:
		var run := 0
		for cx in cols:
			var i := cy * cols + cx
			run += 1 - _floor[i]
			_walls_before[(cy + 1) * (cols + 1) + cx + 1] = _walls_before[cy * (cols + 1) + cx + 1] + run
			if _floor[i] == 0:
				continue
			_open_cost[i] = SiegeTuning.STEP_COST
			for d: Vector2i in _AROUND:
				if not map.is_floor(Vector2i(cx, cy) + d):
					_open_cost[i] = SiegeTuning.WALL_SIDE_COST
					break


func _find_tight() -> void:
	var cols: int = map.cols
	var near := {}
	for i: int in _blocked:
		for dy in range(1 - WIDEST, WIDEST):
			for dx in range(1 - WIDEST, WIDEST):
				var c := Vector2i(i % cols + dx, i / cols + dy)
				if map.is_floor(c) and not _blocked.has(c.y * cols + c.x):
					near[c.y * cols + c.x] = true
	_tight_near = {1: {}}
	for cells in range(2, WIDEST + 1):
		var tight := {}
		var shut := {}
		for i: int in near:
			# Too narrow for a smaller body is too narrow for this one.
			if _tight_near[cells - 1].has(i) or _is_tight(i, cells, shut):
				tight[i] = true
		_tight_near[cells] = tight


## A body this wide would fit here if it weren't for the defenses.
func _is_tight(i: int, cells: int, shut: Dictionary) -> bool:
	var cols: int = map.cols
	var fits_bare := false
	for dy in cells:
		for dx in cells:
			var corner := Vector2i(i % cols - dx, i / cols - dy)
			var key := corner.y * cols + corner.x
			if not shut.has(key):
				shut[key] = _shut_by(corner, cells)
			match shut[key]:
				0:
					return false
				1:
					fits_bare = true
	return fits_bare


## 0: this square of cells is open; 1: a defense is in it; 2: a wall is.
func _shut_by(corner: Vector2i, cells: int) -> int:
	var cols: int = map.cols
	if corner.x < 0 or corner.y < 0 or corner.x + cells > cols or corner.y + cells > map.rows:
		return 2
	var top := corner.y * (cols + 1) + corner.x
	var bottom := top + cells * (cols + 1)
	if _walls_before[bottom + cells] - _walls_before[bottom] - _walls_before[top + cells] + _walls_before[top] > 0:
		return 2
	for cy in cells:
		for cx in cells:
			if _blocked.has((corner.y + cy) * cols + corner.x + cx):
				return 1
	return 0


func _solve(tight: Dictionary) -> Route:
	var cols: int = map.cols
	var n: int = cols * map.rows
	var route := Route.new()
	route.tight = tight
	var cost := _cost
	if not tight.is_empty():
		cost = _cost.duplicate()
		for i: int in tight:
			cost[i] += SiegeTuning.BLOCKER_COST
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(UNREACHED)
	# Cost and cell in one number, so the queue is one array.
	var queue := PackedInt64Array()
	var ring := _goal.grow(map.CELL)
	var lo: Vector2i = map.cell_of(ring.position)
	var hi: Vector2i = map.cell_of(ring.end)
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var c := Vector2i(cx, cy)
			if map.is_floor(c) and not _goal.has_point(map.cell_center(c)):
				dist[cy * cols + cx] = 0
				queue.append(cy * cols + cx)
	var beside := [1, -1, cols, -cols]
	while not queue.is_empty():
		var top := _pop(queue)
		@warning_ignore("integer_division")
		var d := top / n
		var i := top % n
		if d > dist[i]:
			continue
		# (Walls run all round the floor, so this never leaves the grid.)
		for s: int in beside:
			var j := i + s
			if _floor[j] == 0:
				continue
			var nd := d + cost[j]
			if nd < dist[j]:
				dist[j] = nd
				_push(queue, nd * n + j)
	route.dist = dist
	return route


func _route(width: float) -> Route:
	return _routes[clampi(ceili((width - 0.5) / SiegeTuning.FLOW_CELL), 1, WIDEST) - 1] if not _routes.is_empty() else null


func way_at(world: Vector2, width := 0.0) -> Vector2:
	var c: Vector2i = map.cell_of(world)
	var route := _route(width)
	if route == null or not map.in_grid(c):
		return Vector2.ZERO
	if not map.is_floor(c):
		return world.direction_to(map.nearest_floor(world))
	var i: int = c.y * map.cols + c.x
	if not route.way.has(i):
		route.way[i] = _way_from(route, c)
	var w: Vector2 = route.way[i]
	# Pulled a little toward the middle of the cell, so crowds don't scrape
	# along walls.
	var mid: Vector2 = map.cell_center(c)
	return (w + (mid - world) / map.CELL * 0.35).normalized() if w != Vector2.ZERO else Vector2.ZERO


func _way_from(route: Route, c: Vector2i) -> Vector2:
	var cols: int = map.cols
	var i := c.y * cols + c.x
	if route.dist[i] == UNREACHED:
		return Vector2.ZERO
	if route.dist[i] == 0:
		return map.cell_center(c).direction_to(_goal.get_center())
	var best := route.dist[i]
	var best_step := Vector2i.ZERO
	for step_by: Vector2i in _AROUND:
		var m := c + step_by
		if not map.is_floor(m):
			continue
		var weighed := route.dist[m.y * cols + m.x]
		if step_by.x != 0 and step_by.y != 0:
			if not _is_clear(route, Vector2i(m.x, c.y)) or not _is_clear(route, Vector2i(c.x, m.y)):
				continue
			weighed += 1
		if weighed < best:
			best = weighed
			best_step = step_by
	return Vector2(best_step).normalized()


func _is_clear(route: Route, c: Vector2i) -> bool:
	var i: int = c.y * map.cols + c.x
	return map.is_floor(c) and not _blocked.has(i) and not route.tight.has(i)


func dist_at(world: Vector2, width := 0.0) -> int:
	var c: Vector2i = map.cell_of(world)
	var route := _route(width)
	if route == null or not map.in_grid(c):
		return UNREACHED
	return route.dist[c.y * map.cols + c.x]


func is_shut_in(world: Vector2, width := 0.0) -> bool:
	return dist_at(world, width) >= SiegeTuning.BLOCKER_COST


## What a body this wide has to break to get on, if there's no way round.
func blocker_ahead(world: Vector2, width := 0.0) -> Node:
	if not is_shut_in(world, width):
		return null
	var here := occupant_at(world)
	if here:
		return here
	var w := way_at(world, width)
	if w == Vector2.ZERO:
		return null
	# (Far enough for a wide one coming at a corner aslant.)
	var reach := maxf(width * 0.75 + 8.0, 22.0)
	for k: float in [reach * 0.5, reach]:
		var at := world + w * k
		var node := occupant_at(at)
		if node == null and _is_tight_at(at, width):
			node = _nearest_occupant(at)
		if node:
			return node
	return null


func _is_tight_at(world: Vector2, width: float) -> bool:
	var c: Vector2i = map.cell_of(world)
	return _route(width).tight.has(c.y * map.cols + c.x)


func _nearest_occupant(world: Vector2) -> Node:
	var best: Node = null
	var best_d := INF
	for dy in range(1 - WIDEST, WIDEST):
		for dx in range(1 - WIDEST, WIDEST):
			var at := world + Vector2(dx, dy) * SiegeTuning.FLOW_CELL
			var node := occupant_at(at)
			if node == null:
				continue
			var d: float = node.edge_distance(world)
			if d < best_d:
				best_d = d
				best = node
	return best


static func _push(queue: PackedInt64Array, entry: int) -> void:
	var i := queue.size()
	queue.append(entry)
	while i > 0:
		var parent := (i - 1) >> 1
		if queue[parent] <= entry:
			break
		queue[i] = queue[parent]
		i = parent
	queue[i] = entry


static func _pop(queue: PackedInt64Array) -> int:
	var top := queue[0]
	var size := queue.size() - 1
	var last := queue[size]
	queue.resize(size)
	if size == 0:
		return top
	var i := 0
	while true:
		var child := i * 2 + 1
		if child >= size:
			break
		if child + 1 < size and queue[child + 1] < queue[child]:
			child += 1
		if queue[child] >= last:
			break
		queue[i] = queue[child]
		i = child
	queue[i] = last
	return top
