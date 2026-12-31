extends "res://game/siege/siege_defense.gd"

const CLOSE_ENOUGH := 6.0

var _pulling := 0.0


func _animate(delta: float) -> void:
	_pulling = maxf(_pulling - delta, 0.0)


func _act(_delta: float) -> void:
	if _ready_again() and game.crowd.nearest(global_position, stat("range")):
		_pulling = effect(stat("pull_time"))
		# Levels make the pull longer: without a rest after it, a maxed well
		# never lets go and holds a whole wave for good.
		_cooldown = _pulling + stat("rest")
	if _pulling <= 0.0:
		return
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		var away: Vector2 = global_position - enemy.global_position
		if away.length() > CLOSE_ENOUGH:
			enemy.apply_pull(away.normalized() * stat("pull"))


func _frame() -> int:
	return 1 if _pulling > 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if _pulling <= 0.0:
		return
	for i in 3:
		var t := 1.0 - fmod(_age * 1.5 + i / 3.0, 1.0)
		canvas.draw_arc(Vector2.ZERO, stat("range") * t, 0.0, TAU, 40, Color(item["color"], 0.5 * (1.0 - t)), 1.0)
