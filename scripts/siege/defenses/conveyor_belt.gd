extends "res://scripts/siege/siege_defense.gd"

const STEPS := 4
const STEP_LENGTH := 2.6

var _way := 0
var _moved := 0.0


func _ready() -> void:
	super()
	_way = posmod(roundi(game.up_lane(position).angle() / (PI / 2.0)), 4)


# Always running, whatever is slower than the belt would never get past and
# the wave would never end.
func _running() -> bool:
	return _jammed == 0.0 and _cooldown <= effect(stat("runs"))


func _animate(delta: float) -> void:
	if game.is_wave_running() and _running():
		_moved += stat("pull") * delta


func _act(_delta: float) -> void:
	var on := _standing_on()
	if _jammed_by(on):
		return
	if _cooldown == 0.0:
		_cooldown = effect(stat("runs")) + stat("rests")
	if not _running():
		return
	var push := Vector2.from_angle(_way * PI / 2.0) * stat("pull")
	for enemy in on:
		enemy.apply_pull(push / clampf(enemy.mass, 1.0, 2.0))


func _frame() -> int:
	return _way * STEPS + int(_moved / STEP_LENGTH) % STEPS
