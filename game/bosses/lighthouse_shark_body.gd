extends "res://game/bosses/boss_body.gd"
## It is a boss's body, so everything that treats bosses differently treats it
## the same way, but its hits go to the sharks, not to the Lighthouse. It never
## hurts to touch: the bite does that.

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
