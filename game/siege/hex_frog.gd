extends Node2D
# It looks after itself: the totem can be sold or broken before the hex ends.

const SiegeDefense := preload("res://game/siege/siege_defense.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const PUFF := Color(0.7, 0.4, 1.0)
const FRAMES := 4
const HOP_EVERY := 1.1
const HOP_TIME := 0.32
const HOP_HEIGHT := 7.0

var _enemy: Enemy
var _left := 0.0
var _contact := 0
var _age := 0.0


static func cast(world: Node, enemy: Enemy, seconds: float) -> void:
	var frog := new()
	frog._enemy = enemy
	frog._left = seconds
	frog._contact = enemy.contact_damage
	frog._age = randf() * HOP_EVERY
	frog.position = enemy.global_position
	enemy.contact_damage = 0
	enemy.visible = false
	enemy.apply_sleep(seconds)
	world.add_child(frog)
	Visuals.ring(world, enemy.global_position, 16.0, PUFF)


func _physics_process(delta: float) -> void:
	_age += delta
	_left -= delta
	if not is_instance_valid(_enemy) or _enemy.is_dead():
		queue_free()
		return
	position = _enemy.global_position
	if _left <= 0.0:
		_enemy.contact_damage = _contact
		_enemy.visible = true
		Visuals.ring(get_parent(), position, 16.0, PUFF)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := fmod(_age, HOP_EVERY)
	var up := sin(t / HOP_TIME * PI) if t < HOP_TIME else 0.0
	var frame := (1 if up < 0.5 else 2) if up > 0.0 else (3 if t > HOP_EVERY * 0.8 else 0)
	SiegeDefense.draw_art(self, "hex_frog", FRAMES, frame, Vector2.ZERO, ActTheme.shadow_ink(), true)
	SiegeDefense.draw_art(self, "hex_frog", FRAMES, frame, Vector2(0, -roundf(up * HOP_HEIGHT)))
