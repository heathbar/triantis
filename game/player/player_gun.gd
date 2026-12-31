extends Sprite2D
## The player's gun, drawn over the character art and pointing along the aim.
## Flipped when aiming left so it's never upside down. Used by the player
## scene (game/player/player.tscn) and remote squad players
## (game/net/remote_player.gd).
##
## Each gun type (game/weapons/guns.gd TYPES) has its own image in
## assets/weapons/guns/, drawn at its own pixel size (no scaling), facing
## right with the grip at the left end.
##
## An "upright" gun (the Mage's Arcane Staff) is instead held standing up in
## the front hand like a staff: it never turns, only slides across the body
## with the aim's left-right part (beside the front hand aiming straight
## left or right, in front of the body aiming straight up or down), and its
## shots come out of its top (muzzle()). Its
## image is drawn standing, the tip at the top (see the UPRIGHT_ numbers).
## Since it never turns, a small triangle circles its crystal, pointing
## along the aim (_draw()).

const Guns := preload("res://game/weapons/guns.gd")

## Gun type id -> its image (some file names differ from the type id).
## Every type in Guns.TYPES should be here; any missing uses DEFAULT_TYPE's.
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
}
const DEFAULT_TYPE := "smg"
## Gun type id -> [its firing sound, its volume]. Every type in Guns.TYPES
## should be here (data_check.gd says if one isn't; it'd sound like a
## DEFAULT_TYPE). The volume is a fraction of the Effects volume, set so every
## gun is about as loud on its first 150 ms as the old shared gunshot at 0.2
## was (the files were recorded at very different levels), then nudged: big
## guns a bit louder, the fast ones a bit quieter; then all cut 20%
## (2026-12-08: they felt a little loud). Redo it when a file changes (last
## 2026-12-08). The other guns' files are synthesized by
## sound-design/gun_sfx.py (2026-12-20), each levelled to the file it
## replaced, so these volumes held; smg and sniper went up to make up for
## files it had to make quieter. flamethrower.wav, arcane_staff.wav (and the orb's pop,
## mod_art.gd ANIM_SOUNDS) are placeholders (2026-12-18) until the user's own
## files replace them; the Flamethrower's loops (Guns "loop_sound").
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
}
## Overlapping shot sounds allowed at once (fast guns cut off the oldest).
const SOUND_POLYPHONY := 4
## Guns whose sound loops (Guns "loop_sound"): it keeps going while shots
## keep coming, and fades out over LOOP_FADE once none has for LOOP_HOLD
## seconds (longer than any such gun's wait between shots, and than a
## team-mate's shots take to arrive in a Squads game).
const LOOP_HOLD := 0.3
const LOOP_FADE := 0.12
## How far along the aim the gun's back end (the grip) sits from the
## shoulder. Longer guns reach further out; shots still appear MUZZLE_DISTANCE
## from the shoulder (muzzle()).
const BACK := -3.0
## Where the gun pivots, relative to the player's centre (the middle of the
## character art): chest height.
const SHOULDER := Vector2(0, -2)
## How far along the aim from SHOULDER shots appear (out of the barrel).
const MUZZLE_DISTANCE := 17.0
## An upright gun aimed straight right (mirrored aimed left), relative to
## the player's centre: its image's left edge is UPRIGHT_LEFT px right of it
## (the shaft just outside the front hand) and its bottom edge UPRIGHT_FOOT
## px below (on the ground, by the feet). Between, its middle sits at that
## spot's x times the aim's cosine: centred on the body aiming up or down.
const UPRIGHT_LEFT := 4.0
const UPRIGHT_FOOT := 16.0
## Where an upright gun's shots come from, in its image (from the top-left
## corner): the Arcane Staff's crystal. Shots appear UPRIGHT_MUZZLE_OUT px
## from there along the aim, so they leave its side toward where it aims.
const UPRIGHT_TIP := Vector2(5, 4.5)
const UPRIGHT_MUZZLE_OUT := 2.0
## The aim triangle round an upright gun's crystal (UPRIGHT_TIP): its base
## AIM_MARK_IN px out from the crystal's centre (just clear of its 4 px
## radius), its point AIM_MARK_OUT px out, AIM_MARK_HALF px either side of
## the aim at the base. Crystal-bright, half see-through, no outline.
const AIM_MARK_IN := 6.0
const AIM_MARK_OUT := 9.5
const AIM_MARK_HALF := 2.5
const AIM_MARK_FILL := Color(Color8(168, 244, 255), 0.5)


