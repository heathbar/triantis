extends Node2D
## A spike trap left by a Nailer rivet.
## (The Class Mod effects node adds it: add_spike().)

const BossBody := preload("res://scripts/bosses/boss_body.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")

## Reach (px, plus the enemy's size) and seconds between hits.
const RADIUS := 10.0
const TICK := 0.35

var left := 5.0
var damage := 1
## x speed for enemies on it (1 = no slow).
var slow := 1.0
var source: Node
## Another game's trap, shown here (braid_link.gd): it hurts nothing
## (its own game's does, through our enemies' mirrors there).
var cosmetic := false
var _tick := 0.0
var _age := 0.0


func _ready() -> void:
	z_index = -8
	add_to_group("deployables")


func _physics_process(delta: float) -> void:
	left -= delta
	_age += delta
	if _age < 0.2 or left < 0.4:
		queue_redraw()
	_tick -= delta
	if _tick <= 0.0 and not cosmetic:
		_tick = TICK
		DamageStats.push(DamageStats.CLASS_MOD)
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if e is BossBody or not e.has_method("take_damage"):
				continue
			var reach: float = RADIUS + (e.half_extent() if e.has_method("half_extent") else 8.0)
			if e.global_position.distance_to(global_position) <= reach:
				e.take_damage(damage, source if is_instance_valid(source) else null)
				if slow < 1.0 and is_instance_valid(e) and not e.is_dead():
					e.apply_slow(slow, TICK + 0.1)
		DamageStats.pop()
	if left <= 0.0:
		queue_free()


func _draw() -> void:
	# The nails pop up (frames 1-2) and rest (3); they sink away over
	# the last 0.4 s. A slowing trap (Nailer III) sits in a tar stain.
	var f := ModArt.frames("spike_trap")
	if f.is_empty():
		return
	var tex: Texture2D = f[0 if _age < 0.06 else (1 if _age < 0.12 else 2)]
	if left < 0.4:
		tex = f[0 if left < 0.15 else 1]
	if slow < 1.0:
		draw_circle(Vector2(0.5, 0.5), 9.0, Color(0.08, 0.06, 0.07, 0.35))
	draw_texture(tex, -tex.get_size() / 2.0)
