extends "res://game/siege/siege_defense.gd"

const SPEED := Vector2(50.0, 230.0)
const REACHED := 9.0

var _pulling := 0.0


func _animate(delta: float) -> void:
	_pulling = maxf(_pulling - delta, 0.0)


func _act(delta: float) -> void:
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if pickup._target != null or not _reaches(pickup):
			continue
		_pulling = 0.3
		var d := global_position.distance_to(pickup.global_position)
		pickup.global_position = pickup.global_position.move_toward(global_position,
			lerpf(SPEED.y, SPEED.x, d / stat("range")) * delta)
		if d <= REACHED:
			var owner_up: bool = _credit() != null and not builder.is_dead()
			pickup.collect(builder if owner_up else null)
			if randf() < effect(stat("bonus")):
				game.drop_extra(global_position, 1)


func _frame() -> int:
	return 1 + int(_age / 0.1) % (_frames() - 1) if _pulling > 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