var _sound := AudioStreamPlayer.new()
## The gun type whose sound _sound has.
var _sound_type := ""
## A looping gun: seconds of quiet before its sound fades (-1: not playing),
## and the fade's progress.
var _loop := false
var _loop_left := -1.0
var _fade := 0.0
## The gun shown is held upright (Guns "upright"), and the player faces
## left (the same split as the character art).
var _upright := false
var _left := false
## An upright gun's image's left edge, from the player's centre (_place()).
var _staff_left := UPRIGHT_LEFT
## The aim (radians), for an upright gun's aim triangle.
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


## Shows gun type `type_id` (a TYPES id, e.g. "shotgun").
func show_gun(type_id: String) -> void:
	texture = TEXTURES.get(type_id, TEXTURES[DEFAULT_TYPE])
	_upright = upright(type_id)
	if _upright:
		rotation = 0.0
	_place()
	queue_redraw()
	if type_id != _sound_type:
		# (Only on a change: a new stream cuts off shots still ringing.)
		_sound_type = type_id
		_loop = loops(type_id)
		_sound.stop()
		_loop_left = -1.0
		_sound.stream = looped(shot_sound(type_id)) if _loop else shot_sound(type_id)
		_sound.max_polyphony = 1 if _loop else SOUND_POLYPHONY
		_sound.volume_linear = shot_volume(type_id)
		set_process(_loop)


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


## True if gun type `type_id`'s sound loops while it fires (Guns "loop_sound").
static func loops(type_id: String) -> bool:
	return bool(_type(type_id).get("loop_sound", false))


## True if gun type `type_id` is held upright like a staff (Guns "upright").
static func upright(type_id: String) -> bool:
	return bool(_type(type_id).get("upright", false))


## Gun type `type_id`'s Guns.TYPES entry, or {}.
static func _type(type_id: String) -> Dictionary:
	for type: Dictionary in Guns.TYPES:
		if type["id"] == type_id:
			return type
	return {}


## A copy of `stream` set to loop the whole file (whatever its import says,
## so a replaced file loops without touching its import settings).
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


## Plays the firing sound (once per trigger pull, however many pellets the
## gun fires). A looping gun's sound starts, or keeps going.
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
	# No shots for a while: fade out, then stop.
	_fade += delta / LOOP_FADE
	if _fade >= 1.0:
		_sound.stop()
		_loop_left = -1.0
		_fade = 0.0
		_sound.volume_linear = shot_volume(_sound_type)
	else:
		_sound.volume_linear = shot_volume(_sound_type) * (1.0 - _fade)


## Darkens the gun to match a knocked-out player's dimmed art.
func set_dimmed(dimmed: bool) -> void:
	modulate = Color(0.3, 0.3, 0.3) if dimmed else Color.WHITE


## Points the gun along `angle` (radians, like the player square's rotation);
## an upright gun just slides across the body (see UPRIGHT_LEFT).
func aim(angle: float) -> void:
	# Same left/right split as the character art (player_sprite.gd's face()).
	_left = cos(angle) < -0.01
	rotation = 0.0 if _upright else angle
	if _upright and not is_equal_approx(angle, _aim):
		queue_redraw()
	_aim = angle
	_place()


## Where shots along `direction` (a unit vector) appear, relative to the
## player's centre: out of the barrel, or out of an upright gun's top.
func muzzle(direction: Vector2) -> Vector2:
	if not _upright:
		return SHOULDER + direction * MUZZLE_DISTANCE
	return _crystal() + direction * UPRIGHT_MUZZLE_OUT


## An upright gun's crystal (UPRIGHT_TIP), relative to the player's centre.
func _crystal() -> Vector2:
	var tip_x := texture.get_width() - UPRIGHT_TIP.x if flip_h else UPRIGHT_TIP.x
	return Vector2(_staff_left + tip_x, UPRIGHT_FOOT - texture.get_height() + UPRIGHT_TIP.y)


## An upright gun's aim triangle, circling its crystal on the aim's side.
## (Drawn over the image, in this node's unrotated space, so flip_h doesn't
## touch it.)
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


## Lays the image out for the gun shown and the way the player faces.
## Uncentred, at whole-pixel offsets, so odd sizes don't land on half pixels.
func _place() -> void:
	if not _upright:
		flip_h = false
		flip_v = _left  # never upside down
		offset = Vector2(BACK, -floorf(texture.get_height() / 2.0))
		return
	# Standing in the front hand, sliding across the body as the aim swings
	# from one side to the other (mirrored facing left). Whole pixels, so the
	# art stays crisp as it slides. (Offsets are from SHOULDER, where this
	# node sits.)
	flip_v = false
	flip_h = _left
	var size := texture.get_size()
	var reach := UPRIGHT_LEFT + size.x / 2.0
	_staff_left = roundf(cos(_aim) * reach - size.x / 2.0)
	offset = Vector2(_staff_left, UPRIGHT_FOOT - size.y) - SHOULDER
