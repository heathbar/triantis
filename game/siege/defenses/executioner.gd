extends "res://game/siege/siege_defense.gd"

const ModArt := preload("res://game/class_mods/mod_art.gd")
const CHOP_TIME := 0.4
const CHOP := [1, 2, 3, 3]

var _chop := 0.0


func can_echo() -> bool:
	return false


func deals_damage() -> bool:
	return true


func _animate(delta: float) -> void:
	_chop = maxf(_chop - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var share := effect(stat("below"))
	var weak: Array[Enemy] = game.crowd.within(global_position, stat("range")).filter(func(enemy: Enemy) -> bool:
		return enemy.health <= enemy.max_health * share)
	var condemned := _toughest(weak)
	if condemned == null:
		return
	_cooldown = stat("interval")
	_chop = CHOP_TIME
	var at := condemned.global_position
	ModArt.play(get_parent(), "wind_blade_28", at, 0.05, PI / 2.0)
	_hurt(condemned, condemned.damage_to_kill())


func _frame() -> int:
	return CHOP[int((1.0 - _chop / CHOP_TIME) * CHOP.size())] if _chop > 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
