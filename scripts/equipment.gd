extends RefCounted

const DEFAULT_DURATION := 12.0

const COOLDOWN_DEFAULT := 24.0
const COOLDOWN_AT_MAX := 8.0
const COOLDOWN_AT_MIN := 40.0
const ENGINEERING_POWER_MIN := 0.5
const ENGINEERING_POWER_MAX := 1.75

const WAVE_SCALING := {"damage": 0.8, "ramp": 0.8, "health": 0.6, "lives": 0.4, "pull": 0.12}
const WAVE_SPEEDUP := {"heal_time": {"weight": 0.26, "floor": 0.5}}

const COLOR := Color(0.3, 0.9, 0.8)

const LIST := [
	{"id": "turret", "name": "Turret", "cost": 40, "duration": 20.0, "pickup": 1.0,
		"blurb": "Shoots the nearest enemy in range",
		"range": 150.0, "interval": 0.6, "damage": 6, "knockback": 4,
		"scales": ["range", "interval"], "scale_rates": {"range": 0.5}},	
	{"id": "healing_bubble", "name": "Healing Bubble", "cost": 40,
		"blurb": "Revives fallen players inside it. Staying in it heals hearts",
		"radius": 110.0, "heal_time": 1.3,
		"scales": ["radius"]},
	{"id": "land_mine", "name": "Land Mine", "cost": 25, "duration": 0.0, "cooldown": 12.0,
		"blurb": "Blows up when an enemy steps on it, hurting all enemies nearby",
		"radius": 90.0, "damage": 40, "knockback": 30,
		"scales": ["radius", "damage"]},
	{"id": "decoy", "name": "Decoy", "cost": 30,
		"blurb": "Stands still and draws nearby enemies to it. Takes 10 hits",
		"lure": 300.0, "lives": 10, "invulnerable": 2.0,
		"scales": []},
	{"id": "spike_trap", "name": "Spike Trap", "cost": 30,
		"blurb": "A square of spikes that slows and keeps hurting enemies on it",
		"size": 140.0, "damage": 4, "tick": 0.5, "slow": 0.5,
		"scales": ["damage"]},
	{"id": "freeze_ray", "name": "Freeze Ray", "cost": 35,
		"duration": 5.0, "cooldown": 40.0,
		"blurb": "A cold beam where you aim. Freezes enemies in place, never players",
		"range": 130.0, "arc": 50.0, "freeze": 1.3,
		"scales": ["range", "freeze"], "scale_rates": {"range": 0.5}},
	{"id": "corrosive_goo", "name": "Corrosive Goo", "cost": 30,
		"blurb": "Eats away at enemies, more the longer they stay in it",
		"radius": 80.0, "damage": 1, "ramp": 1, "tick": 0.5,
		"scales": ["radius"]},
	{"id": "drone", "name": "Drone", "cost": 40, "duration": 20.0,
		"blurb": "Flies alongside you, shooting nearby enemies",
		"range": 160.0, "interval": 0.6, "damage": 4, "knockback": 2,
		"scales": ["range", "interval"]},
	{"id": "cluster_grenade", "name": "Cluster Grenade", "cost": 30, "instant": true,
		"cooldown": 9.0,
		"blurb": "Thrown where you aim. Bursts into smaller blasts",
		"throw": 150.0, "radius": 52.0, "damage": 30, "bomblets": 5, "knockback": 24,
		"scales": ["radius", "damage"], "scale_rates": {"radius": 0.6}},
	{"id": "gravity_well", "name": "Gravity Well", "cost": 35,
		"blurb": "Drags nearby enemies into its centre",
		"radius": 110.0, "pull": 64.0,
		"scales": ["radius"]},
	{"id": "tesla_coil", "name": "Tesla Coil", "cost": 40, "pickup": 1.0,
		"blurb": "Lightning that jumps between nearby enemies",
		"range": 140.0, "interval": 1.2, "damage": 8, "chains": 4, "chain_range": 70.0,
		"scales": ["damage", "chains"]},
	{"id": "adrenaline_shot", "name": "Adrenaline Shot", "cost": 35,
		"duration": 5.0, "cooldown": 40,
		"blurb": "A jab that makes you faster, quicker on the trigger and tougher for a while",
		"speed": 40, "fire_rate": 40, "armor": 40,
		"scales": ["speed", "fire_rate", "armor"]},
	{"id": "riot_shield", "name": "Riot Shield", "cost": 35,
		"duration": 6.0, "cooldown": 24.0,
		"blurb": "Raise a shield and plough through: enemies are shoved aside and can't hurt you by touch",
		"reach": 30.0, "push": 260.0, "damage": 4,
		"scales": ["reach", "damage"]},
	{"id": "air_strike", "name": "Air Strike", "cost": 40, "instant": true,
		"cooldown": 24.0,
		"blurb": "Calls in a bombing run along the way you aim",
		"length": 280.0, "bombs": 7, "radius": 40.0, "damage": 30, "knockback": 20,
		"scales": ["damage", "bombs"]},
	{"id": "caltrop_trail", "name": "Caltrop Trail", "cost": 30,
		"duration": 10.0, "cooldown": 12.0,
		"blurb": "Scatters spikes behind you as you run. They hurt and slow whatever follows",
		"spacing": 14.0, "linger": 6.0, "radius": 10.0, "damage": 3, "tick": 0.5, "slow": 0.6,
		"scales": ["damage", "linger"]},
	{"id": "dash_pack", "name": "Dash Pack", "cost": 35, "instant": true,
		"cooldown": 7.2,
		"blurb": "A burst of speed the way you're going. Nothing can hurt you mid-dash, and enemies you pass are knocked aside",
		"distance": 110.0, "damage": 10, "knockback": 30,
		"scales": ["distance", "damage"]},
	{"id": "invisibility_cloak", "name": "Invisibility Cloak", "cost": 35,
		"duration": 6.0, "cooldown": 24.0,
		"blurb": "Turns you see-through. Enemies can't hurt you by touch, but shots, sprays and blasts still can",
		"scales": []},
	{"id": "chain_hook", "name": "Chain Hook", "cost": 35, "instant": true,
		"cooldown": 8.0,
		"blurb": "Throws a hook at the nearest enemy where you aim. It drags the first enemy it catches in front of you and stuns it. A block or a boss pulls you to it instead",
		"range": 160.0, "damage": 12, "stun": 0.8,
		"scales": ["range", "stun"]},
]

