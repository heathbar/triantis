extends "res://scripts/siege/siege_defense.gd"

const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const PULSE_TIME := 0.35
const GAS := preload("res://assets/siege/sleep-gas.png")
const GAS_FRAMES := 6
const GAS_TIME := 2.0
const GAS_COLOR := Color(0.78, 0.62, 1.0)
const GAS_PUFFS := 9
# As ModShot's stuns: not quite frozen, which would put it in ice.
const STUN := 0.02

var _pulse := 0.0
var _gas := 0.0


func _animate(delta: float) -> void:
	_pulse = maxf(_pulse - delta, 0.0)
	_gas = maxf(_gas - delta, 0.0)


func _act(_delta: float) -> void:
	if not _ready_again():
		return
	var hit: Array[Enemy] = game.crowd.within(global_position, stat("range"))
	if hit.is_empty():
		return
	if not solid and _jammed_by(_standing_on()):
		return
	_cooldown = stat("interval")
	_pulse = PULSE_TIME
	if item.has("sleep"):
		_gas = GAS_TIME
	if item.has("ring"):
		Visuals.ring(get_parent(), global_position, stat("range"), item["ring"])
	for enemy in hit:
		if item.has("damage"):
			enemy.take_damage(_damage(), _credit())
		if enemy.is_dead():
			continue
		if item.has("freeze"):
			enemy.apply_slow(0.0, effect(stat("freeze")))
		if item.has("stun"):
			enemy.apply_slow(STUN, effect(stat("stun")))
		if item.has("sleep"):
			enemy.apply_sleep(effect(stat("sleep")))


func _frame() -> int:
	if _frames() == 2:
		return 1 if _pulse > 0.0 or (_gas > 0.0) else 0
	# The Pounder: down in one go, then winched back up.
	if _pulse > PULSE_TIME * 0.5:
		return 2
	return 3 if _pulse > 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if _pulse > 0.0 and item.has("wave"):
		var t := 1.0 - _pulse / PULSE_TIME
		var color: Color = item["wave"]
		canvas.draw_circle(Vector2.ZERO, stat("range") * t, Color(color, color.a * (1.0 - t * 0.6)))


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _gas <= 0.0:
		return
	var t := 1.0 - _gas / GAS_TIME
	var cell := Vector2(GAS.get_width() / float(GAS_FRAMES), GAS.get_height())
	var fade := minf(t * 6.0, 1.0) * minf((1.0 - t) * 2.0, 1.0)
	for i in GAS_PUFFS:
		var way := Vector2.from_angle(i * 2.4 + 0.4 * t)
		var out := stat("range") * sqrt((i + 0.5) / GAS_PUFFS) * minf(0.35 + t * 1.6, 1.0) * 0.85
		var at := way * out * Vector2(1.0, 0.85) + Vector2(0, -8.0 * t)
		canvas.draw_texture_rect_region(GAS, Rect2((at - cell / 2.0).round(), cell),
			Rect2(Vector2((i % GAS_FRAMES) * cell.x, 0), cell), Color(GAS_COLOR, 0.8 * fade))
