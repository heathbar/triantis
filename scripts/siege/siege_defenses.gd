extends RefCounted
## Every defense in Siege (SiegeProgress.ORDER says which class builds which).
## All first drafts, unplaytested (2026-12-29).
##
##   id      - unique key
##   name    - shown in the build strip
##   kind    - "blocker" (walls: enemies break them or go round), "tower"
##             (shoots), "trap" (on the floor: walked over, never attacked)
##             or "support"
##   cost    - build points (BP) for level I; level II and III cost
##             UPGRADE_COST x that each
##   hp      - health at level I (x LEVEL_HP per level, x the builder's
##             engineering power); traps have none
##   solid   - enemies can't walk through it (and attack it when it's in
##             their way); traps aren't
##   want    - how much enemies go for it when they see it (Grunts compare
##             this with players and the crystal; see siege_targeting.gd)
##   blurb   - one line for the build strip
##   does    - its script in scripts/siege/defenses/ (none: it just stands
##             there)
##   art     - its sheet in assets/siege/, if not named after its id;
##             `frames`: how many pictures are in it
##   head, tip - px from the plate up to what turns, and on to its muzzle
##             (defense_towers.py prints them)
##   range   - drawn as a ring while choosing
##   anything else is a stat its behaviour reads (damage grows with the
##   wave like equipment's, and with level and engineering).

## Each level multiplies health by this, and damage / heal by LEVEL_POWER.
const LEVEL_HP := 1.5
const LEVEL_POWER := 1.4
## And its seconds, shoves and boosts by this.
const LEVEL_EFFECT := 1.2
const MAX_LEVEL := 3
## Level II costs this x the level I price, level III twice that.
const UPGRADE_COST := 1.0
## Damage grows with the wave: x 1 + this x (enemy health multiplier - 1)
## (equipment's damage weight, Equipment.WAVE_SCALING).
const WAVE_DAMAGE := 0.8

