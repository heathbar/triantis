extends "res://game/siege/siege_defense.gd"

const MOST := 0.75
const LINK_TIME := 0.3

var _links := {}


func _ready() -> void:
	super()
	if not ghost:
		add_to_group("siege_guardians")


func take_for(other: Node2D, amount: int) -> int:
	var share := floori(amount * minf(effect(stat("takes")), MOST))
	if share > 0:
		_links[to_local(other.global_position)] = LINK_TIME
		hurt(share)
	return share


func _animate(delta: float) -> void:
	for at: Vector2 in _links.keys():
		_links[at] -= delta
		if _links[at] <= 0.0:
			_links.erase(at)


func _frame() -> int:
	return 1 if not _links.is_empty() else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	for at: Vector2 in _links:
		var fade: float = _links[at] / LINK_TIME
		canvas.draw_arc(at, 20.0, 0.0, TAU, 28, Color(item["color"], 0.7 * fade), 2.0)
		canvas.draw_dashed_line(at, Vector2(0, -20), Color(item["color"], 0.6 * fade), 1.0, 4.0)
