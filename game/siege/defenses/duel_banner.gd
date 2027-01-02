extends "res://game/siege/siege_defense.gd"

const EVERY := 0.3
const LET_GO := 1.2
const PENNANT := Color(0.9, 0.2, 0.2)

var _foe: Enemy
var _adding := false


func deals_damage() -> bool:
	return true


func set_rubble(on: bool) -> void:
	super(on)
	_challenge(null)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = EVERY
	if not is_instance_valid(_foe) or _foe.is_dead() \
			or global_position.distance_to(_foe.global_position) > stat("range") * LET_GO:
		_challenge(_toughest(game.crowd.within(global_position, stat("range"))))


func _challenge(foe: Enemy) -> void:
	if is_instance_valid(_foe) and _foe.hurt.is_connected(_on_foe_hurt):
		_foe.hurt.disconnect(_on_foe_hurt)
	_foe = foe
	if _foe:
		_foe.hurt.connect(_on_foe_hurt)


func _on_foe_hurt(_source: Node) -> void:
	var striker := Enemy.melee_striker
	if _adding or not is_instance_valid(striker) or not "melee_damage" in striker:
		return
	# Not inside the hit: a second death in there would count twice.
	_add_to_hit.call_deferred(_foe.get_instance_id(), maxi(roundi(striker.melee_damage * effect(stat("boost"))), 1), striker)


func _add_to_hit(id: int, amount: int, striker: Variant) -> void:
	var enemy := instance_from_id(id) as Enemy
	if enemy == null or enemy.is_dead() or not is_instance_valid(striker):
		return
	var outer := Enemy.melee_striker
	Enemy.melee_striker = striker
	_adding = true
	DamageStats.push(DamageStats.EQUIPMENT, self)
	enemy.take_damage(amount, striker)
	DamageStats.pop()
	_adding = false
	Enemy.melee_striker = outer


func _frame() -> int:
	return int(_age / 0.16) % _frames()


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if not is_instance_valid(_foe) or _foe.is_dead():
		return
	var foot := (to_local(_foe.global_position) + Vector2(0, -_foe.half_extent() - 6.0)).round()
	var wave := roundf(sin(_age * 6.0))
	canvas.draw_rect(Rect2(foot + Vector2(-1, -13), Vector2(1, 13)), Color(0.85, 0.75, 0.5))
	canvas.draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -13), foot + Vector2(9, -10 + wave), foot + Vector2(0, -7)]), PENNANT)
