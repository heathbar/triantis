extends "res://scripts/siege/siege_defense.gd"

const ModFxCore := preload("res://scripts/class_mods/mod_fx_core.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")
const POOL_FRAME := 0.35
const SWAY_FRAME := 0.22
const SLOW_LASTS := 0.25
const SCATTER := 26
const SCATTER_FRAMES := 4
# The speed the trap's damage is meant for: a Grunt's.
const USUAL_SPEED := 30.0
const SPEED_MULT := Vector2(0.5, 4.0)
const FLAMES := [Vector2(-9, -6), Vector2(6, -9), Vector2(-2, 2), Vector2(10, 4), Vector2(-10, 8), Vector2(3, 11)]

var _out := 0.0
var _burning := 0.0
var _scatter := PackedVector2Array()


func _ready() -> void:
	super()
	if not item.has("range"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	for i in SCATTER:
		var p := Vector2.from_angle(rng.randf() * TAU) * stat("range") * sqrt(rng.randf_range(0.15, 1.0))
		if game.map.is_floor_at(position + p):
			_scatter.append(p.round())


func _animate(delta: float) -> void:
	_out = maxf(_out - delta, 0.0)
	_burning = maxf(_burning - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = stat("interval")
	var on: Array[Enemy] = _standing_on()
	if item.has("range"):
		on = game.crowd.within(global_position, stat("range"))
	if item.has("burns"):
		_catch_fire(on)
	if on.is_empty() or _jammed_by(on):
		return
	_out = stat("interval") * 1.5
	for enemy in on:
		if item.has("damage"):
			enemy.take_damage(_damage(stat("damage") * _speed_mult(enemy)), _credit())
		if enemy.is_dead():
			continue
		if _burning > 0.0:
			var burn: Dictionary = item["burns"]
			game.class_mod_fx.poison(enemy, strength(burn["dps"]), burn["secs"], 0.0, _credit(), false, "burn", 0.0,
				burn["stacks"])
		if item.has("slow"):
			enemy.apply_slow(stat("slow"), stat("interval") + SLOW_LASTS)


func _speed_mult(enemy: Enemy) -> float:
	if not item.get("by_speed", false):
		return 1.0
	return clampf(enemy.velocity.length() / USUAL_SPEED, SPEED_MULT.x, SPEED_MULT.y)


func _catch_fire(on: Array[Enemy]) -> void:
	var lit := false
	for enemy in on:
		lit = lit or ModFxCore.is_burning(enemy)
	if not lit:
		for shot in get_tree().get_nodes_in_group("projectiles"):
			lit = lit or (shot.get("wave_art") == "flame" and rect().has_point(shot.global_position))
	if lit and _burning == 0.0:
		_burning = effect(item["burns"]["for"])


func _frame() -> int:
	match kind:
		"spike_trap":
			return 2 if _out > stat("interval") * 0.75 else (1 if _out > 0.0 else 0)
		"razor_grass":
			return int(_age / SWAY_FRAME) % _frames()
	return int(_age / POOL_FRAME) % _frames()


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	if rubble:
		return
	for i in _scatter.size():
		draw_art(canvas, "caltrop", SCATTER_FRAMES, i % SCATTER_FRAMES, _scatter[i], ActTheme.shadow_ink(), true)
		draw_art(canvas, "caltrop", SCATTER_FRAMES, i % SCATTER_FRAMES, _scatter[i], _tint())


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _burning <= 0.0:
		return
	for i in FLAMES.size():
		var flame := ModArt.frame_at("burn_flame", _age + i * 0.13)
		canvas.draw_texture(flame, (FLAMES[i] - Vector2(flame.get_width() / 2.0, flame.get_height() - 2.0)).round())
