extends "res://game/siege/siege_defense.gd"

const PlayerSprite := preload("res://game/player/player_sprite.gd")
const MeleeSwing := preload("res://game/weapons/melee_swing.gd")
const DARK := Color(0.42, 0.3, 0.75, 0.75)
const ARC := PI * 0.8
const STAND := Vector2(0, -16)
const BOB := 1.0

var _watched: Node
var _figure: Node2D
var _sprite: PlayerSprite
var _clockwise := true


func _ready() -> void:
	super()
	_figure = Node2D.new()
	_figure.position = STAND
	_figure.modulate = DARK
	add_child(_figure)
	_sprite = PlayerSprite.new()
	_figure.add_child(_sprite)
	_look_like_builder()


func can_echo() -> bool:
	return false


func deals_damage() -> bool:
	return true


func set_rubble(on: bool) -> void:
	super(on)
	_figure.visible = not on


func _look_like_builder() -> void:
	if not is_instance_valid(builder):
		return
	_sprite.skin = builder.skin
	_sprite.armor_color = builder.color


func _animate(_delta: float) -> void:
	_figure.position = STAND + Vector2(0, roundf(sin(_age * 2.5) * BOB))
	if _watched == builder or not is_instance_valid(builder):
		return
	if is_instance_valid(_watched) and _watched.swing_started.is_connected(_on_swing):
		_watched.swing_started.disconnect(_on_swing)
	_watched = builder
	builder.swing_started.connect(_on_swing)
	_look_like_builder()


func _swing_damage() -> int:
	return maxi(roundi(builder.melee_damage * stat("copies") * pow(SiegeDefenses.level_damage, level - 1) * power), 1)


func _on_swing(original: Node) -> void:
	if rubble or not game.is_wave_running() or not is_instance_valid(builder):
		return
	var nearest: Enemy = game.crowd.nearest(global_position, stat("range"))
	if nearest == null:
		return
	var way := global_position.angle_to_point(nearest.global_position)
	_sprite.face(way)
	_show_swing(original, way)
	var outer := Enemy.melee_striker
	Enemy.melee_striker = builder
	for enemy: Enemy in game.crowd.within(global_position, stat("range")):
		if absf(angle_difference(way, global_position.angle_to_point(enemy.global_position))) <= ARC / 2.0:
			_hurt(enemy, _swing_damage())
	Enemy.melee_striker = outer


func _show_swing(original: Node, way: float) -> void:
	var swing := MeleeSwing.new()
	swing.cosmetic = true
	swing.inner = 9.0
	swing.reach = stat("range")
	swing.arc = ARC
	swing.interval = original.interval
	swing.speed = original.speed
	swing.weapon_type = original.weapon_type
	swing.clockwise = _clockwise
	_clockwise = not _clockwise
	swing.rotation = way
	_figure.add_child(swing)


func _frame() -> int:
	return int(_age / 0.18) % _frames()


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	_draw_reach(canvas)
