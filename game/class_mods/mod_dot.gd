extends Node2D
## Poison, fire or bleeding on an enemy (a child of it).
## The Class Mod effects node (`fx`: game/class_mods/class_mod_fx.gd)
## adds it (poison()); its spread, heal and burst go back through it.

const BossBody := preload("res://game/bosses/boss_body.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")

const COLORS := {"toxin": Color(0.6, 1.0, 0.2, 0.8), "burn": Color(1.0, 0.5, 0.15, 0.9),
	"bleed": Color(0.85, 0.1, 0.15, 0.85)}
var kind := "toxin"
## Total damage a second: per_stack x stacks.
var dps := 1.0
var per_stack := 1.0
var stacks := 1
var max_stacks := 1
var left := 3.0
var spread := 0.0
var heals := false
var explode := 0.0
var source: Node
## What its damage counts as on the DAMAGE page (DamageStats).
var credit_as := DamageStats.CLASS_MOD
var defense: Node
var fx: Node
var _tick := 0.0
var _owed := 0.0


func _ready() -> void:
	var host := get_parent()
	if (spread > 0.0 or heals or explode > 0.0) and host.has_signal("died"):
		host.died.connect(_on_host_died, CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	left -= delta
	_owed += dps * delta
	_tick += delta
	if _tick >= 0.5 and _owed >= 1.0:
		_tick = 0.0
		var host := get_parent()
		var amount := floori(_owed)
		_owed -= amount
		if host.has_method("take_damage") and not host.is_dead():
			DamageStats.push(credit_as, defense if is_instance_valid(defense) else null)
			host.take_damage(amount, source if is_instance_valid(source) else null)
			DamageStats.pop()
	queue_redraw()
	if left <= 0.0:
		queue_free()


func _on_host_died(_killer: Node, at: Vector2) -> void:
	if not is_instance_valid(fx):
		return
	var src: Node = source if is_instance_valid(source) else null
	if spread > 0.0:
		DamageStats.push(credit_as)
		for e: Node2D in fx.get_tree().get_nodes_in_group("enemies"):
			if e != get_parent() and not e is BossBody and e.global_position.distance_to(at) <= spread:
				fx.poison(e, dps, maxf(left, 2.0), spread, src, heals, kind, explode)
		DamageStats.pop()
	if heals:
		fx.heal_nearest(at, src)
	if explode > 0.0:
		fx.call_deferred("_area", at, explode, maxi(roundi(dps * 3.0), 1), src)
		Visuals.blast(fx.game, at, explode)


func _draw() -> void:
	# assets/class_mods/dot_<kind>-N.png over the host, upright, sized
	# to it (an elite or Brute gets bigger flames), each host on its own
	# beat. Fire burns brighter and bigger with more stacks.
	var t := Time.get_ticks_msec() / 1000.0 + float(get_instance_id() % 97) * 0.013
	var tex := ModArt.frame_at("dot_" + kind, t, 0.08)
	var host := get_parent()
	var he: float = host.half_extent() if host.has_method("half_extent") else 8.0
	var k := clampf(he / 8.0, 1.0, 2.5)
	if kind == "burn":
		k *= 1.0 + 0.04 * (stacks - 1)
	draw_set_transform(Vector2.ZERO, -global_rotation, Vector2.ONE / global_scale.abs().max(Vector2(0.01, 0.01)))
	if tex == null:
		draw_circle(Vector2.ZERO, 2.0, COLORS.get(kind, Color.WHITE))
		return
	var size := tex.get_size() * roundf(k * 2.0) / 2.0
	draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -size.y * 0.62), size), false)
