extends RefCounted
## Character classes and the attributes they start with.
##
## Lives is a plain count of whole hearts (4 = average, never below LIVES_MIN,
## no upper limit). In play each heart is HALVES_PER_HEART half hearts, the
## unit damage and healing use (Player.health). Every other attribute is on a -100 .. +100 scale
## (0 = average). Each selectable
## colour in Global.CHARACTERS names one of the classes below by its id.
## Players keep their own copy of the numbers (Player.attributes), so
## gameplay can change them later with Player.change_attribute().
##
## How each attribute affects play is decided in
## Player._recalculate_stats() (game/player/player.gd).
##
## "gun" is the gun the class starts with (game/weapons/guns.gd), by full id
## including its rarity tier ("scrap_smg"). The gun decides
## how the class shoots, so classes start with range, ranged damage and fire
## rate at 0; those attributes are for shop items to scale whatever gun the
## player is holding.
##
## "melee" is the melee weapon the class starts with (game/weapons/melee.gd), by
## full id including its rarity tier ("scrap_knife"). The
## melee damage attribute scales it, so that one does vary by class.
##
## "equipment" (optional) is the equipment the class starts with
## (game/equipment/equipment.gd), by id ("turret"). Most classes start without.
##
## "perks" (optional) are class rules that aren't attributes, kept for the
## whole run whatever the player buys (see perk()):
##   hit_cooldown         seconds the player can't be hurt after a hit or a
##                        blocked hit (default Player.HIT_COOLDOWN)
##   melee_interval_mult  x seconds between melee swings, any melee weapon
##   melee_reach_bonus    + pixels of melee reach, any melee weapon

const MIN_VALUE := -100
const MAX_VALUE := 100
## Lives is counted in hearts rather than on the -100 .. +100 scale.
const LIVES_DEFAULT := 4
const LIVES_MIN := 1
## Health is tracked in half hearts: a plain enemy hit takes one.
const HALVES_PER_HEART := 2

## Display order and labels. "id" is the key used in every attributes dict.
## "hearts" marks lives, which is a heart count instead of -100 .. +100.
const ATTRIBUTES := [
	{"id": "lives", "name": "Hearts", "hearts": true},
	{"id": "armor", "name": "Armor"},
	{"id": "speed", "name": "Speed"},
	{"id": "fire_rate", "name": "Fire Rate"},
	{"id": "range", "name": "Range"},
	{"id": "ranged_damage", "name": "Ranged Dmg"},
	{"id": "melee_damage", "name": "Melee Dmg"},
	{"id": "knockback", "name": "Knockback"},
	{"id": "harvesting", "name": "Harvesting"},
	{"id": "engineering", "name": "Engineering"},
]

