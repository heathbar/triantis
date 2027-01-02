extends "res://game/siege/defenses/lobber.gd"

const APART := 0.12
const LOCKED := 0.12
const PUFFS := 5


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var seen := _in_reach()
	if seen.is_empty():
		return
	_cooldown = stat("interval")
	var called := _called_in_reach()
	seen.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a == called if (a == called) != (b == called) else game.flow_dist(a.global_position) < game.flow_dist(b.global_position))
	_aim = (global_position + Vector2(0, -stat("head"))).angle_to_point(seen[0].global_position)
	for i in int(stat("strikes")):
		var prey: Enemy = seen[i % seen.size()]
		_throw(prey.global_position, i * APART)["prey"] = prey


func _animate(delta: float) -> void:
	for shell: Dictionary in _shells:
		if shell["left"] > LOCKED and is_instance_valid(shell["prey"]) and not shell["prey"].is_dead():
			shell["at"] = shell["prey"].global_position
	super(delta)


func _draw_over(canvas: CanvasItem) -> void:
	for shell: Dictionary in _shells:
		var t: float = 1.0 - shell["left"] / stat("flight")
		for i in PUFFS:
			var back := t - 0.05 * (i + 1)
			if back > 0.0:
				canvas.draw_circle(_where(shell, back).round(), 1.5 + i * 0.4, Color(0.85, 0.85, 0.88, 0.5 - 0.09 * i))
	super(canvas)
