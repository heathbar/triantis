extends "res://game/class_mods/mod_shot.gd"

# Kept out of `fx`: with that set, the builder's own Class Mods would ride
# along on their towers' fire.
var burner: Node
var crowd: RefCounted
var defense: Node
var dot := {}
var pop := 0.0
var on_kill := Callable()


func _init() -> void:
	from_equipment = true


func _land(enemy: Node) -> int:
	DamageStats.push(damage_kind(), _from())
	var left := _strike(enemy)
	DamageStats.pop()
	return left


# Its defense can be sold while it's in the air.
func _from() -> Node:
	return defense if is_instance_valid(defense) else null


func _strike(enemy: Node) -> int:
	var at: Vector2 = enemy.global_position
	var left := super._land(enemy)
	if not is_instance_valid(enemy) or enemy.is_dead():
		if on_kill.is_valid():
			on_kill.call(at)
	elif burner and not dot.is_empty():
		burner.poison(enemy, maxf(damage * dot["dps"], 0.1), dot["secs"], 0.0, shooter, false, dot["kind"], 0.0,
			dot["stacks"])
	return left


func _stop() -> void:
	if pop <= 0.0:
		return
	DamageStats.push(damage_kind(), _from())
	for enemy: Enemy in crowd.within(global_position, pop):
		enemy.take_damage(damage, shooter)
	DamageStats.pop()
	ModArt.play(get_parent(), "arcane_pop", global_position, POP_FRAME)
