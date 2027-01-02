extends VBoxContainer
# The primary weapon is the one their class leans on: the one its Class Mods are
# for.

const ClassMod := preload("res://game/class_mods/class_mod.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Guns := preload("res://game/weapons/guns.gd")
const Melee := preload("res://game/weapons/melee.gd")
const MeleeSwing := preload("res://game/weapons/melee_swing.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")

# So pictures can be a whole number of screen pixels a texel.
const SCREEN_PIXEL := 1864.0 / 1080.0
# The Mage's staff, the tallest primary weapon.
const TALLEST := 34.0
const NAME_COLOR := Color(1.0, 0.85, 0.5)

var _picture := TextureRect.new()
var _primary := _label()
var _secondary := _label()
var _equipment := _label()
var _scale := 1.0


func _init(pixels: int) -> void:
	_scale = pixels * SCREEN_PIXEL
	add_theme_constant_override("separation", 0)
	# Not a container: a long gun would push the card wider.
	var spot := Control.new()
	spot.custom_minimum_size.y = TALLEST * _scale
	add_child(spot)
	_picture.set_anchors_preset(Control.PRESET_CENTER)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spot.add_child(_picture)
	for label: Label in [_primary, _secondary, _equipment]:
		add_child(label)


func show_loadout(class_id: String, loadout: Dictionary) -> void:
	var gun_type := type_of(Guns.get_gun(loadout["gun"]), Guns.TYPES)
	var melee_type := type_of(Melee.get_weapon(loadout["melee"]), Melee.TYPES)
	var melee_first := leans_on_melee(class_id)
	_picture.texture = melee_picture(melee_type["id"], gun_type["id"]) if melee_first else gun_picture(gun_type["id"])
	var half := _picture.texture.get_size() * _scale / 2.0
	_picture.offset_left = -half.x
	_picture.offset_right = half.x
	_picture.offset_top = -half.y
	_picture.offset_bottom = half.y
	_primary.text = "Primary: %s" % (melee_type if melee_first else gun_type)["name"]
	_secondary.text = "Secondary: %s" % (gun_type if melee_first else melee_type)["name"]
	_equipment.text = "Equipment: %s" % Equipment.find(loadout["equipment"]).get("name", "None")


static func leans_on_melee(class_id: String) -> bool:
	return ClassMod.TREES.get(class_id, {}).get("main", "gun") == "melee"


static func type_of(weapon: Dictionary, types: Array) -> Dictionary:
	for type: Dictionary in types:
		if type["id"] == weapon["type"]:
			return type
	return types[0]


static func gun_picture(gun_type: String) -> Texture2D:
	return PlayerGun.TEXTURES.get(gun_type, PlayerGun.TEXTURES[PlayerGun.DEFAULT_TYPE])


# The Mage swings the staff they shoot with, whichever that is.
static func melee_picture(melee_type: String, gun_type := "") -> Texture2D:
	if MeleeSwing.hides_gun(melee_type) and ResourceLoader.exists(MeleeSwing.TEXTURE_PATH % gun_type):
		return MeleeSwing.texture_for(gun_type)
	return MeleeSwing.texture_for(melee_type)


static func _label() -> Label:
	var label := UiFonts.label("", Color.WHITE, 32, -1, UiFonts.BOLD)
	label.modulate = NAME_COLOR
	label.add_theme_constant_override("outline_size", 6)
	return label
