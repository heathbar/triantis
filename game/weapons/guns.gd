extends RefCounted

const Rarity := preload("res://game/weapons/rarity.gd")

const TYPES := [
	# Soldier
	{"id": "assault_rifle", "name": "Assault Rifle", "cost": 16,
		"damage": 9, "interval": 0.3, "range": 480, "knockback": 8, "spread": 3},

	# Scavenger
	{"id": "smg", "name": "SMG", "cost": 10,
		"damage": 3, "interval": 0.25, "range": 300, "knockback": 6, "spread": 12},

	# Sniper
	{"id": "sniper_rifle", "name": "Sniper Rifle", "cost": 13,
		"damage": 38, "interval": 1.2, "range": 800, "knockback": 28, "speed": 1120, "size": Vector2(14, 1),
		"overkill": true},
	{"id": "marksman_rifle", "name": "Marksman Rifle", "cost": 13,
		"damage": 16, "interval": 0.8, "range": 560, "knockback": 12, "speed": 1120, "size": Vector2(10, 1),
		"overkill": true},
	{"id": "crossbow", "name": "Crossbow", "cost": 13,
		"damage": 40, "interval": 1.4, "range": 480, "knockback": 90, "speed": 820, "size": Vector2(14, 2),
		"overkill": true, "pin": 1.2, "art": "bolt"},

	# Engineer
	{"id": "rivet_gun", "name": "Rivet Gun", "cost": 10,
		"damage": 10, "interval": 0.6, "range": 480, "knockback": 22, "speed": 680},

	# Breacher
	{"id": "shotgun", "name": "Shotgun", "cost": 14,
		"damage": 5, "interval": 0.9, "range": 160, "knockback": 10, "pellets": 5, "spread": 35,
		"speed": 480, "size": Vector2(4, 2)},
	{"id": "double_barrel", "name": "Double-Barrel", "cost": 14,
		"damage": 5, "interval": 1.8, "range": 160, "knockback": 10, "pellets": 10, "spread": 50,
		"speed": 480, "size": Vector2(4, 2), "recoil": 300},

	# Mage
	{"id": "arcane_staff", "name": "Arcane Staff", "cost": 14,
		"damage": 18, "interval": 1.0, "range": 280, "knockback": 4, "speed": 170,
		"size": Vector2(9, 9), "pierce": true, "burst": 20.0, "burst_mult": 0.75,
		"art": "arcane_orb", "upright": true},
	{"id": "fire_staff", "name": "Fire Staff", "cost": 14,
		"damage": 12, "interval": 1.1, "range": 280, "knockback": 4, "speed": 240,
		"size": Vector2(9, 9), "burst": 28.0, "burst_mult": 1.5, "burst_grows": true,
		"art": "fireball", "upright": true},
	{"id": "echo_staff", "name": "Echo Staff", "cost": 14,
		"damage": 11, "interval": 1.0, "range": 200, "knockback": 4, "speed": 170,
		"size": Vector2(9, 9), "pierce": true, "burst": 20.0, "burst_mult": 0.75, "returns": true,
		"art": "echo_orb", "upright": true},

	# Medic
	{"id": "pistol", "name": "Pistol", "cost": 8,
		"damage": 8, "interval": 0.45, "range": 400, "knockback": 8},

	# Gunner
	{"id": "minigun", "name": "Minigun", "cost": 22,
		"damage": 6, "interval": 0.1, "range": 560, "knockback": 2, "spread": 10, "size": Vector2(5, 2),
		"recoil": 50, "overheat": 3.0, "lockout": 2.0},
	{"id": "redline_minigun", "name": "Redline Minigun", "cost": 22, "like": "minigun",
		"damage": 6, "interval": 0.1, "range": 560, "knockback": 2, "spread": 10, "size": Vector2(5, 2),
		"recoil": 50, "overheat": 3.0, "lockout": 3.0, "heat_damage": Vector2(4.0 / 6.0, 7.0 / 6.0)},

	# Tank
	{"id": "flamethrower", "name": "Flamethrower", "cost": 14,
		"damage": 2, "interval": 0.12, "range": 130, "knockback": 0, "speed": 220,
		"size": Vector2(6, 6), "spread": 14, "keep_spread": true,
		"overheat": 4.0, "lockout": 1.8,
		"pierce": true, "burn": {"dps": 0.25, "secs": 2.5, "stacks": 10},
		"art": "flame", "loop_sound": true},
	{"id": "napalm_thrower", "name": "Napalm Thrower", "cost": 14, "like": "flamethrower",
		"damage": 2, "interval": 0.12, "range": 110, "knockback": 0, "speed": 220,
		"size": Vector2(6, 6), "spread": 14, "keep_spread": true,
		"overheat": 3.0, "lockout": 1.8,
		"pierce": true, "burn": {"dps": 0.25, "secs": 2.5, "stacks": 10},
		"scorch": {"secs": 2.0, "stacks": 3}, "art": "flame", "loop_sound": true},

	# Duelist
	{"id": "revolver", "name": "Revolver", "cost": 14,
		"damage": 14, "interval": 0.45, "range": 280, "knockback": 20, "size": Vector2(6, 2)},
	{"id": "throwing_knives", "name": "Throwing Knives", "cost": 14,
		"damage": 6, "interval": 0.5, "range": 180, "knockback": 6, "pellets": 3, "spread": 20,
		"speed": 400, "size": Vector2(9, 3), "stick": 4.0, "art": "knife"},
]