const LIST := [
	{"id": "wall", "name": "Wall", "kind": "blocker", "cost": 10, "hp": 120,
		"solid": true, "want": 0.0, "color": Color(0.55, 0.45, 0.32),
		"blurb": "Blocks the way; enemies break it or go round"},
	{"id": "spike_wall", "name": "Spike Wall", "kind": "blocker", "cost": 15, "hp": 80,
		"solid": true, "want": 0.0, "color": Color(0.5, 0.42, 0.36), "does": "touch_wall",
		"damage": 3, "interval": 0.5,
		"blurb": "A weaker wall that hurts whatever touches it"},
	{"id": "scrap_heap", "name": "Scrap Heap", "kind": "blocker", "cost": 7, "hp": 90,
		"solid": true, "want": 0.0, "color": Color(0.6, 0.45, 0.35), "does": "scrap_heap",
		"frames": 3, "range": 72.0, "grows": 0.05,
		"blurb": "Cheapest wall; gets tougher as enemies die near it"},
	{"id": "stake_wall", "name": "Stake Wall", "kind": "blocker", "cost": 14, "hp": 110,
		"solid": true, "want": 0.0, "color": Color(0.6, 0.42, 0.25), "does": "stake_wall",
		"damage": 20, "stun": 4.0, "stops_chargers": true,
		"blurb": "Stops a Charger dead and stuns it"},
	{"id": "piston_wall", "name": "Piston Wall", "kind": "blocker", "cost": 18, "hp": 110,
		"solid": true, "want": 0.0, "color": Color(0.85, 0.65, 0.2), "does": "piston_wall",
		"frames": 4, "damage": 4, "interval": 3.0, "shove": 70.0,
		"blurb": "Shoves attackers back every few seconds"},
	{"id": "crystal_wall", "name": "Crystal Wall", "kind": "blocker", "cost": 18, "hp": 100,
		"solid": true, "want": 0.0, "color": Color(0.7, 0.45, 1.0), "does": "crystal_wall",
		"damage": 10, "speed": 260.0, "reach": 220.0,
		"blurb": "Bounces enemy bullets back"},
	{"id": "hazard_wall", "name": "Hazard Wall", "kind": "blocker", "cost": 15, "hp": 100,
		"solid": true, "want": 0.0, "color": Color(0.7, 0.9, 0.2), "does": "touch_wall",
		"damage": 1, "interval": 0.5, "dot": {"kind": "toxin", "dps": 3.0, "secs": 4.0, "stacks": 3},
		"blurb": "Poisons whatever hits it"},
	{"id": "gun_slit_wall", "name": "Gun Slit Wall", "kind": "blocker", "cost": 16, "hp": 120,
		"solid": true, "want": 0.0, "color": Color(0.65, 0.62, 0.55), "does": "gun_slit_wall",
		"boost": 0.35,
		"blurb": "Your shots through it hit harder"},
	{"id": "iron_bulwark", "name": "Iron Bulwark", "kind": "blocker", "cost": 28, "hp": 340,
		"solid": true, "want": 0.0, "color": Color(0.5, 0.52, 0.6),
		"blurb": "The toughest wall, at a high price"},
	{"id": "riposte_wall", "name": "Riposte Wall", "kind": "blocker", "cost": 20, "hp": 120,
		"solid": true, "want": 0.0, "color": Color(0.85, 0.3, 0.25), "does": "riposte_wall",
		"frames": 2, "damage": 16, "range": 52.0, "stores": 0.2,
		"blurb": "Stores the damage it takes, then lets it out in one slash"},
	{"id": "gun_turret", "name": "Gun Turret", "kind": "tower", "cost": 30, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.45, 0.6, 0.75), "does": "shooter",
		"frames": 32, "head": 16.0, "tip": 23.2, "range": 150.0, "damage": 5, "interval": 0.3,
		"speed": 420.0, "flash": true,
		"blurb": "Shoots the nearest enemy in range"},
	{"id": "flame_turret", "name": "Flame Turret", "kind": "tower", "cost": 45, "hp": 80,
		"solid": true, "want": 3.0, "color": Color(0.85, 0.4, 0.25), "does": "shooter",
		"frames": 32, "head": 16.0, "tip": 19.0, "range": 75.0, "damage": 2, "interval": 0.15,
		"speed": 170.0, "spread": 14.0, "shot_art": "flame", "shot_size": Vector2(6, 6), "pierce": 999,
		"dot": {"kind": "burn", "dps": 0.25, "secs": 2.5, "stacks": 10},
		"blurb": "Short range fire that burns everything in its path"},
	{"id": "grenade_launcher", "name": "Grenade Launcher", "kind": "tower", "cost": 40, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.5, 0.6, 0.35), "does": "lobber",
		"frames": 32, "head": 15.4, "tip": 20.2, "aims_at": "crowd", "round": "grenade_round",
		"range": 130.0, "min_range": 30.0, "damage": 14, "interval": 1.5, "radius": 24.0, "flight": 0.6,
		"arc": 26.0,
		"blurb": "Lobs grenades at the thickest group in mid range"},
	{"id": "mortar", "name": "Mortar", "kind": "tower", "cost": 45, "hp": 60,
		"solid": true, "want": 2.0, "color": Color(0.5, 0.5, 0.45), "does": "lobber",
		"frames": 16, "head": 12.0, "tip": 9.0, "round": "mortar_round", "range": 260.0, "min_range": 80.0,
		"damage": 24, "interval": 2.6, "radius": 28.0, "flight": 0.9, "arc": 60.0,
		"blurb": "Slow shells at long range; can't hit up close"},
	{"id": "scrap_slinger", "name": "Scrap Slinger", "kind": "tower", "cost": 25, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.3, 0.7, 0.6), "does": "shooter",
		"frames": 32, "head": 15.0, "tip": 18.8, "range": 120.0, "damage": 5, "pellets": 3, "spread": 16.0,
		"interval": 0.6, "speed": 360.0, "shot_size": Vector2(3, 3), "shot_color": Color(0.85, 0.6, 0.4),
		"bonus": 0.2, "flash": true,
		"blurb": "Short range; its kills sometimes drop extra resources"},
	{"id": "marksman_tower", "name": "Marksman Tower", "kind": "tower", "cost": 45, "hp": 50,
		"solid": true, "want": 3.0, "color": Color(0.6, 0.65, 0.4), "does": "marksman",
		"frames": 32, "head": 23.2, "tip": 36.4, "range": 280.0, "damage": 30, "interval": 2.4,
		"speed": 900.0, "pierce": 2, "shot_size": Vector2(12, 2), "flash": true,
		"blurb": "Very long range; picks the toughest enemy"},
	{"id": "scattergun", "name": "Scattergun", "kind": "tower", "cost": 30, "hp": 80,
		"solid": true, "want": 3.0, "color": Color(0.95, 0.5, 0.2), "does": "shooter",
		"frames": 32, "head": 14.8, "tip": 17.6, "range": 85.0, "damage": 4, "pellets": 7, "spread": 44.0,
		"interval": 1.0, "speed": 420.0, "pierce": 1, "shot_size": Vector2(3, 2), "shot_color": Color(1.0, 0.85, 0.5),
		"flash": true,
		"blurb": "Very short range, wide fan of pellets"},
	{"id": "dart_turret", "name": "Dart Turret", "kind": "tower", "cost": 28, "hp": 55,
		"solid": true, "want": 3.0, "color": Color(0.6, 0.95, 0.4), "does": "shooter",
		"frames": 32, "head": 16.1, "tip": 21.0, "range": 140.0, "damage": 5, "interval": 0.4,
		"speed": 380.0, "shot_size": Vector2(7, 2), "shot_color": Color(0.7, 1.0, 0.35),
		"dot": {"kind": "toxin", "dps": 1.8, "secs": 3.0, "stacks": 5},
		"blurb": "Darts that stack poison"},
	{"id": "minigun_nest", "name": "Minigun Nest", "kind": "tower", "cost": 45, "hp": 90,
		"solid": true, "want": 3.0, "color": Color(0.55, 0.6, 0.4), "does": "shooter",
		"frames": 32, "head": 12.3, "tip": 22.3, "range": 170.0, "damage": 4, "interval": 0.1,
		"speed": 480.0, "spread": 7.0, "spin_up": 1.5, "flash": true,
		"blurb": "Slow to spin up, then shreds"},
	{"id": "orb_spire", "name": "Orb Spire", "kind": "tower", "cost": 45, "hp": 50,
		"solid": true, "want": 3.0, "color": Color(0.65, 0.45, 1.0), "does": "shooter",
		"head": 30.0, "range": 140.0, "damage": 7, "interval": 1.6, "speed": 130.0,
		"shot_art": "arcane_orb", "shot_size": Vector2(10, 10), "pierce": 5, "pop": 26.0,
		"blurb": "Slow orbs that pierce the crowd, then pop"},
	{"id": "wind_tower", "name": "Wind Tower", "kind": "tower", "cost": 40, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.5, 0.9, 0.8), "does": "shooter",
		"frames": 8, "head": 29.0, "range": 150.0, "damage": 9, "interval": 1.3, "speed": 300.0,
		"shot_art": "wind_blade", "shot_size": Vector2(8, 24), "pierce": 999,
		"blurb": "Wind blades that cut through a line"},
	{"id": "tesla_coil", "name": "Tesla Coil", "kind": "tower", "cost": 40, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.55, 0.7, 1.0), "does": "zapper",
		"frames": 2, "head": 30.0, "range": 90.0, "damage": 10, "interval": 1.0, "chain": 4,
		"chain_range": 48.0,
		"blurb": "Lightning that jumps between close enemies"},
	{"id": "storm_obelisk", "name": "Storm Obelisk", "kind": "tower", "cost": 45, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.45, 0.65, 1.0), "does": "zapper",
		"frames": 2, "head": 39.0, "range": 200.0, "damage": 12, "interval": 1.2, "strikes": 3,
		"blurb": "Lightning on random enemies over a wide area"},
	{"id": "pounder", "name": "Pounder", "kind": "tower", "cost": 45, "hp": 110,
		"solid": true, "want": 3.0, "color": Color(0.85, 0.35, 0.25), "does": "pulse",
		"frames": 4, "range": 56.0, "damage": 16, "interval": 2.5, "stun": 0.4,
		"wave": Color(0.75, 0.68, 0.55, 0.4), "ring": Color(0.95, 0.9, 0.75),
		"blurb": "Slams the ground: damage and a short stun all round"},
	{"id": "blade_spinner", "name": "Blade Spinner", "kind": "tower", "cost": 35, "hp": 100,
		"solid": true, "want": 3.0, "color": Color(0.85, 0.85, 0.9), "does": "blade_spinner",
		"frames": 8, "range": 44.0, "damage": 5, "interval": 0.25,
		"blurb": "Cuts everything around it"},
	{"id": "junkyard_dog", "name": "Junkyard Dog", "kind": "tower", "cost": 35, "hp": 70,
		"solid": true, "want": 3.0, "color": Color(0.7, 0.45, 0.3), "does": "junkyard_dog",
		"art": "dog_kennel", "range": 100.0, "damage": 8, "interval": 0.5, "speed": 140.0,
		"blurb": "Chained robot dog that chases Runners first"},
	{"id": "spike_trap", "name": "Spike Trap", "kind": "trap", "cost": 15, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.6, 0.6, 0.6), "does": "floor_trap",
		"frames": 3, "damage": 3, "interval": 0.4,
		"blurb": "Hurts whatever walks over it"},
	{"id": "goo_pool", "name": "Goo Pool", "kind": "trap", "cost": 20, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.45, 0.85, 0.3), "does": "floor_trap",
		"frames": 4, "damage": 1, "interval": 0.5, "slow": 0.5,
		"blurb": "Slows and corrodes what walks through it"},
	{"id": "razor_wire", "name": "Razor Wire", "kind": "trap", "cost": 18, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.75, 0.75, 0.8), "does": "floor_trap",
		"damage": 2, "interval": 0.4, "slow": 0.65,
		"blurb": "Slows and cuts whatever pushes through"},
	{"id": "caltrops", "name": "Caltrops", "kind": "trap", "cost": 8, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.7, 0.7, 0.75), "does": "floor_trap",
		"art": "caltrop_sack", "range": 40.0, "damage": 1, "interval": 0.6, "slow": 0.85,
		"blurb": "Very cheap; covers a wide patch"},
	{"id": "razor_grass", "name": "Razor Grass", "kind": "trap", "cost": 14, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.45, 0.75, 0.5), "does": "floor_trap",
		"frames": 4, "damage": 2, "interval": 0.4, "by_speed": true,
		"blurb": "Hurts more the faster an enemy moves"},
	{"id": "tar_pit", "name": "Tar Pit", "kind": "trap", "cost": 22, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.35, 0.32, 0.45), "does": "floor_trap",
		"frames": 4, "interval": 0.4, "slow": 0.35,
		"burns": {"for": 4.0, "dps": 1.5, "secs": 2.0, "stacks": 4},
		"blurb": "Slows heavily, and burns if fire touches it"},
	{"id": "deadfall_pit", "name": "Deadfall Pit", "kind": "trap", "cost": 25, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.6, 0.45, 0.3), "does": "deadfall_pit",
		"frames": 4, "interval": 4.0,
		"blurb": "Swallows one ordinary enemy every few seconds"},
	{"id": "springboard", "name": "Springboard", "kind": "trap", "cost": 22, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.95, 0.8, 0.25), "does": "springboard",
		"frames": 3, "interval": 5.0, "shove": 110.0,
		"blurb": "Flings whatever stands on it back up the lane"},
	{"id": "conveyor_belt", "name": "Conveyor Belt", "kind": "trap", "cost": 22, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.95, 0.75, 0.2), "does": "conveyor_belt",
		"frames": 16, "pull": 70.0, "runs": 3.0, "rests": 2.5,
		"blurb": "Carries enemies back up the lane"},
	{"id": "sleep_gas_vent", "name": "Sleep Gas Vent", "kind": "trap", "cost": 30, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.75, 0.55, 1.0), "does": "pulse",
		"frames": 2, "range": 52.0, "interval": 8.0, "sleep": 2.0,
		"blurb": "Puts enemies to sleep every few seconds"},
	{"id": "freeze_pylon", "name": "Freeze Pylon", "kind": "trap", "cost": 35, "hp": 50,
		"solid": true, "want": 1.0, "color": Color(0.6, 0.9, 1.0), "does": "pulse",
		"frames": 2, "range": 56.0, "interval": 6.0, "freeze": 1.5, "wave": Color(0.7, 0.95, 1.0, 0.4),
		"blurb": "Freezes everything near it every few seconds"},
	{"id": "flashbang_post", "name": "Flashbang Post", "kind": "trap", "cost": 30, "hp": 60,
		"solid": true, "want": 1.0, "color": Color(1.0, 0.95, 0.75), "does": "pulse",
		"frames": 2, "range": 80.0, "interval": 7.0, "stun": 1.2, "wave": Color(1.0, 0.98, 0.85, 0.6),
		"blurb": "Stuns everything near it every few seconds"},
	{"id": "gravity_well", "name": "Gravity Well", "kind": "trap", "cost": 35, "hp": 50,
		"solid": true, "want": 1.0, "color": Color(0.7, 0.5, 1.0), "does": "gravity_well",
		"frames": 2, "range": 80.0, "interval": 5.0, "pull": 140.0, "pull_time": 1.0,
		"blurb": "Pulls enemies together every few seconds"},
	{"id": "explosive_barrel", "name": "Explosive Barrel", "kind": "trap", "cost": 20, "hp": 40,
		"solid": true, "want": 1.0, "color": Color(1.0, 0.4, 0.25), "does": "explosive_barrel",
		"frames": 2, "range": 56.0, "damage": 60,
		"blurb": "Shoot it to set it off; refills each wave"},
	{"id": "lure_totem", "name": "Lure Totem", "kind": "support", "cost": 25, "hp": 150,
		"solid": true, "want": 10.0, "color": Color(1.0, 0.75, 0.3), "does": "lure_totem",
		"frames": 2, "range": 140.0,
		"blurb": "Draws enemies near it to attack it"},
	{"id": "repair_post", "name": "Repair Post", "kind": "support", "cost": 35, "hp": 60,
		"solid": true, "want": 2.0, "color": Color(0.4, 1.0, 0.6), "does": "repair_post",
		"frames": 2, "range": 72.0, "heal": 0.02,
		"blurb": "Slowly mends defenses near it"},
	{"id": "spotter_post", "name": "Spotter Post", "kind": "support", "cost": 30, "hp": 60,
		"solid": true, "want": 2.0, "color": Color(1.0, 0.4, 0.3), "does": "spotter_post",
		"frames": 32, "head": 18.8, "tip": 8.4, "range": 160.0, "interval": 1.5, "marks": 4, "mark": 0.25,
		"mark_secs": 3.0,
		"blurb": "Marks enemies so they take more damage from everyone"},
	{"id": "ammo_depot", "name": "Ammo Depot", "kind": "support", "cost": 35, "hp": 80,
		"solid": true, "want": 2.0, "color": Color(0.75, 0.7, 0.35), "does": "ammo_depot",
		"range": 72.0, "boost": 0.2,
		"blurb": "Players near it fire faster"},
]


static func make(item: Dictionary) -> Node:
	var does: String = item.get("does", "")
	# (Loaded, not preloaded: the scripts preload this one.)
	return load("res://scripts/siege/siege_defense.gd" if does == "" else "res://scripts/siege/defenses/%s.gd" % does).new()


static func find(id: String) -> Dictionary:
	for item: Dictionary in LIST:
		if item["id"] == id:
			return item
	return {}


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1


## BP to go from level `level` to the next (level 0: to build it).
static func price(item: Dictionary, level: int) -> int:
	if level <= 0:
		return int(item["cost"])
	return roundi(item["cost"] * UPGRADE_COST * level)


## The builder's engineering attribute as a multiplier: x0.5 at -100, x1 at
## 0, x2 at +100 (like equipment's ENGINEERING_POWER_MIN / MAX).
static func engineering_power(engineering: float) -> float:
	return pow(2.0, clampf(engineering, -100.0, 100.0) / 100.0)


## Damage grows with the wave's enemy health multiplier.
static func wave_damage(enemy_health_mult: float) -> float:
	return 1.0 + WAVE_DAMAGE * maxf(enemy_health_mult - 1.0, 0.0)
