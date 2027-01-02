extends Deployable

## So enemies don't jitter about the exact centre.
const CORE := 18.0
const COLOR := Color(0.6, 0.35, 1.0)
const TEXTURE := preload("res://assets/weapons/equipment/gravity_well.png")
const TEXTURE_ALPHA := 0.85
const SPIN := -1.2
const CORE_TEXTURE := preload("res://assets/weapons/equipment/gravity_well_core.png")
const CORE_BASE := Vector2(11, 20)
const CORE_ORB := Vector2(0, -9)

var _anim := 0.0


func _ghost_tick(delta: float) -> void:
	_anim += delta
	queue_redraw()


func _tick(delta: float) -> void:
	_anim += delta
	var pull: float = stats["pull"]
	for enemy in enemies_within(global_position, stats["radius"]):
		if not enemy.has_method("apply_pull"):
			continue
		var to_center := global_position - enemy.global_position
		var dist := to_center.length()
		if dist < 1.0:
			continue
		enemy.apply_pull(to_center / dist * pull * minf(dist / CORE, 1.0))
	queue_redraw()


func _draw() -> void:
	var radius: float = stats.get("radius", 0.0)
	if radius > 0.0:
		var s := radius * 2.0 / TEXTURE.get_width()
		draw_set_transform(Vector2.ZERO, _anim * SPIN, Vector2(s, s))
		draw_texture(TEXTURE, -TEXTURE.get_size() / 2.0, Color(1, 1, 1, TEXTURE_ALPHA))
		draw_set_transform(Vector2.ZERO, 0.0)
	draw_time_ring(radius + 2.0, Color(1, 1, 1, 0.5), 1.0)
	draw_texture(CORE_TEXTURE, -CORE_BASE)
	var throb := 0.5 + 0.5 * sin(_anim * 5.0)
	draw_circle(CORE_ORB, 4.0 + throb * 1.5, Color(COLOR, 0.12 + 0.12 * throb))
