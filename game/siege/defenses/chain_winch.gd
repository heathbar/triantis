extends "res://game/siege/siege_defense.gd"

const TurretArt := preload("res://game/equipment/turret_art.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const THROW := 0.22
const LONGEST := 2.0
const NEAR := 26.0
const FREE_AFTER := 1.0
const LINK := 4.0
const CHAIN := Color(0.5, 0.5, 0.56)

var _aim := PI / 2.0
var _prey: Enemy
var _out := 0.0


func can_echo() -> bool:
	return false


func set_rubble(on: bool) -> void:
	super(on)
	_prey = null


func _act(delta: float) -> void:
	if not is_instance_valid(_prey) or _prey.is_dead():
		_prey = null
		if _cooldown == 0.0:
			_prey = _choose()
			_out = 0.0
			if _prey:
				_cooldown = stat("interval")
		return
	_aim = _head().angle_to_point(to_local(_prey.global_position))
	_out += delta
	if _out < THROW:
		return
	var to := global_position - _prey.global_position
	if to.length() - _prey.half_extent() > NEAR and _out < LONGEST:
		_prey.apply_slow(STUN, 0.1)
		_prey.apply_pull(to.normalized() * stat("pull"))
		return
	var secs := effect(stat("stun"))
	_hold(_prey, secs + FREE_AFTER)
	_prey.apply_slow(STUN, secs)
	Visuals.ring(get_parent(), _prey.global_position, 16.0, item["color"])
	_hurt(_prey, _damage())
	_prey = null


func _choose() -> Enemy:
	var seen: Array[Enemy] = game.crowd.within(global_position, stat("range")).filter(func(enemy: Enemy) -> bool:
		return _may_hold(enemy) and global_position.distance_to(enemy.global_position) - enemy.half_extent() > NEAR)
	seen.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.health > b.health)
	for enemy in seen.slice(0, 6):
		if _in_the_open(enemy):
			return enemy
	return null


func _head() -> Vector2:
	return Vector2(0, -stat("head"))


func _frame() -> int:
	return TurretArt.frame(_aim)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble or not is_instance_valid(_prey) or _prey.is_dead():
		return
	var from := _head() + TurretArt.muzzle(_aim, stat("tip"))
	var to := from.lerp(to_local(_prey.global_position), clampf(_out / THROW, 0.0, 1.0))
	var links := maxi(int(from.distance_to(to) / LINK), 1)
	for i in links:
		var p := from.lerp(to, (i + 0.5) / links).round()
		canvas.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 2) if i % 2 else Vector2(2, 3)), CHAIN.darkened(0.3 * (i % 2)))
	var way := from.direction_to(to)
	for side: float in [-1.0, 1.0]:
		var barb := to - way.rotated(side * 0.7) * 6.0
		canvas.draw_line(to, barb, Color(0.8, 0.82, 0.88), 2.0)
