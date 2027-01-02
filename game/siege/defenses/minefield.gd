extends "res://game/siege/siege_defense.gd"

const Blast := preload("res://game/equipment/blast.gd")
const FEELS := 7.0
const PUSH := 24.0
const SPOTS := [Vector2(-15, -9), Vector2(14, -3), Vector2(-3, 14), Vector2(15, 15), Vector2(-17, 9), Vector2(1, -16)]
const GROWS_FROM := 0.35

var _spots := PackedVector2Array()
var _up: Array[bool] = []


func _ready() -> void:
	super()
	for spot: Vector2 in SPOTS:
		if _spots.size() < int(stat("mines")) and game.map.is_floor_at(position + spot):
			_spots.append(spot)
			_up.append(true)


func start_build_phase() -> void:
	super()
	_up.fill(true)


func _act(_delta: float) -> void:
	if _cooldown == 0.0:
		var gone := _up.find(false)
		if gone >= 0:
			_up[gone] = true
			_cooldown = stat("interval")
	if _jammed > 0.0:
		return
	for i in _spots.size():
		if not _up[i]:
			continue
		var at := global_position + _spots[i]
		var on: Enemy = game.crowd.nearest(at, FEELS)
		if on == null:
			continue
		if _jammed_by([on] as Array[Enemy]):
			return
		if not _up.has(false):
			_cooldown = stat("interval")
		_up[i] = false
		for enemy: Enemy in game.crowd.within(at, stat("radius")):
			_hurt(enemy, _damage(), at.direction_to(enemy.global_position) * PUSH)
		Blast.spawn(get_parent(), at, stat("radius"))


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	for i in _spots.size():
		if _up[i]:
			draw_art(canvas, "mine", 2, 0, _spots[i], ActTheme.shadow_ink(), true)


func _draw() -> void:
	super()
	var next := _up.find(false)
	for i in _spots.size():
		if _up[i]:
			draw_art(self, "mine", 2, int(_age * 2.0 + i) % 2, _spots[i], _tint())
		elif i == next:
			var t := 1.0 - _cooldown / stat("interval")
			draw_art(self, "mine", 2, 0, _spots[i], Color(1, 1, 1, lerpf(0.0, 0.6, t)))