const CLASSES := {
	"soldier": {
		"gun": "scrap_assault_rifle",
		"melee": "scrap_knife",
		"equipment": "decoy",
		"name": "Soldier",
		"description": "Steady all-rounder",
		"attributes": {
			"lives": 4, "range": 0, "speed": 0, "harvesting": 0,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": 10, "knockback": 0, "engineering": -10, "armor": 10,
		},
	},
	"scavenger": {
		"gun": "scrap_smg",
		"melee": "scrap_machete",
		"equipment": "dash_pack",
		"name": "Scavenger",
		"description": "Gathers far more resources",
		"attributes": {
			"lives": 3, "range": 0, "speed": 15, "harvesting": 30,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": -15, "knockback": -10, "engineering": 5, "armor": -20,
		},
	},
	"sniper": {
		"gun": "scrap_sniper_rifle",
		"melee": "scrap_knife",
		"equipment": "drone",
		"name": "Sniper",
		"description": "Long reach, hard hits, fragile",
		"attributes": {
			"lives": 3, "range": 40, "speed": 0, "harvesting": 10,
			"ranged_damage": 30, "fire_rate": -10, "melee_damage": -60, "knockback": 10, "engineering": 0, "armor": -20,
		},
	},
	"engineer": {
		"gun": "scrap_rivet_gun",
		"melee": "scrap_wrench",
		"equipment": "turret",
		"name": "Engineer",
		"description": "Builder and tinkerer",
		# A melee class since 2026-12-15: the wrench is its main weapon (its
		# Class Mods are wrench mods), so a little more reach on it (17 px
		# -> 23 px at Scrap).
		"perks": {"melee_reach_bonus": 6.0},
		"attributes": {
			"lives": 4, "range": 0, "speed": -5, "harvesting": 10,
			"ranged_damage": -20, "fire_rate": 0, "melee_damage": 15, "knockback": 0, "engineering": 25, "armor": 15,
		},
	},
	# The shotgun class (id kept as "brawler" so saved line-ups and the
	# Orange colour still point at it). Low knockback on purpose: pushing
	# enemies away would take them out of Point Blank range.
	"brawler": {
		"gun": "scrap_shotgun",
		"melee": "scrap_spiked_bat",
		"equipment": "riot_shield",
		"name": "Breacher",
		"description": "Point-blank power, short reach",
		"attributes": {
			"lives": 5, "range": 0, "speed": 15, "harvesting": -15,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": -10, "knockback": 5, "engineering": -25, "armor": 20,
		},
	},
	# Replaced the Scout 2026-12-18 (it played too much like the
	# Scavenger). Slow orbs that pierce the crowd, a weak staff swing, and a
	# Gravity Well to bunch enemies up for the orbs. Engineering makes the
	# well reach further.
	"mage": {
		"gun": "scrap_arcane_staff",
		"melee": "scrap_staff",
		"equipment": "gravity_well",
		"name": "Mage",
		"description": "Orbs through the crowd, frail",
		"attributes": {
			"lives": 3, "range": 0, "speed": 5, "harvesting": 10,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": -20, "knockback": 0, "engineering": 10, "armor": -10,
		},
	},
	"medic": {
		"gun": "scrap_pistol",
		"melee": "scrap_knife",
		"equipment": "healing_bubble",
		"name": "Medic",
		"description": "Hard to keep down",
		"attributes": {
			"lives": 3, "range": 0, "speed": 10, "harvesting": 10,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": -35, "knockback": 0, "engineering": 20, "armor": 10,
		},
	},
	"gunner": {
		"gun": "scrap_minigun",
		"melee": "scrap_knife",
		"equipment": "land_mine",
		"name": "Gunner",
		"description": "Raw firepower, little else",
		"attributes": {
			"lives": 3, "range": 0, "speed": -10, "harvesting": -25,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": 0, "knockback": 10, "engineering": -30, "armor": 10,
		},
	},
	"tank": {
		# The Flamethrower burns the crowd without pushing it out of hammer
		# reach.
		"gun": "scrap_flamethrower",
		"melee": "scrap_sledgehammer",
		"equipment": "chain_hook",
		"name": "Tank", 
		"description": "Slow, armoured, many hearts",
		# A brawler that holds the line in a crowd: longer recovery after
		# hits, quicker and wider swings (a Sledgehammer swings every 0.9 s
		# instead of 1.3 s, reaching 32 px instead of 26).
		"perks": {"hit_cooldown": 1.6, "melee_interval_mult": 0.9 / 1.3, "melee_reach_bonus": 6.0},
		"attributes": {
			"lives": 6, "range": -15, "speed": -20, "harvesting": -20,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": 15, "knockback": 20, "engineering": 0, "armor": 40,
		},
	},
	"duelist": {
		"gun": "scrap_revolver",
		"melee": "scrap_katana",
		"equipment": "adrenaline_shot",
		"name": "Duelist",
		"description": "Quick blade, thin skin",
		"perks": {"melee_reach_bonus": 8.0},
		"attributes": {
			"lives": 3, "range": 10, "speed": 20, "harvesting": -20,
			"ranged_damage": -30, "fire_rate": 0, "melee_damage": 35, "knockback": 0, "engineering": -20, "armor": 30,
		},
	},
	# Sandbox class for testing: only offered from the editor (see
	# Global.sandbox_enabled), and its loadout is set by hand on its owngit
	# screen (game/ui/sandbox_editor.gd, Global.custom_loadout). These
	# are just the defaults that screen starts from.
	"custom": {
		"gun": "scrap_pistol",
		"melee": "scrap_knife",
		"name": "Custom",
		"description": "Sandbox: set every stat and item",
		"sandbox": true,
		"attributes": {
			"lives": 4, "range": 0, "speed": 0, "harvesting": 0,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": 0, "knockback": 0, "engineering": 0, "armor": 0,
		},
	},
}


## Classes that were replaced: old id -> the class that took its place, so
## a profile's last class or a saved line-up still lands somewhere sensible.
const REPLACED := {"scout": "mage"}
## Names of classes no longer in the game, for old high scores.
const RETIRED_NAMES := {"scout": "Scout"}


static func get_class_data(class_id: String) -> Dictionary:
	return CLASSES.get(REPLACED.get(class_id, class_id), CLASSES["soldier"])


## The class's name, including classes no longer in the game (old high
## scores keep the class they were played with).
static func class_name_of(class_id: String) -> String:
	if RETIRED_NAMES.has(class_id):
		return RETIRED_NAMES[class_id]
	return str(CLASSES.get(class_id, {}).get("name", "?"))


## A fresh, clamped copy of a class's starting attributes (missing ones
## get their default).
static func starting_attributes(class_id: String) -> Dictionary:
	var source: Dictionary = get_class_data(class_id)["attributes"]
	var result := {}
	for attr in ATTRIBUTES:
		var id: String = attr["id"]
		result[id] = clamp_attribute(id, int(source.get(id, default_value(id))))
	return result


