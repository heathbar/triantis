extends "res://game/siege/siege_defense.gd"

const LISTEN_EVERY := 0.3
const DELAY := 0.25
const MOST_DUE := 4
const GLOW_TIME := 0.25
const TINT := Color(0.8, 0.55, 1.0, 0.9)

var _of: Node
var _copy: Node
var _due: Array[float] = []
var _glow := 0.0


func _exit_tree() -> void:
	super()
	_listen_to(null)


func set_rubble(on: bool) -> void:
	super(on)
	_listen_to(null)


func deals_damage() -> bool:
	return true


func _animate(delta: float) -> void:
	_glow = maxf(_glow - delta, 0.0)
	if not is_instance_valid(_copy):
		return
	_copy._age += delta
	_copy._animate(delta)
	for part: Node2D in [_copy, _copy._under, _copy._over]:
		part.queue_redraw()


func _act(delta: float) -> void:
	if _cooldown == 0.0:
		_cooldown = LISTEN_EVERY
		var nearest := _nearest_tower()
		if not is_instance_valid(_of) or nearest != _of:
			_listen_to(nearest)
	for i in range(_due.size() - 1, -1, -1):
		_due[i] -= delta
		if _due[i] <= 0.0:
			_due.remove_at(i)
			_repeat()


func _nearest_tower() -> Node:
	var best: Node = null
	for tower in _towers_in_range():
		if tower.can_echo() and (best == null or global_position.distance_squared_to(tower.global_position)
				< global_position.distance_squared_to(best.global_position)):
			best = tower
	return best


func _listen_to(tower: Node) -> void:
	_due.clear()
	if is_instance_valid(_of) and _of.fired.is_connected(_on_fired):
		_of.fired.disconnect(_on_fired)
	if is_instance_valid(_copy):
		_copy.queue_free()
	_of = tower
	_copy = null
	if tower == null:
		return
	tower.fired.connect(_on_fired)
	_copy = SiegeDefenses.make(tower.item)
	_copy.ghost = true
	_copy.voice = true
	_copy.game = game
	_copy.counts_for = self
	_copy.setup(tower.item, builder, 0, 0.0)
	_copy.position = position
	get_parent().add_child(_copy)
	_copy.modulate = TINT


func _on_fired() -> void:
	if _due.size() < MOST_DUE:
		_due.append(DELAY)


func _repeat() -> void:
	if not is_instance_valid(_copy) or not is_instance_valid(_of):
		return
	_copy.builder = builder
	_copy.level = _of.level
	_copy.power = _of.power * minf(effect(stat("echo")), 1.0)
	_copy._cooldown = 0.0
	if "_warm" in _copy:
		_copy._warm = 1.0
	_copy._act(0.0)
	_glow = GLOW_TIME


func _frame() -> int:
	return 1 if _glow > 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
	if is_instance_valid(_of) and not rubble:
		canvas.draw_dashed_line(Vector2.ZERO, to_local(_of.global_position), Color(item["color"], 0.3), 1.0, 3.0)
