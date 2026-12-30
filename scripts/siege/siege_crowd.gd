extends RefCounted
# Every tower walking the whole crowd every frame is what a tripled wave
# can't afford, so they share one grid of where everyone is, built at most
# once a physics frame.

const CELL := 64.0
const WIDEST_HALF := 28.0

var _tree: SceneTree
var _frame := -1
var _enemies: Array[Enemy] = []
var _at := PackedVector2Array()
var _half := PackedFloat32Array()
var _cells := {}


func _init(tree: SceneTree) -> void:
	_tree = tree


func _refresh() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return
	_frame = frame
	_enemies.clear()
	_at.clear()
	_half.clear()
	_cells.clear()
	for node in _tree.get_nodes_in_group(&"enemies"):
		if not node is Enemy or node.is_dead():
			continue
		var enemy: Enemy = node
		var at := enemy.global_position
		var cell := Vector2i((at / CELL).floor())
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(_enemies.size())
		_enemies.append(enemy)
		_at.append(at)
		_half.append(enemy.half_extent())


func _near(at: Vector2, reach: float) -> PackedInt32Array:
	_refresh()
	var out := PackedInt32Array()
	var span := Vector2.ONE * (reach + WIDEST_HALF)
	var lo := Vector2i(((at - span) / CELL).floor())
	var hi := Vector2i(((at + span) / CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var cell: Variant = _cells.get(Vector2i(x, y))
			if cell != null:
				out.append_array(cell)
	return out


# The grid can be a few kills old within its frame.
func _alive(i: int) -> bool:
	return is_instance_valid(_enemies[i]) and not _enemies[i].is_dead()


func within(at: Vector2, reach: float) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for i in _near(at, reach):
		if at.distance_to(_at[i]) - _half[i] <= reach and _alive(i):
			found.append(_enemies[i])
	return found


func nearest(at: Vector2, reach: float) -> Enemy:
	var best := -1
	var best_d := INF
	for i in _near(at, reach):
		var d := at.distance_to(_at[i]) - _half[i]
		if d <= reach and d < best_d and _alive(i):
			best_d = d
			best = i
	return _enemies[best] if best >= 0 else null
