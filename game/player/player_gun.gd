extends Sprite2D
## An upright gun never turns, so a small triangle circling its crystal shows the
## aim.

const Guns := preload("res://game/weapons/guns.gd")

const TEXTURES := {
	"pistol": preload("res://assets/weapons/guns/pistol.png"),
	"smg": preload("res://assets/weapons/guns/smg.png"),
	"rivet_gun": preload("res://assets/weapons/guns/rivet.png"),
	"revolver": preload("res://assets/weapons/guns/revolver.png"),
	"shotgun": preload("res://assets/weapons/guns/shotgun.png"),
	"flamethrower": preload("res://assets/weapons/guns/flamethrower.png"),
	"arcane_staff": preload("res://assets/weapons/guns/arcane_staff.png"),
	"assault_rifle": preload("res://assets/weapons/guns/assault_rifle.png"),
	"sniper_rifle": preload("res://assets/weapons/guns/sniper.png"),
	"minigun": preload("res://assets/weapons/guns/minigun.png"),
	"marksman_rifle": preload("res://assets/weapons/guns/marksman_rifle.png"),
	"double_barrel": preload("res://assets/weapons/guns/double_barrel.png"),
	"fire_staff": preload("res://assets/weapons/guns/fire_staff.png"),
	"redline_minigun": preload("res://assets/weapons/guns/redline_minigun.png"),
	"crossbow": preload("res://assets/weapons/guns/crossbow.png"),
	"echo_staff": preload("res://assets/weapons/guns/echo_staff.png"),
	"napalm_thrower": preload("res://assets/weapons/guns/napalm_thrower.png"),
	"throwing_knives": preload("res://assets/weapons/guns/throwing_knives.png"),
}
const DEFAULT_TYPE := "smg"
## The files were recorded at very different levels, so each volume is set to
## make every gun about as loud over its first 150 ms. Redo it when a file
## changes.
const SHOT_SOUNDS := {
	"assault_rifle": [preload("res://assets/weapons/guns/assault_rifle.wav"), 0.47],
	"flamethrower": [preload("res://assets/weapons/guns/flamethrower.wav"), 0.2],
	"arcane_staff": [preload("res://assets/weapons/guns/arcane_staff.wav"), 0.18],
	"minigun": [preload("res://assets/weapons/guns/minigun.wav"), 0.58],
	"pistol": [preload("res://assets/weapons/guns/pistol.wav"), 0.58],
	"revolver": [preload("res://assets/weapons/guns/revolver.wav"), 0.71],
	"rivet_gun": [preload("res://assets/weapons/guns/rivet_gun.wav"), 0.69],
	"shotgun": [preload("res://assets/weapons/guns/shotgun.wav"), 0.34],
	"smg": [preload("res://assets/weapons/guns/smg.wav"), 0.31],
	"sniper_rifle": [preload("res://assets/weapons/guns/sniper.wav"), 0.39],
	"marksman_rifle": [preload("res://assets/weapons/guns/revolver.wav"), 0.6],
	"double_barrel": [preload("res://assets/weapons/guns/shotgun.wav"), 0.42],
	"fire_staff": [preload("res://assets/weapons/guns/arcane_staff.wav"), 0.18],
	"redline_minigun": [preload("res://assets/weapons/guns/minigun.wav"), 0.58],
	"echo_staff": [preload("res://assets/weapons/guns/arcane_staff.wav"), 0.18],
	"napalm_thrower": [preload("res://assets/weapons/guns/flamethrower.wav"), 0.2],
	"crossbow": [preload("res://assets/weapons/guns/crossbow.wav"), 0.14],
	"throwing_knives": [preload("res://assets/weapons/guns/throwing_knives.wav"), 0.1],
}
const SOUND_POLYPHONY := 4
## LOOP_HOLD is longer than any looping gun's wait between shots, and than a
## team-mate's shots take to arrive in a Squads game.
const LOOP_HOLD := 0.3
const LOOP_FADE := 0.12
const BACK := -3.0
const SHOULDER := Vector2(0, -2)
const MUZZLE_DISTANCE := 17.0
const UPRIGHT_LEFT := 4.0
const UPRIGHT_FOOT := 16.0
const UPRIGHT_TIP := Vector2(5, 4.5)
const UPRIGHT_MUZZLE_OUT := 2.0
const AIM_MARK_IN := 6.0
const AIM_MARK_OUT := 9.5
const AIM_MARK_HALF := 2.5
const AIM_MARK_FILL := Color(Color8(168, 244, 255), 0.5)


var _sound := AudioStreamPlayer.new()
var _sound_type := ""
var _loop := false
var _loop_left := -1.0
var _fade := 0.0
## The same left/right split as the character art.
var _upright := false
var _left := false
var _staff_left := UPRIGHT_LEFT
var _aim := 0.0


