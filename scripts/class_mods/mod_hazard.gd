extends Node2D
## A burning line (Rail III): hurts enemies on it every TICK.
## (The Class Mod effects node adds it: add_hazard().)

const BossBody := preload("res://scripts/bosses/boss_body.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")

const TICK := 0.4
## The far end, relative to the start.
var to := Vector2.ZERO
var radius := 6.0
var left := 3.0
var damage := 1
var source: Node
var color := Color.WHITE
## Another game's line, shown here (braid_link.gd): it hurts nothing.
var cosmetic := false
var _life := 3.0
var _tick := 0.0


func _ready() -> void:
	z_index = -7
	_life = left


func _physics_process(delta: float) -> void:
	left -= delta
	_tick -= delta
	if _tick <= 0.0 and not cosmetic:
		_tick = TICK
		var a := global_position
		var b := global_position + to
		DamageStats.push(DamageStats.CLASS_MOD)
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if e is BossBody or not e.has_method("take_damage"):
				continue
			var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
			if Geometry2D.get_closest_point_to_segment(e.global_position, a, b).distance_to(e.global_position) <= reach:
				e.take_damage(damage, source if is_instance_valid(source) else null)
		DamageStats.pop()
	queue_redraw()
	if left <= 0.0:
		queue_free()


func _draw() -> void:
	var fade := clampf(left / _life, 0.0, 1.0)
	var c := Color(color, 0.45 * fade + 0.1)
	# A burning line (Rail III): the ember ribbon tiled along it, and
	# small flames stood upright along it, dying down as it burns out.
	var t := Time.get_ticks_msec() / 1000.0
	var strip := ModArt.frame_at("burn_strip", t, 0.09)
	if strip == null:
		draw_line(Vector2.ZERO, to, c, radius * 2.0)
		return
	var length := to.length()
	var w := strip.get_width()
	var h := strip.get_height()
	var tint := Color(1, 1, 1, minf(1.0, fade * 2.5))
	draw_set_transform(Vector2.ZERO, to.angle(), Vector2.ONE)
	var x := 0.0
	while x < length:
		var seg := minf(w, length - x)
		draw_texture_rect_region(strip, Rect2(x, -h / 2.0, seg, h), Rect2(0, 0, seg, h), tint)
		x += w
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var flames := ModArt.frames("burn_flame")
	if flames.is_empty():
		return
	var dir := to / maxf(length, 0.001)
	var step := 9.0
	var n := int(length / step)
	# Flames go out from the ends first, the middle last.
	for i in n + 1:
		var along := float(i) / maxf(n, 1)
		var keep := 1.0 - absf(along - 0.5) * 2.0
		if fade < 0.35 * (1.0 - keep):
			continue
		var tex: Texture2D = flames[(int(t / 0.08) + i * 3) % flames.size()]
		var s := clampf(fade * 1.6, 0.35, 1.0) * (0.8 + 0.2 * float((i * 7) % 3) / 2.0)
		var size := tex.get_size() * s
		var at := dir * (along * length)
		draw_texture_rect(tex, Rect2(at + Vector2(-size.x / 2.0, 1.0 - size.y), size), false, tint)