const TIER_SCALING := [
	{"range": 1.0, "spread": 1.0, "upgrade_cost": 1.0},
	{"range": 1.08, "spread": 0.85, "upgrade_cost": 1.4},
	{"range": 1.15, "spread": 0.7, "upgrade_cost": 2.0},
	{"range": 1.25, "spread": 0.55, "upgrade_cost": 2.8},
	{"range": 1.35, "spread": 0.4, "upgrade_cost": 4.0},
]

const DEFAULT_ID := "scrap_pistol"

static var LIST: Array = _build_list()

## Damage is a whole number, so its bonuses are applied before rounding, and each
## damage level adds at least 1 (a 4-damage SMG goes to 5, not 4.4 -> 4).
const LEVEL_BONUSES := [
	{"fire_rate": 0.05},
	{"damage": 0.1},
	{"fire_rate": 0.1},
	{"range": 0.1},
]
static var MAX_LEVEL: int = LEVEL_BONUSES.size()
const TUNE_COST_FRACTION := 0.4
const TUNE_COST_PER_LEVEL := 0.75
## Cheaper than buying it, but not by much.
const PROMOTE_COST_FRACTION := 0.75


static func _build_list() -> Array:
	var list := []
	for type in TYPES:
		for t in Rarity.TIERS.size():
			list.append(_make(type, t))
	return list


static func _make(type: Dictionary, t: int) -> Dictionary:
	var gun := Rarity.make(type, t)
	gun["base_cost"] = type["cost"]
	gun["range"] = roundi(type["range"] * TIER_SCALING[t]["range"])
	if type.has("spread") and int(type.get("pellets", 1)) == 1 and not type.get("keep_spread", false):
		gun["spread"] = type["spread"] * TIER_SCALING[t]["spread"]
	return gun


static func find(id: String) -> Dictionary:
	return Rarity.find_in(LIST, id)


static func is_minigun(gun: Dictionary) -> bool:
	return "minigun" in [gun.get("type", ""), gun.get("like", "")]


static func shot_features(gun: Dictionary) -> Dictionary:
	var out := {}
	for key in ["pierce", "burst", "burst_mult", "burst_grows", "burn", "art", "returns", "pin", "scorch", "stick"]:
		if gun.has(key):
			out[key] = gun[key]
	return out


static func get_gun(id: String) -> Dictionary:
	var gun := find(id)
	return gun if not gun.is_empty() else find(DEFAULT_ID)


static func tier_of(gun: Dictionary) -> Dictionary:
	return Rarity.tier_of(gun)


static func base_dps(gun: Dictionary) -> float:
	return gun["damage"] * int(gun.get("pellets", 1)) / float(gun["interval"])


static func level_mult(stat: String, level: int) -> float:
	var mult := 1.0
	for l in clampi(level, 0, MAX_LEVEL):
		mult += float(LEVEL_BONUSES[l].get(stat, 0.0))
	return mult


static func damage_levels(level: int) -> int:
	var count := 0
	for l in clampi(level, 0, MAX_LEVEL):
		if float(LEVEL_BONUSES[l].get("damage", 0.0)) > 0.0:
			count += 1
	return count


static func upgraded_damage(damage: float, level: int) -> int:
	return maxi(roundi(damage * level_mult("damage", level)), roundi(damage) + damage_levels(level))


static func tune_cost(gun: Dictionary, level: int) -> float:
	return gun.get("base_cost", gun["cost"]) * TIER_SCALING[gun.get("tier", 0)]["upgrade_cost"] \
		* TUNE_COST_FRACTION * (1.0 + TUNE_COST_PER_LEVEL * level)


static func next_tier(gun: Dictionary) -> Dictionary:
	var t: int = gun.get("tier", 0) + 1
	if t >= Rarity.TIERS.size():
		return {}
	return find("%s_%s" % [Rarity.TIERS[t]["id"], gun["type"]])


static func promote_cost(gun: Dictionary) -> float:
	var next := next_tier(gun)
	if next.is_empty():
		return -1.0
	return next["cost"] * PROMOTE_COST_FRACTION


static func display_name(gun: Dictionary, level: int) -> String:
	return gun["name"] if level <= 0 else "%s +%d" % [gun["name"], level]
