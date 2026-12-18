class_name HitContext
extends RefCounted
## What is dealing damage right now, for challenges that care how an enemy
## died (scripts/challenges/challenge_tracker.gd): one shot, one swing, one
## Air Strike, a bomber's blast...
##
## Damage dealers push() before they hurt anything and pop() after, so it
## nests: a shot that kills a bomber pushes "shot", the bomber's blast pushes
## "blast" inside it, and enemies the blast kills see "blast". An enemy's
## `died` fires inside the hit that killed it, so whoever listens can read
## kind() / by() then.
##
## Kinds: &"shot" (a Projectile or ModShot: `by`), &"swing" (a MeleeSwing),
## &"blast" (a Bomber going off), or an equipment id (a Deployable's `kind`,
## e.g. &"air_strike", for its explode()).

## [kind, by (Object), root id (int)] for each hit in progress, innermost last.
static var _stack: Array = []


## A hit by `by` of `kind` starts. A blast inside another blast keeps the
## outer one's root (see root_id), so a chain of bombers shares one.
static func push(kind: StringName, by: Object) -> void:
	var root := by.get_instance_id() if by else 0
	if kind == &"blast":
		for i in range(_stack.size() - 1, -1, -1):
			if _stack[i][0] == &"blast":
				root = int(_stack[i][2])
				break
	_stack.append([kind, by, root])


## The hit push() started is over.
static func pop() -> void:
	if not _stack.is_empty():
		_stack.pop_back()


## The innermost hit's kind, or &"" when nothing is being dealt.
static func kind() -> StringName:
	return _stack.back()[0] if not _stack.is_empty() else &""


## The innermost hit's dealer (a projectile, swing, bomber, deployable), or
## null. It may be freed by the time anyone looks later: read it at once.
static func by() -> Object:
	if _stack.is_empty():
		return null
	var dealer: Object = _stack.back()[1]
	return dealer if is_instance_valid(dealer) else null


## The innermost hit's root: its dealer's instance id, or for a blast inside
## other blasts, the first blast's.
static func root_id() -> int:
	return int(_stack.back()[2]) if not _stack.is_empty() else 0


## Forgets everything (a push left without its pop by an error).
static func clear() -> void:
	_stack.clear()