const SCRIPTS := {
	"turret": preload("res://scripts/equipment/turret.gd"),
	"healing_bubble": preload("res://scripts/equipment/healing_bubble.gd"),
	"land_mine": preload("res://scripts/equipment/land_mine.gd"),
	"decoy": preload("res://scripts/equipment/decoy.gd"),
	"spike_trap": preload("res://scripts/equipment/damage_zone.gd"),
	"freeze_ray": preload("res://scripts/equipment/freeze_ray.gd"),
	"corrosive_goo": preload("res://scripts/equipment/damage_zone.gd"),
	"drone": preload("res://scripts/equipment/drone.gd"),
	"cluster_grenade": preload("res://scripts/equipment/cluster_grenade.gd"),
	"gravity_well": preload("res://scripts/equipment/gravity_well.gd"),
	"tesla_coil": preload("res://scripts/equipment/tesla_coil.gd"),
	"adrenaline_shot": preload("res://scripts/equipment/adrenaline_shot.gd"),
	"riot_shield": preload("res://scripts/equipment/riot_shield.gd"),
	"air_strike": preload("res://scripts/equipment/air_strike.gd"),
	"caltrop_trail": preload("res://scripts/equipment/caltrop_trail.gd"),
	"dash_pack": preload("res://scripts/equipment/dash_pack.gd"),
	"invisibility_cloak": preload("res://scripts/equipment/invisibility_cloak.gd"),
	"chain_hook": preload("res://scripts/equipment/chain_hook.gd"),
}

const STAT_LABELS := [
	["damage", "Damage", "int"],
	["interval", "Fire rate", "per_sec"],
	["range", "Range", "px"],
	["radius", "Radius", "px"],
	["size", "Size", "px"],
	["lure", "Lure range", "px"],
	["lives", "Hits", "int"],
	["health", "Toughness", "int"],
	["chains", "Jumps", "int"],
	["bomblets", "Bomblets", "int"],
	["throw", "Throw", "px"],
	["pull", "Pull", "int"],
	["slow", "Enemy speed", "pct_speed"],
	["freeze", "Freeze", "s1"],
	["stun", "Stun", "s1"],
	["arc", "Width", "deg"],
	["heal_time", "Heal every", "s1"],
	["speed", "Speed", "bonus"],
	["fire_rate", "Fire rate", "bonus"],
	["armor", "Armor", "bonus"],
	["reach", "Reach", "px"],
	["push", "Shove", "int"],
	["bombs", "Bombs", "int"],
	["length", "Run length", "px"],
	["distance", "Dash", "px"],
	["linger", "Spikes last", "s"],
]


static func find(id: String) -> Dictionary:
	for item in LIST:
		if item["id"] == id:
			return item
	return {}


static func _t(engineering: int) -> float:
	return clampi(engineering, -100, 100) / 100.0


