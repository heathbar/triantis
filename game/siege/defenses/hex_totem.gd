extends "res://game/siege/siege_defense.gd"

const HexFrog := preload("res://game/siege/hex_frog.gd")
const GLOW_TIME := 0.6

var _glow := 0.0


func _animate(delta: float) -> void:
	_glow = maxf(_glow - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var foe := _toughest(game.crowd.within(global_position, stat("range")).filter(_may_hold))
	if foe == null:
		return
	var seconds := effect(stat("hex"))
	_cooldown = seconds + stat("rest")
	_glow = GLOW_TIME
	_hold(foe, seconds)
	HexFrog.cast(get_parent(), foe, seconds)


func _frame() -> int:
	return 1 if _glow > 0.0 or _cooldown == 0.0 else 0


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
