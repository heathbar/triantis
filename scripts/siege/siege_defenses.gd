extends RefCounted
## Every defense a Siege squad can build (scripts/siege/siege_defense.gd does
## what each one does). All first drafts, unplaytested (2026-12-12).
##
##   id      - unique key
##   name    - shown in the build strip
##   kind    - "blocker" (walls: enemies break them or go round), "tower"
##             (shoots), "trap" (on the floor: walked over, never attacked)
##             or "support"
##   cost    - build points (BP) for level I; level II and III cost
##             UPGRADE_COST x that each
##   du      - defense units it takes of the squad's build cap
##   hp      - health at level I (x LEVEL_HP per level, x the builder's
##             engineering power); traps have none
##   solid   - enemies can't walk through it (and attack it when it's in
##             their way); traps aren't
##   want    - how much enemies go for it when they see it (Grunts compare
##             this with players and the crystal; see siege_targeting.gd)
##   blurb   - one line for the build strip
##   anything else is a stat its behaviour reads (damage grows with the
##   wave like equipment's, and with level and engineering).

## Each level multiplies health by this, and damage / heal by LEVEL_POWER.
const LEVEL_HP := 1.5
const LEVEL_POWER := 1.4
const MAX_LEVEL := 3
## Level II costs this x the level I price, level III twice that.
const UPGRADE_COST := 1.0
## Damage grows with the wave: x 1 + this x (enemy health multiplier - 1)
## (equipment's damage weight, Equipment.WAVE_SCALING).
const WAVE_DAMAGE := 0.8

const LIST := [
	{"id": "wall", "name": "Wall", "kind": "blocker", "cost": 10, "du": 1, "hp": 120,
		"solid": true, "want": 0.0, "color": Color(0.55, 0.45, 0.32),
		"blurb": "Blocks the way; enemies break it or go round"},
	{"id": "spike_wall", "name": "Spike Wall", "kind": "blocker", "cost": 15, "du": 2, "hp": 80,
		"solid": true, "want": 0.0, "color": Color(0.5, 0.42, 0.36),
		"damage": 3, "interval": 0.5,
		"blurb": "A weaker wall that hurts whatever touches it"},
	{"id": "gun_turret", "name": "Gun Turret", "kind": "tower", "cost": 30, "du": 3, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.45, 0.6, 0.75),
		"range": 150.0, "damage": 5, "interval": 0.3,
		"blurb": "Shoots the nearest enemy in range"},
	{"id": "tesla_coil", "name": "Tesla Coil", "kind": "tower", "cost": 40, "du": 4, "hp": 60,
		"solid": true, "want": 3.0, "color": Color(0.55, 0.7, 1.0),
		"range": 90.0, "damage": 10, "interval": 1.0, "chain": 4, "chain_range": 48.0,
		"blurb": "Lightning that jumps between close enemies"},
	{"id": "mortar", "name": "Mortar", "kind": "tower", "cost": 45, "du": 4, "hp": 60,
		"solid": true, "want": 2.0, "color": Color(0.5, 0.5, 0.45),
		"range": 260.0, "min_range": 80.0, "damage": 24, "interval": 2.6,
		"radius": 28.0, "flight": 0.9,
		"blurb": "Slow shells at long range; can't hit up close"},
	{"id": "spike_trap", "name": "Spike Trap", "kind": "trap", "cost": 15, "du": 1, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.6, 0.6, 0.6),
		"damage": 3, "interval": 0.4,
		"blurb": "Hurts whatever walks over it"},
	{"id": "goo_pool", "name": "Goo Pool", "kind": "trap", "cost": 20, "du": 2, "hp": 0,
		"solid": false, "want": 0.0, "color": Color(0.45, 0.85, 0.3),
		"damage": 1, "interval": 0.5, "slow": 0.5,
		"blurb": "Slows and corrodes what walks through it"},
	{"id": "freeze_pylon", "name": "Freeze Pylon", "kind": "trap", "cost": 35, "du": 3, "hp": 50,
		"solid": true, "want": 1.0, "color": Color(0.6, 0.9, 1.0),
		"range": 56.0, "interval": 6.0, "freeze": 1.5,
		"blurb": "Freezes everything near it every few seconds"},
	{"id": "gravity_well", "name": "Gravity Well", "kind": "trap", "cost": 35, "du": 3, "hp": 50,
		"solid": true, "want": 1.0, "color": Color(0.7, 0.5, 1.0),
		"range": 80.0, "interval": 5.0, "pull": 140.0, "pull_time": 1.0,
		"blurb": "Pulls enemies together every few seconds"},
	{"id": "lure_totem", "name": "Lure Totem", "kind": "support", "cost": 25, "du": 3, "hp": 150,
		"solid": true, "want": 10.0, "color": Color(1.0, 0.75, 0.3),
		"range": 140.0,
		"blurb": "Draws enemies near it to attack it"},
	{"id": "repair_post", "name": "Repair Post", "kind": "support", "cost": 35, "du": 3, "hp": 60,
		"solid": true, "want": 2.0, "color": Color(0.4, 1.0, 0.6),
		"range": 72.0, "heal": 0.02,
		"blurb": "Slowly mends defenses near it"},
]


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
