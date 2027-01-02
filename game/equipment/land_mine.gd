extends Deployable

const ARM_TIME := 0.6
const TRIGGER_RADIUS := 9.0
const TEXTURE := preload("res://assets/weapons/equipment/land_mine.png")
const LIGHT_PIXELS: Array[Vector2] = [Vector2(-1, -1), Vector2(0, -2)]
const LIGHT_OFF := Color(0.35, 0.05, 0.05)

var _armed_in := ARM_TIME
var _blink := 0.0


func _ready() -> void:
	super()


func _ghost_tick(delta: float) -> void:
	_blink += delta
	_armed_in = maxf(_armed_in - delta, 0.0)
	queue_redraw()


func _tick(delta: float) -> void:
	_blink += delta
	_armed_in = maxf(_armed_in - delta, 0.0)
	if _armed_in == 0.0 and not enemies_within(global_position, TRIGGER_RADIUS).is_empty():
		_explode()
		return
	queue_redraw()


func _explode() -> void:
	explode(global_position, stats["radius"], int(stats["damage"]), stats.get("knockback", 0.0))
	expire()


func _draw() -> void:
	draw_centered(TEXTURE)
	var lit := _armed_in > 0.0 or fmod(_blink, 0.8) < 0.4
	if not lit:
		for p in LIGHT_PIXELS:
			draw_rect(Rect2(p, Vector2.ONE), LIGHT_OFF)
