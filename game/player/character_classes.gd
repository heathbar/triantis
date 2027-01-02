extends RefCounted
## The gun decides how a class shoots, so classes start with range, ranged damage
## and fire rate at 0; those attributes are for shop items. A raised cap is worth
## about 7% of the stat, a fraction of what a Class Mod gives, so it can't
## unbalance a LAN party: harvesting needs 120 to get there because its curve is
## so much flatter.

const MIN_VALUE := -100
const MAX_VALUE := 100
const LIVES_DEFAULT := 4
const LIVES_MIN := 1
const HALVES_PER_HEART := 2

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
		"raised_cap": {"fire_rate": 105},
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
		"raised_cap": {"harvesting": 120},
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
		"raised_cap": {"fire_rate": 105},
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
		"raised_cap": {"engineering": 105},
		# The wrench is its main weapon, so it gets a little more reach.
		"perks": {"melee_reach_bonus": 6.0},
		"attributes": {
			"lives": 4, "range": 0, "speed": -5, "harvesting": 10,
			"ranged_damage": -20, "fire_rate": 0, "melee_damage": 15, "knockback": 0, "engineering": 25, "armor": 15,
		},
	},
	# The id "brawler" is what saved line-ups have. Low knockback on purpose:
	# pushing enemies away would take them out of Point Blank range.
	"brawler": {
		"gun": "scrap_shotgun",
		"melee": "scrap_spiked_bat",
		"equipment": "riot_shield",
		"name": "Breacher",
		"description": "Point-blank power, short reach",
		"raised_cap": {"ranged_damage": 105},
		"attributes": {
			"lives": 5, "range": 0, "speed": 15, "harvesting": -15,
			"ranged_damage": 0, "fire_rate": 0, "melee_damage": -10, "knockback": 5, "engineering": -25, "armor": 20,
		},
	},
	"mage": {
		"gun": "scrap_arcane_staff",
		"melee": "scrap_staff",
		"equipment": "gravity_well",
		"name": "Mage",
		"description": "Orbs through the crowd, frail",
		"raised_cap": {"fire_rate": 105},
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
		"raised_cap": {"engineering": 105},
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
		"raised_cap": {"ranged_damage": 105},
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
		"raised_cap": {"armor": 105},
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
		"raised_cap": {"melee_damage": 105},
		"perks": {"melee_reach_bonus": 8.0},
		"attributes": {
			"lives": 3, "range": 10, "speed": 20, "harvesting": -20,
			"ranged_damage": -30, "fire_rate": 0, "melee_damage": 35, "knockback": 0, "engineering": -20, "armor": 30,
		},
	},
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


## So a profile's last class or a saved line-up still lands somewhere sensible.
const REPLACED := {"scout": "mage"}
## Old high scores keep the class they were played with.
const RETIRED_NAMES := {"scout": "Scout"}


static func get_class_data(class_id: String) -> Dictionary:
	return CLASSES.get(REPLACED.get(class_id, class_id), CLASSES["soldier"])


static func class_name_of(class_id: String) -> String:
	if RETIRED_NAMES.has(class_id):
		return RETIRED_NAMES[class_id]
	return str(CLASSES.get(class_id, {}).get("name", "?"))


static func starting_attributes(class_id: String) -> Dictionary:
	var source: Dictionary = get_class_data(class_id)["attributes"]
	var result := {}
	for attr in ATTRIBUTES:
		var id: String = attr["id"]
		result[id] = clamp_attribute(id, int(source.get(id, default_value(id))))
	return result


static func perk(class_id: String, id: String, default: float) -> float:
	return float(get_class_data(class_id).get("perks", {}).get(id, default))


static func starting_gun(class_id: String) -> String:
	return get_class_data(class_id).get("gun", "")


static func starting_melee(class_id: String) -> String:
	return get_class_data(class_id).get("melee", "")


static func starting_equipment(class_id: String) -> String:
	return get_class_data(class_id).get("equipment", "")


static func hearts_text(halves: int) -> String:
	@warning_ignore("integer_division")
	var whole := halves / HALVES_PER_HEART
	return str(whole) if halves % HALVES_PER_HEART == 0 else "%d.5" % whole


static func default_value(id: String) -> int:
	return LIVES_DEFAULT if id == "lives" else 0


static func attribute_name(id: String) -> String:
	for attr: Dictionary in ATTRIBUTES:
		if attr["id"] == id:
			return attr["name"]
	return id


static func raised_caps(class_id: String) -> Dictionary:
	return get_class_data(class_id).get("raised_cap", {})


static func clamp_attribute(id: String, value: int, cap := MAX_VALUE) -> int:
	if id == "lives":
		return maxi(value, LIVES_MIN)
	return clampi(value, MIN_VALUE, cap)


const STAT_MULT_MIN := 0.2
const STAT_MULT_MAX := 4.0
## Speed and harvesting break the game sooner, so each has its own range.
const SPEED_MULT_MIN := 0.4
const SPEED_MULT_MAX := 3.0
const HARVEST_MULT_MIN := 0.1
const HARVEST_MULT_MAX := 1.5


static func mult_limits(attribute_id: String) -> Vector2:
	match attribute_id:
		"speed":
			return Vector2(SPEED_MULT_MIN, SPEED_MULT_MAX)
		"harvesting":
			return Vector2(HARVEST_MULT_MIN, HARVEST_MULT_MAX)
	return Vector2(STAT_MULT_MIN, STAT_MULT_MAX)


## Past +100 (the Tank's raised cap, and boosts) the line has to flatten: carried
## on as steep as it is, 5 more armor would mean 22% fewer hits taken, and 22 more
## none at all. However many boosts add up, one hit in ten still gets through.
const BLOCK_CHANCE_POINTS := [
	Vector2(-100, 0.0), Vector2(-50, 0.025), Vector2(0, 0.05),
	Vector2(50, 0.35), Vector2(100, 0.8), Vector2(105, 0.815), Vector2(150, 0.9),
]
const BLOCK_CHANCE_AVERAGE := 0.05


static func block_chance(armor: int) -> float:
	var a := maxf(armor, MIN_VALUE)
	for i in range(1, BLOCK_CHANCE_POINTS.size()):
		var lo: Vector2 = BLOCK_CHANCE_POINTS[i - 1]
		var hi: Vector2 = BLOCK_CHANCE_POINTS[i]
		if a <= hi.x:
			return lerpf(lo.y, hi.y, (a - lo.x) / (hi.x - lo.x))
	return BLOCK_CHANCE_POINTS[-1].y


const EXTRA_DAMAGE_CHANCE_AT_5 := 0.05
const EXTRA_DAMAGE_CHANCE_AT_100 := 0.8


static func extra_damage_chance(armor: int) -> float:
	var a := clampi(armor, MIN_VALUE, MAX_VALUE)
	if a >= 0:
		return 0.0
	if a >= -5:
		return EXTRA_DAMAGE_CHANCE_AT_5 * -a / 5.0
	return lerpf(EXTRA_DAMAGE_CHANCE_AT_5, EXTRA_DAMAGE_CHANCE_AT_100, (-a - 5) / 95.0)


## Exponential on each side of 0, so equal steps feel like equal changes.
## It carries on past +100 and -100, for boosts on top of a stat at its cap.
static func stat_multiplier(value: int, attribute_id: String = "") -> float:
	var limits := mult_limits(attribute_id)
	var t := value / 100.0
	var end := limits.y if t >= 0.0 else limits.x
	return pow(end, absf(t))
