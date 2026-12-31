@tool
extends Node2D
## One piece of a Siege lane. Every scene in levels/siege/strips/ joins the
## mix by being there. A lane is a few of them in a row, one more each act,
## and never the same one twice running.
##
## To make one, duplicate a strip (or put this script on a new scene's root)
## and add:
##   siege_floor.gd nodes: ground, top-left at the node, `size` in the
##     inspector; everywhere without any is wall
##   braid_block.gd nodes: walls standing on it, placed the same way
##   siege_plate_spot.gd nodes: build plates, by their middle
## The crystal is to the left, enemies come from the right, and y = 0 is the
## middle of the lane. Half the time a strip is turned upside down.
##
## The green lines are where it meets the next strips. The scene dock warns
## about anything that would break a lane.

const BraidBlock := preload("res://game/braid/braid_block.gd")
const SiegeFloor := preload("res://game/siege/siege_floor.gd")
const SiegePlateSpot := preload("res://game/siege/siege_plate_spot.gd")

const CELL := 16.0
const LANE_HALF := 80.0
const MAX_EXIT := 64.0
const PLATE := Vector2(32, 32)
const GUIDE := Color(1, 1, 1, 0.35)
const DOOR := Color(0.3, 1.0, 0.4, 0.9)

@export var length := 320.0:
	set(value):
		length = value
		_changed()
## How far down (or up, if negative) the lane's middle has moved by the right
## end. 0 for a strip that goes straight on.
@export var exit := 0.0:
	set(value):
		exit = value
		_changed()

var _warn_timer := 0.0


func _ready() -> void:
	set_process(Engine.is_editor_hint())


func _process(delta: float) -> void:
	_warn_timer -= delta
	if _warn_timer <= 0.0:
		_warn_timer = 0.5
		_changed()


func _changed() -> void:
	queue_redraw()
	update_configuration_warnings()


func _parts(script: Script) -> Array[Node]:
	return find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.get_script() == script)


func _rects(script: Script) -> Array:
	return _parts(script).map(func(node: Node) -> Rect2: return Rect2(node.position, node.size))


func shape() -> Dictionary:
	return {"length": length, "exit": exit, "floors": _rects(SiegeFloor), "blocks": _rects(BraidBlock),
		"plates": _parts(SiegePlateSpot).map(func(node: Node) -> Vector2: return node.position)}


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_dashed_line(Vector2.ZERO, Vector2(length, 0), GUIDE, 1.0, 6.0)
	draw_line(Vector2(0, -LANE_HALF), Vector2(0, LANE_HALF), DOOR, 2.0)
	draw_line(Vector2(length, exit - LANE_HALF), Vector2(length, exit + LANE_HALF), DOOR, 2.0)


func _get_configuration_warnings() -> PackedStringArray:
	return problems()


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if length < CELL * 2.0 or fmod(length, CELL) != 0.0:
		out.append("Length should be a multiple of %d px." % CELL)
		return out
	if absf(exit) > MAX_EXIT or fmod(exit, CELL) != 0.0:
		out.append("Exit should be a multiple of %d px, at most %d either way." % [CELL, MAX_EXIT])
	for node in _parts(SiegeFloor) + _parts(BraidBlock):
		if node.position.posmod(CELL) != Vector2.ZERO or node.size.posmod(CELL) != Vector2.ZERO:
			out.append("%s is off the %d px grid." % [node.name, CELL])
		if node.position.x < 0.0 or node.position.x + node.size.x > length:
			out.append("%s sticks out of an end." % node.name)
	var open := _open_cells()
	for end: Vector2 in [Vector2.ZERO, Vector2(length - CELL, exit)]:
		if not _all_open(open, Rect2(end.x, end.y - LANE_HALF, CELL, LANE_HALF * 2.0)):
			out.append("Something blocks the %s end (the green line)." % ("left" if end == Vector2.ZERO else "right"))
	if not _has_way_through(open):
		out.append("No way through from end to end for anything %d px wide." % PLATE.x)
	var taken: Array[Rect2] = []
	for spot in _parts(SiegePlateSpot):
		var r := Rect2(spot.position - PLATE / 2.0, PLATE)
		if spot.position.posmod(CELL) != Vector2.ZERO:
			out.append("%s is off the %d px grid." % [spot.name, CELL])
		elif not _all_open(open, r):
			out.append("%s isn't on open floor." % spot.name)
		if taken.any(func(other: Rect2) -> bool: return other.intersects(r)):
			out.append("%s overlaps another plate." % spot.name)
		taken.append(r)
	return out


func _cells(r: Rect2) -> Rect2i:
	var from := Vector2i((r.position / CELL).floor())
	return Rect2i(from, Vector2i((r.end / CELL).ceil()) - from)


func _open_cells() -> Dictionary:
	var open := {}
	for r: Rect2 in _rects(SiegeFloor):
		var cells := _cells(r)
		for y in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				open[Vector2i(x, y)] = true
	for r: Rect2 in _rects(BraidBlock):
		var cells := _cells(r)
		for y in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				open.erase(Vector2i(x, y))
	return open


func _all_open(open: Dictionary, r: Rect2) -> bool:
	var cells := _cells(r)
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			if not open.has(Vector2i(x, y)):
				return false
	return true


func _has_way_through(open: Dictionary) -> bool:
	var fits := func(at: Vector2i) -> bool:
		return open.has(at) and open.has(at + Vector2i(1, 0)) and open.has(at + Vector2i(0, 1)) \
			and open.has(at + Vector2i(1, 1))
	var last := int(length / CELL) - 2
	var queue: Array[Vector2i] = []
	var seen := {}
	for y in range(int(-LANE_HALF / CELL), int(LANE_HALF / CELL) - 1):
		if fits.call(Vector2i(0, y)):
			queue.append(Vector2i(0, y))
			seen[Vector2i(0, y)] = true
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		if at.x == last:
			return true
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + step
			if not seen.has(next) and fits.call(next):
				seen[next] = true
				queue.append(next)
	return false
