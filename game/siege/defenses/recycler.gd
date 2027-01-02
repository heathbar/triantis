extends "res://game/siege/siege_defense.gd"

const MOST := 0.75
const LOOK_EVERY := 0.3

var _wrecks := false
var _look := 0.0


func _ready() -> void:
	super()
	if not ghost:
		add_to_group("siege_recyclers")


func cheaper(wreck: Node) -> float:
	return minf(effect(stat("cheaper")), MOST) if not is_dead() and _reaches(wreck) else 0.0


func _animate(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_wrecks = get_tree().get_nodes_in_group("siege_rubble").any(_reaches)


func _frame() -> int:
	return int(_age / 0.15) % _frames() if _wrecks else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
