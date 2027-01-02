class_name HitContext
extends RefCounted
## An enemy's `died` fires inside the hit that killed it, so whoever listens can
## read kind() and by() then. Hits nest: the enemies killed by a bomber's blast
## see "blast", not the shot that set the bomber off.

static var _stack: Array = []


## A blast inside another blast keeps the outer one's root, so a chain of bombers
## shares one.
static func push(kind: StringName, by: Object) -> void:
	var root := by.get_instance_id() if by else 0
	if kind == &"blast":
		for i in range(_stack.size() - 1, -1, -1):
			if _stack[i][0] == &"blast":
				root = int(_stack[i][2])
				break
	_stack.append([kind, by, root])


static func pop() -> void:
	if not _stack.is_empty():
		_stack.pop_back()


static func kind() -> StringName:
	return _stack.back()[0] if not _stack.is_empty() else &""


## It may be freed by the time anyone looks later, so read it at once.
static func by() -> Object:
	if _stack.is_empty():
		return null
	var dealer: Object = _stack.back()[1]
	return dealer if is_instance_valid(dealer) else null


static func root_id() -> int:
	return int(_stack.back()[2]) if not _stack.is_empty() else 0


## For a push left without its pop by an error.
static func clear() -> void:
	_stack.clear()
