extends Node2D
## A Void vortex (Void III): drags enemies within `radius` into its middle
## until it's spent, then collapses (crush_damage within `crush` of its
## middle, through the effects node's _area: the mod's damage), drawn as
## the Gravity Well's swirl, small and fading.
## (The Class Mod effects node adds it: add_vortex().)

const BossBody := preload("res://scripts/bosses/boss_body.gd")
const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")

## The collapse's ring (ClassModFx TINTS["void"]).
const COLOR := Color(0.6, 0.35, 1.0)

const TEXTURE := preload("res://assets/weapons/equipment/gravity_well.png")
## The middle, where the pull eases off (as the Gravity Well's CORE).
const CORE := 10.0
const SPIN := -3.0
var radius := 56.0
var left := 1.5
var pull := 100.0
var crush := 0.0
var crush_damage := 0
var source: Node
## The effects node (its _area deals the collapse).
var fx: Node
## Another game's vortex, shown here (braid_link.gd): it pulls nothing.
var cosmetic := false
var _life := 1.5
var _age := 0.0


func _ready() -> void:
	z_index = -7
	_life = maxf(left, 0.01)


func _physics_process(delta: float) -> void:
	left -= delta
	_age += delta
	queue_redraw()
	if left <= 0.0:
		if not cosmetic:
			_collapse()
		queue_free()
		return
	if cosmetic:
		return
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("apply_pull"):
			continue
		var to_me := global_position - e.global_position
		var dist := to_me.length()
		if dist > radius or dist < 1.0:
			continue
		e.apply_pull(to_me / dist * pull * minf(dist / CORE, 1.0))

## Void III's end: what it dragged in takes the pop's damage again.


func _collapse() -> void:
	if crush <= 0.0 or crush_damage <= 0 or not is_instance_valid(fx) \
			or not is_instance_valid(source):
		return
	fx._area(global_position, crush, crush_damage, source)
	Visuals.ring(get_parent(), global_position, crush, COLOR)
	ModArt.play(get_parent(), "arcane_pop", global_position, 0.05)


func _draw() -> void:
	# Grows in fast, fades over the last third.
	var k := minf(_age / 0.15, 1.0)
	var a := clampf(left / (_life / 3.0), 0.0, 1.0) * 0.8
	var s := radius * 2.0 * k / TEXTURE.get_width()
	draw_set_transform(Vector2.ZERO, _age * SPIN, Vector2(s, s))
	draw_texture(TEXTURE, -TEXTURE.get_size() / 2.0, Color(1, 1, 1, a))
