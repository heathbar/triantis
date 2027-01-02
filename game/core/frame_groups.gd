extends RefCounted
## Many nodes read the same groups every physics frame, so each group is fetched
## once a frame and shared.

static var _frame := -1
static var _cache := {}


## Shared by every caller: don't change the array.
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
