extends "res://scripts/bosses/boss_body.gd"
## A leaping Lighthouse shark's body (scripts/bosses/lighthouse_sharks.gd).
## Out of the water it's shot, swung at and hit by equipment like a boss's
## body (it is one, so everything that treats bosses differently treats it
## the same way), but its hits go to the sharks, not to the Lighthouse.
## Under the water it's dormant: nothing can touch it. The sharks move it
## and switch it on and off; it never hurts to touch (the bite does that),
## and slows and pulls don't reach it.

## The sharks it belongs to, and which of them it is (Shark.id).
var sharks: RefCounted
var shark_id := -1


func boss_hit(amount: int, source: Node, _at: Vector2, _from_equipment := false) -> void:
	if is_dead() or amount <= 0:
		return
	flash = HIT_FLASH
	sharks.on_hit(shark_id, amount, source)


func apply_slow(_mult: float, _seconds: float) -> void:
	pass


func apply_pull(_pull: Vector2) -> void:
	pass