func _init() -> void:
	_sound.max_polyphony = SOUND_POLYPHONY
	_sound.bus = Global.SFX_BUS
	add_child(_sound)
	set_process(false)
	centered = false
	position = SHOULDER
	show_gun(DEFAULT_TYPE)
	aim(0.0)


func show_gun(type_id: String) -> void:
	texture = TEXTURES.get(type_id, TEXTURES[DEFAULT_TYPE])
	_upright = upright(type_id)
	if _upright:
		rotation = 0.0
	_place()
	queue_redraw()
	if type_id != _sound_type:
		# Only on a change: a new stream cuts off shots still ringing.
		_sound_type = type_id
		_loop = loops(type_id)
		_sound.stop()
		_loop_left = -1.0
		_sound.stream = looped(shot_sound(type_id)) if _loop else shot_sound(type_id)
		_sound.max_polyphony = 1 if _loop else SOUND_POLYPHONY
		_sound.volume_linear = shot_volume(type_id)
		set_process(_loop)


func show_gun_id(gun_id: String) -> void:
	show_gun(Guns.get_gun(gun_id).get("type", DEFAULT_TYPE))


static func shot_sound(type_id: String) -> AudioStream:
	return SHOT_SOUNDS[_type_with_sound(type_id)][0]


static func shot_volume(type_id: String) -> float:
	return float(SHOT_SOUNDS[_type_with_sound(type_id)][1])


static func _type_with_sound(type_id: String) -> String:
	return type_id if SHOT_SOUNDS.has(type_id) else DEFAULT_TYPE


static func loops(type_id: String) -> bool:
	return bool(_type(type_id).get("loop_sound", false))


static func upright(type_id: String) -> bool:
	return bool(_type(type_id).get("upright", false))


static func _type(type_id: String) -> Dictionary:
	for type: Dictionary in Guns.TYPES:
		if type["id"] == type_id:
			return type
	return {}


## Whatever its import says, so a replaced file loops without touching its import
## settings.
static func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		return wav
	if stream is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = stream.duplicate()
		ogg.loop = true
		return ogg
	return stream


func play_shot() -> void:
	if not _loop:
		_sound.play()
		return
	if _loop_left < 0.0 or not _sound.playing:
		_sound.play()
	_loop_left = LOOP_HOLD
	_fade = 0.0
	_sound.volume_linear = shot_volume(_sound_type)


func _process(delta: float) -> void:
	if not _loop or _loop_left < 0.0:
		return
	_loop_left -= delta
	if _loop_left > 0.0:
		return
	_fade += delta / LOOP_FADE
	if _fade >= 1.0:
		_sound.stop()
		_loop_left = -1.0
		_fade = 0.0
		_sound.volume_linear = shot_volume(_sound_type)
	else:
		_sound.volume_linear = shot_volume(_sound_type) * (1.0 - _fade)


func set_dimmed(dimmed: bool) -> void:
	modulate = Color(0.3, 0.3, 0.3) if dimmed else Color.WHITE


func aim(angle: float) -> void:
	# Same left/right split as the character art (player_sprite.gd's face()).
	_left = cos(angle) < -0.01
	rotation = 0.0 if _upright else angle
	if _upright and not is_equal_approx(angle, _aim):
		queue_redraw()
	_aim = angle
	_place()


func muzzle(direction: Vector2) -> Vector2:
	if not _upright:
		return SHOULDER + direction * MUZZLE_DISTANCE
	return _crystal() + direction * UPRIGHT_MUZZLE_OUT


func _crystal() -> Vector2:
	var tip_x := texture.get_width() - UPRIGHT_TIP.x if flip_h else UPRIGHT_TIP.x
	return Vector2(_staff_left + tip_x, UPRIGHT_FOOT - texture.get_height() + UPRIGHT_TIP.y)


func _draw() -> void:
	if not _upright:
		return
	var dir := Vector2.from_angle(_aim)
	var side := dir.orthogonal()
	var centre := _crystal() - SHOULDER
	var point := centre + dir * AIM_MARK_OUT
	var base := centre + dir * AIM_MARK_IN
	var tri := PackedVector2Array([point, base + side * AIM_MARK_HALF, base - side * AIM_MARK_HALF])
	draw_colored_polygon(tri, AIM_MARK_FILL)


## Whole-pixel offsets, so odd sizes don't land on half pixels.
func _place() -> void:
	if not _upright:
		flip_h = false
		flip_v = _left
		offset = Vector2(BACK, -floorf(texture.get_height() / 2.0))
		return
	# Whole pixels, so the art stays crisp as it slides.
	flip_v = false
	flip_h = _left
	var size := texture.get_size()
	var reach := UPRIGHT_LEFT + size.x / 2.0
	_staff_left = roundf(cos(_aim) * reach - size.x / 2.0)
	offset = Vector2(_staff_left, UPRIGHT_FOOT - size.y) - SHOULDER