## A class's `perk` (see "perks" above), or `default` if it has none.
static func perk(class_id: String, id: String, default: float) -> float:
	return float(get_class_data(class_id).get("perks", {}).get(id, default))


static func starting_gun(class_id: String) -> String:
	return get_class_data(class_id).get("gun", "")


static func starting_melee(class_id: String) -> String:
	return get_class_data(class_id).get("melee", "")


## "" if the class starts without equipment.
static func starting_equipment(class_id: String) -> String:
	return get_class_data(class_id).get("equipment", "")


## Half hearts as text: 3 -> "1.5", 4 -> "2".
static func hearts_text(halves: int) -> String:
	@warning_ignore("integer_division")
	var whole := halves / HALVES_PER_HEART
	return str(whole) if halves % HALVES_PER_HEART == 0 else "%d.5" % whole


static func default_value(id: String) -> int:
	return LIVES_DEFAULT if id == "lives" else 0


## Keeps a value in its attribute's range: lives >= LIVES_MIN, others -100 .. +100.
static func clamp_attribute(id: String, value: int) -> int:
	if id == "lives":
		return maxi(value, LIVES_MIN)
	return clampi(value, MIN_VALUE, MAX_VALUE)


## Multiplier at -100 and +100 for range, ranged damage, melee damage, fire
## rate and knockback.
const STAT_MULT_MIN := 0.2
const STAT_MULT_MAX := 4.0
## Speed and harvesting break the game sooner, so each has its own range.
const SPEED_MULT_MIN := 0.4
const SPEED_MULT_MAX := 3.0
const HARVEST_MULT_MIN := 0.1
const HARVEST_MULT_MAX := 1.5


## The multipliers at -100 (x) and +100 (y) for an attribute.
static func mult_limits(attribute_id: String) -> Vector2:
	match attribute_id:
		"speed":
			return Vector2(SPEED_MULT_MIN, SPEED_MULT_MAX)
		"harvesting":
			return Vector2(HARVEST_MULT_MIN, HARVEST_MULT_MAX)
	return Vector2(STAT_MULT_MIN, STAT_MULT_MAX)


## Chance (0..1) that armor ignores an enemy hit, straight lines between
## these points (armor -> chance): -100 -> 0%, -50 -> 2.5%, 0 -> 5%,
## +50 -> 37.5%, +100 -> 80%.
const BLOCK_CHANCE_POINTS := [
	Vector2(-100, 0.0), Vector2(-50, 0.025), Vector2(0, 0.05),
	Vector2(50, 0.35), Vector2(100, 0.8),
]
## The chance at 0 armor.
const BLOCK_CHANCE_AVERAGE := 0.05


static func block_chance(armor: int) -> float:
	var a := float(clampi(armor, MIN_VALUE, MAX_VALUE))
	for i in range(1, BLOCK_CHANCE_POINTS.size()):
		var lo: Vector2 = BLOCK_CHANCE_POINTS[i - 1]
		var hi: Vector2 = BLOCK_CHANCE_POINTS[i]
		if a <= hi.x:
			return lerpf(lo.y, hi.y, (a - lo.x) / (hi.x - lo.x))
	return BLOCK_CHANCE_POINTS[-1].y


## Chance (0..1) that an enemy hit takes an extra half heart, for armor in
## the red: 1% a point down to -5 (5%), then a straight line to 80% at -100.
## None at 0 armor or above.
const EXTRA_DAMAGE_CHANCE_AT_5 := 0.05
const EXTRA_DAMAGE_CHANCE_AT_100 := 0.8


static func extra_damage_chance(armor: int) -> float:
	var a := clampi(armor, MIN_VALUE, MAX_VALUE)
	if a >= 0:
		return 0.0
	if a >= -5:
		return EXTRA_DAMAGE_CHANCE_AT_5 * -a / 5.0
	return lerpf(EXTRA_DAMAGE_CHANCE_AT_5, EXTRA_DAMAGE_CHANCE_AT_100, (-a - 5) / 95.0)


## Maps an attribute to a stat multiplier: -100 -> 0.2x, 0 -> 1x, +100 -> 4x
## (speed 0.4x .. 3x, harvesting 0.1x .. 1.5x: see mult_limits()).
## Exponential on each side of 0, so equal steps feel like equal changes:
## e.g. -50 -> ~0.45x, +50 -> 2x.
static func stat_multiplier(value: int, attribute_id: String = "") -> float:
	var limits := mult_limits(attribute_id)
	var t := clampi(value, MIN_VALUE, MAX_VALUE) / 100.0
	var end := limits.y if t >= 0.0 else limits.x
	return pow(end, absf(t))
