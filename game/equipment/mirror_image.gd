extends Deployable

const PlayerSprite := preload("res://game/player/player_sprite.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const TINT := Color(0.7, 0.55, 1.0)
const SMOKE_FRAME := 0.06
const GRACE := 0.25

var _sprite: Sprite2D
var _gun: Sprite2D


func _ready() -> void:
	super()
	_sprite = PlayerSprite.new()
	add_child(_sprite)
	_gun = PlayerGun.new()
	_gun.z_index = 1
	add_child(_gun)
	if ghost:
		return
	if is_instance_valid(owner_player):
		_dress(owner_player.skin, owner_player.gun["type"], owner_player.body.rotation)
		_blink()
	add_to_group("decoys")


func ghost_setup() -> Dictionary:
	if not is_instance_valid(owner_player):
		return {}
	return {"skin": owner_player.skin, "gun": owner_player.gun["type"], "aim": owner_player.body.rotation}


func apply_ghost_setup(setup: Dictionary) -> void:
	_dress(int(setup.get("skin", 0)), str(setup.get("gun", "")), float(setup.get("aim", 0.0)))


func _dress(skin: int, gun: String, aim: float) -> void:
	_sprite.skin = skin
	_sprite.armor_color = owner_color()
	_sprite.face(aim)
	_gun.show_gun(gun)
	_gun.aim(aim)


func _blink() -> void:
	var p: CharacterBody2D = owner_player
	var direction := Vector2.from_angle(p.body.rotation)
	if p.velocity.length() > 10.0:
		direction = p.velocity.normalized()
	ModArt.play(get_parent(), "smoke_puff", global_position, SMOKE_FRAME)
	# A push, not a jump: walls stop it, and nothing takes it for a shove
	# through one (map_guard.gd).
	p.move_and_collide(direction * stats["distance"])
	p.stay_in_bounds()
	p._stay_on_screen(global_position)
	p.extend_invulnerability(GRACE)
	ModArt.play(get_parent(), "smoke_puff", p.global_position, SMOKE_FRAME)


func lures(pos: Vector2) -> bool:
	return global_position.distance_to(pos) <= stats.get("lure", 0.0)


func expire() -> void:
	if not is_queued_for_deletion() and is_inside_tree() and not ghost:
		ModArt.play(get_parent(), "smoke_puff", global_position, SMOKE_FRAME)
	super()


func _tick(_delta: float) -> void:
	_shimmer()


func _ghost_tick(_delta: float) -> void:
	_shimmer()


func _shimmer() -> void:
	modulate = Color(TINT.lerp(Color.WHITE, 0.4 + 0.3 * sin(_age * 9.0)), 0.75 + 0.15 * sin(_age * 13.0))
	queue_redraw()


func _draw() -> void:
	draw_time_ring(14.0, TINT, 1.0)
