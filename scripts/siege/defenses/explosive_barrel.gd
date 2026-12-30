extends "res://scripts/siege/siege_defense.gd"

const Blast := preload("res://scripts/equipment/blast.gd")
const PUSH := 40.0

var _full := true


func start_build_phase() -> void:
	super()
	_full = true


func set_rubble(on: bool) -> void:
	if on:
		_go_off()
	super(on)
	_full = not on


func _act(_delta: float) -> void:
	if not _full:
		return
	var r := rect().grow(2.0)
	for shot in get_tree().get_nodes_in_group("projectiles"):
		if not shot.from_equipment and r.has_point(shot.global_position):
			# A stray shot with nobody near would waste it for the whole wave.
			if game.crowd.nearest(global_position, stat("range")):
				_go_off()
			return


func _go_off() -> void:
	if not _full:
		return
	_full = false
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		enemy.take_damage(_damage(), _credit(), global_position.direction_to(enemy.global_position) * PUSH)
	Blast.spawn(get_parent(), global_position, stat("range"))


func _frame() -> int:
	return 0 if _full else 1
