extends "res://game/siege/siege_defense.gd"

const RISE_TIME := 0.7
const RISE := 16.0

var _paid := 0.0
var _coins: Array = []


func _ready() -> void:
	super()
	if not ghost:
		add_to_group("siege_death_watch")


func start_build_phase() -> void:
	super()
	_paid = 0.0


func _left() -> float:
	return effect(stat("limit")) - _paid


func enemy_fell(at: Vector2) -> void:
	if rubble or _credit() == null or _left() <= 0.0 or global_position.distance_to(at) > stat("range"):
		return
	var worth := minf(effect(stat("bounty")), _left())
	_paid += worth
	game.earn_bp(builder, worth)
	_coins.append({"at": to_local(at), "age": 0.0})


func _animate(delta: float) -> void:
	for i in range(_coins.size() - 1, -1, -1):
		_coins[i]["age"] += delta
		if _coins[i]["age"] >= RISE_TIME:
			_coins.remove_at(i)


func _frame() -> int:
	return 0 if _left() > 0.0 else 1


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	for coin: Dictionary in _coins:
		var t: float = coin["age"] / RISE_TIME
		var at: Vector2 = (coin["at"] + Vector2(0, -RISE * t)).round()
		canvas.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color(1, 1, 1, 1.0 - t))
		canvas.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color(0.3, 0.85, 0.4, 1.0 - t))
