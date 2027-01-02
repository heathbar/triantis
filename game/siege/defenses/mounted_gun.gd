extends "res://game/siege/defenses/shooter.gd"

const PlayerGun := preload("res://game/player/player_gun.gd")
const SOUND_POLYPHONY := 4
const TURN := 14.0

var _gunner: Node
var _want := Vector2.RIGHT
var _sound: AudioStreamPlayer


func _ready() -> void:
	super()
	if ghost:
		return
	_sound = AudioStreamPlayer.new()
	_sound.stream = PlayerGun.shot_sound("minigun")
	_sound.bus = Global.SFX_BUS
	_sound.volume_linear = PlayerGun.shot_volume("minigun")
	_sound.max_polyphony = SOUND_POLYPHONY
	add_child(_sound)


func can_echo() -> bool:
	return false


func takes_gunner() -> bool:
	return not rubble


func _act(_delta: float) -> void:
	pass


func mounted_aim(player: Node, aim: Vector2, delta: float) -> void:
	if aim == Vector2.ZERO or rubble or not game.is_wave_running():
		return
	_gunner = player
	_want = aim
	_aim = rotate_toward(_aim, aim.angle(), TURN * delta)
	if _cooldown == 0.0:
		_cooldown = stat("interval")
		_fire()
		_sound.play()


func _spot() -> Vector2:
	return global_position + _want * stat("range")


# Whoever fires it, not whoever paid for it.
func _credit() -> Node:
	return _gunner if is_instance_valid(_gunner) else super()
