extends Sprite2D
## The player's gun, drawn over the character art and pointing along the aim.
## Flipped when aiming left so it's never upside down. Used by the player
## scene (scenenodethings/player.tscn) and remote squad players
## (scripts/net/remote_player.gd).
##
## Each gun type (scripts/guns.gd TYPES) has its own image in
## assets/weapons/guns/, drawn at its own pixel size (no scaling), facing
## right with the grip at the left end.

const Guns := preload("res://scripts/guns.gd")

## Gun type id -> its image (some file names differ from the type id).
## Every type in Guns.TYPES should be here; any missing uses DEFAULT_TYPE's.
const TEXTURES := {
	"pistol": preload("res://assets/weapons/guns/pistol.png"),
	"smg": preload("res://assets/weapons/guns/smg.png"),
	"rivet_gun": preload("res://assets/weapons/guns/rivet.png"),
	"revolver": preload("res://assets/weapons/guns/revolver.png"),
	"shotgun": preload("res://assets/weapons/guns/shotgun.png"),
	"hand_cannon": preload("res://assets/weapons/guns/hand_cannon.png"),
	"assault_rifle": preload("res://assets/weapons/guns/assault_rifle.png"),
	"sniper_rifle": preload("res://assets/weapons/guns/sniper.png"),
	"minigun": preload("res://assets/weapons/guns/minigun.png"),
}
const DEFAULT_TYPE := "smg"
## Gun type id -> [its firing sound, its volume]. Every type in Guns.TYPES
## should be here (data_check.gd says if one isn't; it'd sound like a
## DEFAULT_TYPE). The volume is a fraction of the Effects volume, set so every
## gun is about as loud on its first 150 ms as the old shared gunshot at 0.2
## was (the files were recorded at very different levels), then nudged: big
## guns a bit louder, the fast ones a bit quieter; then all cut 20%
## (2026-12-08: they felt a little loud). Redo it when a file changes (last
## 2026-12-08).
const SHOT_SOUNDS := {
	"assault_rifle": [preload("res://assets/weapons/guns/assault_rifle.wav"), 0.47],
	"hand_cannon": [preload("res://assets/weapons/guns/hand_cannon.wav"), 0.51],
	"minigun": [preload("res://assets/weapons/guns/minigun.wav"), 0.58],
	"pistol": [preload("res://assets/weapons/guns/pistol.wav"), 0.58],
	"revolver": [preload("res://assets/weapons/guns/revolver.wav"), 0.71],
	"rivet_gun": [preload("res://assets/weapons/guns/rivet_gun.wav"), 0.69],
	"shotgun": [preload("res://assets/weapons/guns/shotgun.wav"), 0.34],
	"smg": [preload("res://assets/weapons/guns/smg.wav"), 0.16],
	"sniper_rifle": [preload("res://assets/weapons/guns/sniper.wav"), 0.35],
}
## Overlapping shot sounds allowed at once (fast guns cut off the oldest).
const SOUND_POLYPHONY := 4
## How far along the aim the gun's back end (the grip) sits from the
## shoulder. Longer guns reach further out; shots still appear at
## character_body.gd's MUZZLE_DISTANCE from the shoulder (muzzle_position()).
const BACK := -3.0
## Where the gun pivots, relative to the player's centre (the middle of the
## character art): chest height.
const SHOULDER := Vector2(0, -2)


var _sound := AudioStreamPlayer.new()
## The gun type whose sound _sound has.
var _sound_type := ""


func _init() -> void:
	_sound.max_polyphony = SOUND_POLYPHONY
	_sound.bus = Global.SFX_BUS
	add_child(_sound)
	centered = false
	position = SHOULDER
	show_gun(DEFAULT_TYPE)
	aim(0.0)


## Shows gun type `type_id` (a TYPES id, e.g. "shotgun").
func show_gun(type_id: String) -> void:
	texture = TEXTURES.get(type_id, TEXTURES[DEFAULT_TYPE])
	# Uncentred, at a whole-pixel offset, so odd heights don't land on half
	# pixels.
	offset = Vector2(BACK, -floorf(texture.get_height() / 2.0))
	if type_id != _sound_type:
		# (Only on a change: a new stream cuts off shots still ringing.)
		_sound_type = type_id
		_sound.stream = shot_sound(type_id)
		_sound.volume_linear = shot_volume(type_id)


## Shows the gun with id `gun_id` (any tier, e.g. "scrap_pistol").
func show_gun_id(gun_id: String) -> void:
	show_gun(Guns.get_gun(gun_id).get("type", DEFAULT_TYPE))


## Gun type `type_id`'s firing sound (SHOT_SOUNDS; turrets use it too).
static func shot_sound(type_id: String) -> AudioStream:
	return SHOT_SOUNDS[_type_with_sound(type_id)][0]


## How loud gun type `type_id`'s shots play (a fraction of the Effects volume).
static func shot_volume(type_id: String) -> float:
	return float(SHOT_SOUNDS[_type_with_sound(type_id)][1])


## `type_id`, or DEFAULT_TYPE if it has no sound of its own.
static func _type_with_sound(type_id: String) -> String:
	return type_id if SHOT_SOUNDS.has(type_id) else DEFAULT_TYPE


## Plays the firing sound (once per trigger pull, however many pellets the
## gun fires).
func play_shot() -> void:
	_sound.play()


## Darkens the gun to match a knocked-out player's dimmed art.
func set_dimmed(dimmed: bool) -> void:
	modulate = Color(0.3, 0.3, 0.3) if dimmed else Color.WHITE


## Points the gun along `angle` (radians, like the player square's rotation).
func aim(angle: float) -> void:
	rotation = angle
	# Same left/right split as the character art (player_sprite.gd's face()).
	flip_v = cos(angle) < -0.01
