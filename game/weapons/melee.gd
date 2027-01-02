extends RefCounted

const Rarity := preload("res://game/weapons/rarity.gd")

const TYPES := [
	{"id": "knife", "name": "Knife", "cost": 6,
		"damage": 8, "interval": 0.4, "range": 14, "arc": 70, "knockback": 40},
	{"id": "staff", "name": "Staff", "cost": 8,
		"damage": 6, "interval": 0.55, "range": 22, "arc": 110, "knockback": 60, "hides_gun": true},
	{"id": "wrench", "name": "Wrench", "cost": 8,
		"damage": 16, "interval": 0.6, "range": 17, "arc": 120, "knockback": 45},
	{"id": "machete", "name": "Machete", "cost": 10,
		"damage": 12, "interval": 0.5, "range": 22, "arc": 110, "knockback": 35},
	{"id": "spiked_bat", "name": "Spiked Bat", "cost": 12,
		"damage": 20, "interval": 0.6, "range": 24, "arc": 130, "knockback": 60},
	{"id": "katana", "name": "Katana", "cost": 16,
		"damage": 18, "interval": 0.6, "range": 28, "arc": 120, "knockback": 35},
	{"id": "sledgehammer", "name": "Sledgehammer", "cost": 18,
		"damage": 38, "interval": 1.3, "range": 26, "arc": 150, "knockback": 60},
	{"id": "rapier", "name": "Rapier", "cost": 16, "thrust": true,
		"damage": 25, "interval": 0.6, "range": 42, "arc": 35, "knockback": 35},
	{"id": "pickaxe", "name": "Pickaxe", "cost": 10,
		"damage": 24, "interval": 0.9, "range": 20, "arc": 60, "knockback": 35},
	{"id": "bonesaw", "name": "Bonesaw", "cost": 6,
		"damage": 12, "interval": 0.4, "range": 16, "arc": 80, "knockback": 30},
	{"id": "ball_and_chain", "name": "Ball and Chain", "cost": 18, "inner_damage": 0.5,
		"damage": 38, "interval": 1.3, "range": 44, "arc": 110, "knockback": 60},
]


const TIER_SCALING := [
	{"range": 1.0, "arc": 1.0, "upgrade_cost": 1.0},
	{"range": 1.1, "arc": 1.1, "upgrade_cost": 1.4},
	{"range": 1.2, "arc": 1.2, "upgrade_cost": 2.0},
	{"range": 1.4, "arc": 1.4, "upgrade_cost": 2.8},
	{"range": 2.0, "arc": 1.6, "upgrade_cost": 4.0},
]

const DEFAULT_ID := "scrap_knife"

static var LIST: Array = _build_list()

## Damage bonuses are applied before rounding, and each damage level adds at
## least 1, or rounding could eat it.
const LEVEL_BONUSES := [
	{"fire_rate": 0.05},
	{"damage": 0.1},
	{"fire_rate": 0.1},
	{"range": 0.30},
]
static var MAX_LEVEL: int = LEVEL_BONUSES.size()
const TUNE_COST_FRACTION := 0.4
const TUNE_COST_PER_LEVEL := 0.75
const PROMOTE_COST_FRACTION := 0.75


static func _build_list() -> Array:
	var list := []
	for type in TYPES:
		for t in Rarity.TIERS.size():
			var weapon := Rarity.make(type, t)
			weapon["base_cost"] = type["cost"]
			weapon["range"] = type["range"] * TIER_SCALING[t]["range"]
			weapon["arc"] = roundi(type["arc"] * TIER_SCALING[t]["arc"])
			list.append(weapon)
	return list


static func find(id: String) -> Dictionary:
	return Rarity.find_in(LIST, id)


static func get_weapon(id: String) -> Dictionary:
	var weapon := find(id)
	return weapon if not weapon.is_empty() else find(DEFAULT_ID)


static func tier_of(weapon: Dictionary) -> Dictionary:
	return Rarity.tier_of(weapon)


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


static func tune_cost(weapon: Dictionary, level: int) -> float:
	return weapon.get("base_cost", weapon["cost"]) * TIER_SCALING[weapon.get("tier", 0)]["upgrade_cost"] \
		* TUNE_COST_FRACTION * (1.0 + TUNE_COST_PER_LEVEL * level)


static func next_tier(weapon: Dictionary) -> Dictionary:
	var t: int = weapon.get("tier", 0) + 1
	if t >= Rarity.TIERS.size():
		return {}
	return find("%s_%s" % [Rarity.TIERS[t]["id"], weapon["type"]])


static func promote_cost(weapon: Dictionary) -> float:
	var next := next_tier(weapon)
	if next.is_empty():
		return -1.0
	return next["cost"] * PROMOTE_COST_FRACTION


static func display_name(weapon: Dictionary, level: int) -> String:
	return weapon["name"] if level <= 0 else "%s +%d" % [weapon["name"], level]
