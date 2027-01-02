extends Sprite2D

const PlayerSkins := preload("res://game/player/player_skins.gd")
const SHADER := preload("res://game/player/armor_swap.gdshader")
const DEAD_BRIGHTNESS := 0.3
const FLASH_STRENGTH := 0.8
const WALK_STEP_PX := 10.0
const WALK_MIN_SPEED := 8.0
## So a one-frame stall (network jitter, a wall scrape) doesn't flicker back to
## standing.
const WALK_LINGER := 0.12

var skin := 0:
	set(value):
		skin = value
		_apply_skin()
var armor_color := Color.WHITE:
	set(value):
		armor_color = value
		_material.set_shader_parameter("armor_color", value)
var dimmed := false:
	set(value):
		dimmed = value
		_material.set_shader_parameter("brightness", DEAD_BRIGHTNESS if value else 1.0)

var _material := ShaderMaterial.new()
var _flash_tween: Tween
var _facing_left := false
var _walk_frame := -1
var _walk_dist := 0.0
var _last_pos := Vector2.INF
var _walk_linger := 0.0


func _init() -> void:
	_material.shader = SHADER
	material = _material
	# Placed by _place() instead: centring an odd-sized picture puts its edges
	# on half pixels, where nearest-neighbour sampling flickers between a
	# pixel and its (often transparent) neighbour as the player moves.
	centered = false
	_apply_skin()


func _apply_skin() -> void:
	_show_frame(_walk_frame)


func _process(delta: float) -> void:
	var pos := global_position
	var moved := 0.0 if _last_pos == Vector2.INF else pos.distance_to(_last_pos)
	_last_pos = pos
	if moved > 50.0:  # Teleported, not a step.
		moved = 0.0
	if not dimmed and delta > 0.0 and moved / delta >= WALK_MIN_SPEED:
		_walk_linger = WALK_LINGER
		_walk_dist += moved
	else:
		_walk_linger -= delta
	var frame_to_show := -1
	if _walk_linger > 0.0:
		frame_to_show = int(_walk_dist / WALK_STEP_PX) % PlayerSkins.WALK_FRAMES
	else:
		_walk_dist = 0.0
	if frame_to_show != _walk_frame:
		_show_frame(frame_to_show)


func _show_frame(index: int) -> void:
	_walk_frame = index
	var strip := PlayerSkins.walk_texture(skin)
	if index >= 0 and strip:
		texture = strip
		hframes = PlayerSkins.WALK_FRAMES
		frame = index
	else:
		texture = PlayerSkins.texture(skin)
		hframes = 1
		frame = 0
	_place()


func face(angle: float) -> void:
	_facing_left = cos(angle) < -0.01
	_place()


func _place() -> void:
	flip_h = _facing_left
	# Centred on the figure, not the PNG.
	var centre := PlayerSkins.art_rect(skin).get_center()
	if _facing_left:
		centre.x = PlayerSkins.texture(skin).get_width() - centre.x
	offset = (-centre).round()
	if _walk_frame % 2 == 1 and not PlayerSkins.walk_texture(skin):
		offset.y -= 1.0


func flash(color: Color, hold: float, fade: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_material.set_shader_parameter("flash_color", color)
	_set_flash(FLASH_STRENGTH)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(hold)
	_flash_tween.tween_method(_set_flash, FLASH_STRENGTH, 0.0, fade)


func clear_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_set_flash(0.0)


func _set_flash(amount: float) -> void:
	_material.set_shader_parameter("flash_amount", amount)


static func make_material(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("armor_color", color)
	return m
