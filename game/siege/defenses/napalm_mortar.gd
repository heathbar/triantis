extends "res://game/siege/defenses/lobber.gd"

const ModArt := preload("res://game/class_mods/mod_art.gd")
const EVERY := 0.4
const FLAMES := 9
const SCORCH := Color(0.08, 0.04, 0.02, 0.45)

var _fires: Array = []


func set_rubble(on: bool) -> void:
	super(on)
	_fires.clear()


func start_build_phase() -> void:
	super()
	_fires.clear()


func _land(at: Vector2, damage: int) -> void:
	super(at, damage)
	_fires.append({"at": at, "left": effect(item["burns"]["for"]), "tick": 0.0})


func _animate(delta: float) -> void:
	super(delta)
	for i in range(_fires.size() - 1, -1, -1):
		var fire: Dictionary = _fires[i]
		fire["left"] -= delta
		fire["tick"] -= delta
		if fire["left"] <= 0.0:
			_fires.remove_at(i)
		elif fire["tick"] <= 0.0:
			fire["tick"] = EVERY
			for enemy: Enemy in game.crowd.within(fire["at"], stat("radius")):
				_dose(enemy, item["burns"], "burn")


func _draw_flames(canvas: CanvasItem, over: bool) -> void:
	for fire: Dictionary in _fires:
		var fade := minf(fire["left"] * 2.0, 1.0)
		for i in FLAMES:
			if (i % 3 == 0) != over:
				continue
			var way := Vector2.from_angle(i * 2.4) * stat("radius") * 0.85 * sqrt((i + 0.5) / FLAMES)
			var flame := ModArt.frame_at("burn_flame", _age + i * 0.13)
			canvas.draw_texture(flame, (to_local(fire["at"]) + way - Vector2(flame.get_width() / 2.0, flame.get_height() - 2.0)).round(),
				Color(1, 1, 1, fade))


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	for fire: Dictionary in _fires:
		canvas.draw_circle(to_local(fire["at"]), stat("radius"), SCORCH)
	_draw_flames(canvas, false)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_flames(canvas, true)