static func cooldown(engineering: int, base := COOLDOWN_DEFAULT) -> float:
	var t := _t(engineering)
	var end := COOLDOWN_AT_MAX if t >= 0.0 else COOLDOWN_AT_MIN
	return base * pow(end / COOLDOWN_DEFAULT, absf(t))


static func power(engineering: int) -> float:
	var t := _t(engineering)
	var end := ENGINEERING_POWER_MAX if t >= 0.0 else ENGINEERING_POWER_MIN
	return pow(end, absf(t))


static func wave_mult(key: String, enemy_health: float) -> float:
	return 1.0 + WAVE_SCALING.get(key, 0.0) * maxf(enemy_health - 1.0, 0.0)


static func stats(item: Dictionary, engineering: int, enemy_health := 1.0, tuning := {}) -> Dictionary:
	var base_mult := power(engineering)
	var result := {}
	for key in item:
		var value: Variant = item[key]
		if (value is float or value is int) and key != "cost":
			result[key] = value
	var rates: Dictionary = item.get("scale_rates", {})
	for key in item.get("scales", []):
		var mult := pow(base_mult, float(rates.get(key, 1.0)))
		if key == "interval":
			result[key] = item[key] / mult
		elif item[key] is int:
			result[key] = maxi(roundi(item[key] * mult), 1)
		else:
			result[key] = item[key] * mult
	for key in WAVE_SCALING:
		if result.has(key):
			var grown: float = result[key] * wave_mult(key, enemy_health)
			if result[key] is int:
				result[key] = maxi(roundi(grown), 1)
			else:
				result[key] = grown
	for key in WAVE_SPEEDUP:
		if result.has(key):
			var rule: Dictionary = WAVE_SPEEDUP[key]
			var sped: float = result[key] / (1.0 + rule["weight"] * maxf(enemy_health - 1.0, 0.0))
			result[key] = maxf(sped, minf(rule["floor"], result[key]))
	result["cooldown"] = cooldown(engineering, float(item.get("cooldown", COOLDOWN_DEFAULT)))
	if item.get("instant", false):
		result["duration"] = 0.0
	else:
		result["duration"] = float(item.get("duration", DEFAULT_DURATION)) * base_mult
	var rules := tuning_for(item.get("id", ""), tuning)
	result["cooldown"] *= float(rules.get("cooldown", 1.0))
	result["duration"] *= float(rules.get("duration", 1.0))
	var extra: Dictionary = rules.get("stats", {})
	for key in extra:
		result[key] = extra[key]
	return result


static func tuning_for(id: String, tuning: Dictionary) -> Dictionary:
	var rules: Dictionary = tuning.get("*", {}).duplicate()
	rules.merge(tuning.get(id, {}), true)
	return rules


static func available_to(item: Dictionary, player: Node) -> bool:
	if not item.get("hidden", false):
		return true
	return player.equipment_tuning.has(item.get("id", ""))


static func describe(item: Dictionary, engineering: int, enemy_health := 1.0,
		tuning := {}) -> PackedStringArray:
	var s := stats(item, engineering, enemy_health, tuning)
	var lines: PackedStringArray = []
	var top := "Cooldown  %ds" % roundi(s["cooldown"])
	if not item.get("instant", false):
		var lasts := "until triggered" if s["duration"] <= 0.0 else "%ds" % roundi(s["duration"])
		top += "     Lasts  %s" % lasts
	lines.append(top)
	var parts: PackedStringArray = []
	for entry in STAT_LABELS:
		var key: String = entry[0]
		if not s.has(key):
			continue
		var value: float = s[key]
		var text := ""
		match entry[2]:
			"per_sec":
				text = "%.1f/s" % (1.0 / value)
			"pct_speed":
				text = "%d%%" % roundi(value * 100.0)
			"deg":
				text = "%d°" % roundi(value)
			"s":
				text = "%ds" % roundi(value)
			"s1":
				text = "%.1fs" % value
			"bonus":
				text = "%+d" % roundi(value)
			_:
				text = str(roundi(value))
		parts.append("%s  %s" % [entry[1], text])
	for i in range(0, parts.size(), 2):
		lines.append("     ".join(parts.slice(i, i + 2)))
	if s.get("pickup", 0.0) > 0.0:
		lines.append("Use it again beside it to pack it away (refunds cooldown)")
	return lines


static func create(item: Dictionary, player: Node, item_stats: Dictionary) -> Node2D:
	var node: Node2D = SCRIPTS[item["id"]].new()
	node.kind = item["id"]
	node.owner_player = player
	node.stats = item_stats
	node.duration = item_stats["duration"]
	return node
