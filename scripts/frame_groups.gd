extends RefCounted
## Scene-tree groups read by many nodes every physics frame (enemies looking
## for players and decoys, pickups looking for a magnet), fetched at most once
## a physics frame and shared. A node that joins or leaves a group shows up
## in the next frame's list.

static var _frame := -1
static var _cache := {}


## The nodes in `group` this physics frame. Don't change the array.
static func nodes(tree: SceneTree, group: StringName) -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _frame:
		_frame = frame
		_cache.clear()
	var list: Variant = _cache.get(group)
	if list == null:
		list = Array(tree.get_nodes_in_group(group))
		_cache[group] = list
	return list
