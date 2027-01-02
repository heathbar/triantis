extends Deployable

const TEXTURE := preload("res://assets/weapons/equipment/daisy_mine.png")
const LIGHT := Rect2(-1, -2, 2, 1)
const LIGHT_OFF := Color(0.35, 0.05, 0.05)
const ARM_TIME := 0.6
const TRIGGER_RADIUS := 9.0
const AHEAD := 26.0
const FUSE := 0.12

var _mines := PackedVector2Array()
var _fuses: Array[float] = []


func _ready() -> void:
	super()
	if ghost:
		return
	var facing := Vector2.RIGHT
	var bounds := Rect2()
	if is_instance_valid(owner_player):
		facing = Vector2.from_angle(owner_player.body.rotation)
		bounds = owner_player.move_bounds
	var middle := throw_spot(global_position, facing, AHEAD, bounds)
	var count := int(stats["mines"])
	for i in count:
		var along: float = (i - (count - 1) / 2.0) * stats["spacing"]
		_mines.append(throw_spot(middle, facing.orthogonal() * signf(along), absf(along), bounds)
			if along != 0.0 else middle)
		_fuses.append(INF)


func ghost_setup() -> Dictionary:
	return {"mines": _mines}


func apply_ghost_setup(setup: Dictionary) -> void:
	if setup.get("mines") is PackedVector2Array:
		_mines = setup["mines"]
		_fuses.resize(_mines.size())
		_fuses.fill(INF)


func ghost_state() -> float:
	var left := 0
	for i in _fuses.size():
		if _fuses[i] >= 0.0:
			left |= 1 << i
	return float(left)


func _is_left(i: int) -> bool:
	return bool(int(ghost_value) & (1 << i)) if ghost else _fuses[i] >= 0.0


func _tick(delta: float) -> void:
	queue_redraw()
	if _age < ARM_TIME:
		return
	if not _fuses.any(func(f: float) -> bool: return f != INF):
		for i in _mines.size():
			if not enemies_within(_mines[i], TRIGGER_RADIUS).is_empty():
				_light(i)
				break
	for i in _mines.size():
		if _fuses[i] == INF or _fuses[i] < 0.0:
			continue
		_fuses[i] -= delta
		if _fuses[i] <= 0.0:
			_fuses[i] = -1.0
			explode(_mines[i], stats["radius"], int(stats["damage"]), stats.get("knockback", 0.0))
	if _fuses.all(func(f: float) -> bool: return f < 0.0):
		expire()


func _light(first: int) -> void:
	for i in _fuses.size():
		_fuses[i] = FUSE * absi(i - first)


func _draw() -> void:
	var lit := _age < ARM_TIME or fmod(_age, 0.8) < 0.4
	var last := Vector2.INF
	for i in _mines.size():
		if not _is_left(i):
			last = Vector2.INF
			continue
		var at := to_local(_mines[i]).round()
		if last != Vector2.INF:
			_draw_cord(last, at)
		last = at
	for i in _mines.size():
		if not _is_left(i):
			continue
		var at := to_local(_mines[i]).round()
		draw_centered(TEXTURE, at)
		if not lit:
			draw_rect(Rect2(LIGHT.position + at, LIGHT.size), LIGHT_OFF)


func _draw_cord(a: Vector2, b: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		points.append(a.lerp(b, t) + Vector2(0, 3.0 * sin(t * PI)))
	draw_polyline(points, Color(0.13, 0.1, 0.12), 2.0)
	draw_polyline(points, Color(0.75, 0.2, 0.2), 1.0)
