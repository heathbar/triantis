extends RefCounted
## Siege mode: a flow field over the map's floor (scripts/siege/siege_map.gd)
## leading every cell to the crystal. Enemies with nothing better to do
## follow it (siege_targeting.gd).
##
## Cells a solid defense or a gate fills cost BLOCKER_COST to cross, so
## enemies go round a defense when there's a way round and break through the
## cheapest one when there isn't (they attack whatever fills the next cell on
## their way: blocker_ahead). Cells beside a wall cost a little more, so paths
## keep off the walls.
##
## Rebuilt (rebuild) when a defense is placed, destroyed or removed, and when
## the map grows.

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")

const UNREACHED := 1 << 30
const _NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const _AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var map: Node2D
## Per cell: cost to the crystal (UNREACHED: none).
var dist := PackedInt32Array()
## Per cell: the way to go (a unit vector; zero where there's none).
var way := PackedVector2Array()
## Cell index -> the solid structure filling it (defenses, gates, the crystal).
var occupant := {}


func _init(siege_map: Node2D) -> void:
	map = siege_map


## Marks the cells structure `node` fills (a world rect) as its, or frees
## them (`node` null).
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


## The structure filling `world`'s cell, or null.
func occupant_at(world: Vector2) -> Node:
	var c: Vector2i = map.cell_of(world)
	if not map.in_grid(c):
		return null
	var node: Variant = occupant.get(c.y * map.cols + c.x)
	return node if node != null and is_instance_valid(node) else null


## Dijkstra from every floor cell beside the crystal (`crystal_rect`, world).
func rebuild(crystal_rect: Rect2) -> void:
	var cols: int = map.cols
	var rows: int = map.rows
	var n := cols * rows
	dist = PackedInt32Array()
	dist.resize(n)
	dist.fill(UNREACHED)
	way = PackedVector2Array()
	way.resize(n)
	way.fill(Vector2.ZERO)
	var floor_cells: PackedByteArray = map.floor_cells
	# Step cost into each cell.
	var cost := PackedInt32Array()
	cost.resize(n)
	cost.fill(0)
	for i in n:
		if floor_cells[i] == 0:
			continue
		var c := Vector2i(i % cols, i / cols)
		var step := SiegeTuning.STEP_COST
		for d: Vector2i in _AROUND:
			if not map.is_floor(c + d):
				step = SiegeTuning.WALL_SIDE_COST
				break
		cost[i] = step
	for i: int in occupant:
		if is_instance_valid(occupant[i]) and i < n and floor_cells[i] == 1:
			cost[i] += SiegeTuning.BLOCKER_COST
	# Sources: floor cells touching the crystal's rect.
	var heap_cost := PackedInt32Array()
	var heap_cell := PackedInt32Array()
	var ring := crystal_rect.grow(map.CELL)
	var lo: Vector2i = map.cell_of(ring.position)
	var hi: Vector2i = map.cell_of(ring.end)
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var c := Vector2i(cx, cy)
			if not map.is_floor(c):
				continue
			var i := cy * cols + cx
			if crystal_rect.has_point(map.cell_center(c)):
				continue
			dist[i] = 0
			_push(heap_cost, heap_cell, 0, i)
	while not heap_cell.is_empty():
		var top := _pop(heap_cost, heap_cell)
		var d: int = top.x
		var i: int = top.y
		if d > dist[i]:
			continue
		var c := Vector2i(i % cols, i / cols)
		for step: Vector2i in _NEIGHBOURS:
			var m := c + step
			if m.x < 0 or m.y < 0 or m.x >= cols or m.y >= rows:
				continue
			var j := m.y * cols + m.x
			if floor_cells[j] == 0:
				continue
			var nd := d + cost[j]
			if nd < dist[j]:
				dist[j] = nd
				_push(heap_cost, heap_cell, nd, j)
	# Each cell's way: toward its cheapest neighbour (diagonals only where
	# both cells beside the corner are floor).
	for i in n:
		if floor_cells[i] == 0 or dist[i] == UNREACHED:
			continue
		var c := Vector2i(i % cols, i / cols)
		var best := dist[i]
		var best_step := Vector2i.ZERO
		for step: Vector2i in _AROUND:
			var m := c + step
			if not map.is_floor(m):
				continue
			if step.x != 0 and step.y != 0 \
					and (not map.is_floor(Vector2i(c.x + step.x, c.y)) or not map.is_floor(Vector2i(c.x, c.y + step.y))):
				continue
			var dm := dist[m.y * cols + m.x]
			# Diagonals compare at their real length (x 1.41).
			var weighed := dm + (1 if step.x != 0 and step.y != 0 else 0)
			if weighed < best:
				best = weighed
				best_step = step
		if best_step != Vector2i.ZERO:
			way[i] = Vector2(best_step).normalized()
		elif dist[i] == 0:
			way[i] = (crystal_rect.get_center() - map.cell_center(c)).normalized()


## The way to go from `world` (a unit vector), or zero if there's none.
func way_at(world: Vector2) -> Vector2:
	var c: Vector2i = map.cell_of(world)
	if not map.in_grid(c):
		return Vector2.ZERO
	var i: int = c.y * map.cols + c.x
	if i >= way.size():
		return Vector2.ZERO
	if map.floor_cells[i] == 0:
		# In a wall's edge: back to the nearest floor.
		return world.direction_to(map.nearest_floor(world))
	var w := way[i]
	# Pulled a little toward the middle of the cell, so crowds don't scrape
	# along walls.
	var mid: Vector2 = map.cell_center(c)
	return (w + (mid - world) / map.CELL * 0.35).normalized() if w != Vector2.ZERO else Vector2.ZERO


## Cost from `world` to the crystal (UNREACHED if none).
func dist_at(world: Vector2) -> int:
	var c: Vector2i = map.cell_of(world)
	if not map.in_grid(c):
		return UNREACHED
	var i: int = c.y * map.cols + c.x
	return dist[i] if i < dist.size() else UNREACHED


## The solid structure in the way of something at `world` following the flow
## (in its cell or the next one or two along it), or null.
func blocker_ahead(world: Vector2, reach := 22.0) -> Node:
	var here := occupant_at(world)
	if here:
		return here
	var w := way_at(world)
	if w == Vector2.ZERO:
		return null
	for k in [reach * 0.5, reach]:
		var node := occupant_at(world + w * k)
		if node:
			return node
	return null


static func _push(costs: PackedInt32Array, cells: PackedInt32Array, c: int, cell: int) -> void:
	costs.append(c)
	cells.append(cell)
	var i := costs.size() - 1
	while i > 0:
		var parent := (i - 1) >> 1
		if costs[parent] <= costs[i]:
			break
		var tc := costs[parent]
		costs[parent] = costs[i]
		costs[i] = tc
		var tn := cells[parent]
		cells[parent] = cells[i]
		cells[i] = tn
		i = parent


static func _pop(costs: PackedInt32Array, cells: PackedInt32Array) -> Vector2i:
	var top := Vector2i(costs[0], cells[0])
	var last := costs.size() - 1
	costs[0] = costs[last]
	cells[0] = cells[last]
	costs.resize(last)
	cells.resize(last)
	var i := 0
	var size := last
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var smallest := i
		if l < size and costs[l] < costs[smallest]:
			smallest = l
		if r < size and costs[r] < costs[smallest]:
			smallest = r
		if smallest == i:
			break
		var tc := costs[smallest]
		costs[smallest] = costs[i]
		costs[i] = tc
		var tn := cells[smallest]
		cells[smallest] = cells[i]
		cells[i] = tn
		i = smallest
	return top
