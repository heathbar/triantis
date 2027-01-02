extends RefCounted
## balance/siege/defenses.json has the numbers; the looks are here. Damage aims
## for this: one tower stops a couple of Grunts walking past, but of five to ten
## close together several get by with little or no damage. Traps aren't solid, so
## they're never attacked. "head" and "tip" are printed by defense_towers.py and
## defense_guns.py.

const NUMBERS := "res://balance/siege/defenses.json"
const MAX_LEVEL := 3
## Equipment's damage weight (Equipment.WAVE_SCALING).
const WAVE_DAMAGE := 0.8

const LOOKS := [
	{"id": "wall", "name": "Wall", "kind": "blocker", "solid": true,
		"color": Color(0.55, 0.45, 0.32),
		"blurb": "Blocks the way; enemies break it or go round"},
	{"id": "spike_wall", "name": "Spike Wall", "kind": "blocker", "solid": true,
		"color": Color(0.5, 0.42, 0.36), "does": "touch_wall",
		"blurb": "A weaker wall that hurts whatever touches it"},
	{"id": "scrap_heap", "name": "Scrap Heap", "kind": "blocker", "solid": true,
		"color": Color(0.6, 0.45, 0.35), "does": "scrap_heap", "frames": 3,
		"blurb": "Cheapest wall; gets tougher as enemies die near it"},
	{"id": "stake_wall", "name": "Stake Wall", "kind": "blocker", "solid": true,
		"color": Color(0.6, 0.42, 0.25), "does": "stake_wall", "stops_chargers": true,
		"blurb": "Stops a Charger dead and stuns it"},
	{"id": "piston_wall", "name": "Piston Wall", "kind": "blocker", "solid": true,
		"color": Color(0.85, 0.65, 0.2), "does": "piston_wall", "frames": 4,
		"blurb": "Shoves attackers back every few seconds"},
	{"id": "crystal_wall", "name": "Crystal Wall", "kind": "blocker", "solid": true,
		"color": Color(0.7, 0.45, 1.0), "does": "crystal_wall",
		"blurb": "Bounces enemy bullets back"},
	{"id": "hazard_wall", "name": "Hazard Wall", "kind": "blocker", "solid": true,
		"color": Color(0.7, 0.9, 0.2), "does": "touch_wall",
		"blurb": "Poisons whatever hits it"},
	{"id": "gun_slit_wall", "name": "Gun Slit Wall", "kind": "blocker", "solid": true,
		"color": Color(0.65, 0.62, 0.55), "does": "gun_slit_wall",
		"blurb": "Your shots through it hit harder"},
	{"id": "iron_bulwark", "name": "Iron Bulwark", "kind": "blocker", "solid": true,
		"color": Color(0.5, 0.52, 0.6),
		"blurb": "The toughest wall, at a high price"},
	{"id": "riposte_wall", "name": "Riposte Wall", "kind": "blocker", "solid": true,
		"color": Color(0.85, 0.3, 0.25), "does": "riposte_wall", "frames": 2,
		"blurb": "Stores the damage it takes, then lets it out in one slash"},
	{"id": "powder_wall", "name": "Powder Wall", "kind": "blocker", "solid": true,
		"color": Color(0.8, 0.4, 0.25), "does": "powder_wall", "frames": 3,
		"blurb": "Blows up in the attackers' faces when it breaks"},
	{"id": "riot_screen", "name": "Riot Screen", "kind": "blocker", "solid": true,
		"color": Color(0.55, 0.75, 0.9), "does": "riot_screen", "frames": 2,
		"blurb": "Bullets and grenades can't scratch it; claws can"},
	{"id": "gun_turret", "name": "Gun Turret", "kind": "tower", "solid": true,
		"color": Color(0.45, 0.6, 0.75), "does": "shooter", "frames": 32, "head": 16.0, "tip": 23.2,
		"flash": true,
		"blurb": "Shoots one enemy at a time until it falls"},
	{"id": "flame_turret", "name": "Flame Turret", "kind": "tower", "solid": true,
		"color": Color(0.85, 0.4, 0.25), "does": "shooter", "frames": 32, "head": 16.0, "tip": 19.0,
		"shot_art": "flame", "shot_size": Vector2(6, 6),
		"blurb": "Short range fire that burns everything in its path"},
	{"id": "grenade_launcher", "name": "Grenade Launcher", "kind": "tower", "solid": true,
		"color": Color(0.5, 0.6, 0.35), "does": "lobber", "frames": 32, "head": 15.4, "tip": 20.2,
		"aims_at": "crowd", "round": "grenade_round", "arc": 26.0,
		"blurb": "Lobs grenades at the thickest group in mid range"},
	{"id": "mortar", "name": "Mortar", "kind": "tower", "solid": true,
		"color": Color(0.5, 0.5, 0.45), "does": "lobber", "frames": 16, "head": 12.0, "tip": 9.0,
		"round": "mortar_round", "arc": 60.0,
		"blurb": "Slow shells at long range; can't hit up close"},
	{"id": "scrap_slinger", "name": "Scrap Slinger", "kind": "tower", "solid": true,
		"color": Color(0.3, 0.7, 0.6), "does": "shooter", "frames": 32, "head": 15.0, "tip": 18.8,
		"shot_size": Vector2(3, 3), "shot_color": Color(0.85, 0.6, 0.4), "flash": true,
		"blurb": "Short range; its kills sometimes drop extra resources"},
	{"id": "marksman_tower", "name": "Marksman Tower", "kind": "tower", "solid": true,
		"color": Color(0.6, 0.65, 0.4), "does": "marksman", "frames": 32, "head": 23.2, "tip": 36.4,
		"shot_size": Vector2(12, 2), "flash": true,
		"blurb": "Very long range; picks the toughest enemy"},
	{"id": "scattergun", "name": "Scattergun", "kind": "tower", "solid": true,
		"color": Color(0.95, 0.5, 0.2), "does": "shooter", "frames": 32, "head": 14.8, "tip": 17.6,
		"shot_size": Vector2(3, 2), "shot_color": Color(1.0, 0.85, 0.5), "flash": true,
		"blurb": "Very short range, wide fan of pellets"},
	{"id": "dart_turret", "name": "Dart Turret", "kind": "tower", "solid": true,
		"color": Color(0.6, 0.95, 0.4), "does": "shooter", "frames": 32, "head": 16.1, "tip": 21.0,
		"shot_size": Vector2(7, 2), "shot_color": Color(0.7, 1.0, 0.35),
		"blurb": "Darts that stack poison"},
	{"id": "minigun_nest", "name": "Minigun Nest", "kind": "tower", "solid": true,
		"color": Color(0.55, 0.6, 0.4), "does": "shooter", "frames": 32, "head": 12.3, "tip": 22.3,
		"flash": true,
		"blurb": "Slow to spin up, then shreds"},
	{"id": "orb_spire", "name": "Orb Spire", "kind": "tower", "solid": true,
		"color": Color(0.65, 0.45, 1.0), "does": "shooter", "head": 30.0, "shot_art": "arcane_orb",
		"shot_size": Vector2(10, 10),
		"blurb": "Slow orbs that pierce the crowd, then pop"},
	{"id": "wind_tower", "name": "Wind Tower", "kind": "tower", "solid": true,
		"color": Color(0.5, 0.9, 0.8), "does": "shooter", "frames": 8, "head": 29.0,
		"shot_art": "wind_blade", "shot_size": Vector2(8, 24),
		"blurb": "Wind blades that cut through a line"},
	{"id": "tesla_coil", "name": "Tesla Coil", "kind": "tower", "solid": true,
		"color": Color(0.55, 0.7, 1.0), "does": "zapper", "frames": 2, "head": 30.0,
		"blurb": "Lightning that jumps between close enemies"},
	{"id": "storm_obelisk", "name": "Storm Obelisk", "kind": "tower", "solid": true,
		"color": Color(0.45, 0.65, 1.0), "does": "zapper", "frames": 2, "head": 39.0,
		"blurb": "Lightning on random enemies over a wide area"},
	{"id": "pounder", "name": "Pounder", "kind": "tower", "solid": true,
		"color": Color(0.85, 0.35, 0.25), "does": "pulse", "frames": 4, "wave": Color(0.75, 0.68, 0.55, 0.4),
		"ring": Color(0.95, 0.9, 0.75),
		"blurb": "Slams the ground: damage and a short stun all round"},
	{"id": "blade_spinner", "name": "Blade Spinner", "kind": "tower", "solid": true,
		"color": Color(0.85, 0.85, 0.9), "does": "blade_spinner", "frames": 8,
		"blurb": "Cuts everything around it"},
	{"id": "junkyard_dog", "name": "Junkyard Dog", "kind": "tower", "solid": true,
		"color": Color(0.7, 0.45, 0.3), "does": "junkyard_dog", "art": "dog_kennel",
		"blurb": "Chained robot dog that chases Runners first"},
	{"id": "suppressor", "name": "Suppressor", "kind": "tower", "solid": true,
		"color": Color(0.6, 0.62, 0.4), "does": "shooter", "frames": 32, "head": 13.9, "tip": 23.5,
		"shot_size": Vector2(5, 2), "shot_color": Color(0.85, 0.9, 1.0), "flash": true,
		"blurb": "Weak, but slows everything in a wide cone"},
	{"id": "ap_cannon", "name": "AP Cannon", "kind": "tower", "solid": true,
		"color": Color(0.5, 0.55, 0.4), "does": "shooter", "frames": 32, "head": 12.7, "tip": 31.2,
		"shot_size": Vector2(16, 3), "shot_color": Color(1.0, 0.9, 0.6), "flash": true,
		"blurb": "A slow shot that goes through a whole line"},
	{"id": "ricochet_tower", "name": "Ricochet Tower", "kind": "tower", "solid": true,
		"color": Color(0.95, 0.8, 0.35), "does": "shooter", "frames": 32, "head": 17.0, "tip": 20.4,
		"shot_size": Vector2(7, 3), "shot_color": Color(1.0, 0.85, 0.35), "flash": true,
		"blurb": "Its shots bounce from enemy to enemy"},
	{"id": "drone_perch", "name": "Drone Perch", "kind": "tower", "solid": true,
		"color": Color(0.4, 0.75, 0.85), "does": "drone_perch", "card": "drone_perch_card",
		"blurb": "Its drone hunts whoever gets closest to the crystal"},
	{"id": "ballista", "name": "Ballista", "kind": "tower", "solid": true,
		"color": Color(0.65, 0.45, 0.3), "does": "shooter", "frames": 32, "head": 13.9, "tip": 20.5,
		"shot_size": Vector2(18, 3), "shot_color": Color(0.85, 0.75, 0.6),
		"blurb": "A heavy bolt that pins its target to the ground"},
	{"id": "laser_tower", "name": "Laser Tower", "kind": "tower", "solid": true,
		"color": Color(1.0, 0.35, 0.35), "does": "beam", "frames": 32, "head": 18.3, "tip": 17.9,
		"beam": [Color(1.0, 0.25, 0.25)],
		"blurb": "A beam that grows the longer it stays on one enemy"},
	{"id": "missile_rack", "name": "Missile Rack", "kind": "tower", "solid": true,
		"color": Color(0.8, 0.5, 0.35), "does": "missile_rack", "frames": 32, "head": 16.8, "tip": 12.5,
		"round": "rocket_round", "arc": 34.0,
		"blurb": "Six rockets for six enemies, then a long reload"},
	{"id": "flak_gun", "name": "Flak Gun", "kind": "tower", "solid": true,
		"color": Color(0.7, 0.6, 0.35), "does": "shooter", "frames": 32, "head": 13.7, "tip": 23.4,
		"shot_size": Vector2(7, 4), "shot_color": Color(1.0, 0.7, 0.35), "flash": true,
		"blurb": "Its shells burst into fragments"},
	{"id": "prism", "name": "Prism", "kind": "tower", "solid": true,
		"color": Color(0.75, 0.85, 1.0), "does": "beam", "frames": 4, "head": 20.4,
		"beam": [Color(0.95, 0.95, 1.0), Color(0.35, 0.95, 1.0), Color(1.0, 0.45, 0.9)],
		"blurb": "A beam that splits onto two more enemies"},
	{"id": "leech_coil", "name": "Leech Coil", "kind": "tower", "solid": true,
		"color": Color(0.85, 0.3, 0.45), "does": "leech_coil", "frames": 2, "head": 25.7, "bolt": Color(1.0, 0.35, 0.5),
		"blurb": "Drains enemies to mend the most damaged defense near it"},
	{"id": "bulldozer_cannon", "name": "Bulldozer Cannon", "kind": "tower", "solid": true,
		"color": Color(0.9, 0.7, 0.2), "does": "shooter", "frames": 32, "head": 11.9, "tip": 16.9,
		"shot_size": Vector2(14, 14), "ball": "cannonball", "flash": true,
		"blurb": "A cannonball that pushes the crowd back"},
	{"id": "napalm_mortar", "name": "Napalm Mortar", "kind": "tower", "solid": true,
		"color": Color(1.0, 0.5, 0.2), "does": "napalm_mortar", "frames": 16, "head": 16.0, "tip": 7.0,
		"aims_at": "crowd", "round": "napalm_round", "arc": 56.0,
		"blurb": "Sets a patch of ground on fire"},
	{"id": "mounted_gun", "name": "Mounted Gun", "kind": "tower", "solid": true,
		"color": Color(0.55, 0.6, 0.55), "does": "mounted_gun", "frames": 32, "head": 14.5, "tip": 24.7,
		"shot_size": Vector2(9, 2), "shot_color": Color(1.0, 0.9, 0.5), "flash": true,
		"blurb": "Man it yourself in a wave: huge damage, but no moving"},
	{"id": "chain_winch", "name": "Chain Winch", "kind": "tower", "solid": true,
		"color": Color(0.6, 0.6, 0.7), "does": "chain_winch", "frames": 32, "head": 13.3, "tip": 17.4,
		"blurb": "Drags the toughest enemy in range to itself"},
	{"id": "wrecking_ball", "name": "Wrecking Ball", "kind": "tower", "solid": true,
		"color": Color(0.65, 0.6, 0.55), "does": "wrecking_ball", "card": "wrecking_ball_card",
		"blurb": "Swings in a circle, knocking enemies back"},
	{"id": "boulder_chute", "name": "Boulder Chute", "kind": "tower", "solid": true,
		"color": Color(0.65, 0.55, 0.42), "does": "boulder_chute", "frames": 2,
		"blurb": "Rolls a boulder up the lane every so often"},
	{"id": "executioner", "name": "Executioner", "kind": "tower", "solid": true,
		"color": Color(0.8, 0.2, 0.25), "does": "executioner", "frames": 4,
		"blurb": "Finishes off any badly hurt enemy in reach"},
	{"id": "shadow_double", "name": "Shadow Double", "kind": "tower", "solid": true,
		"color": Color(0.5, 0.35, 0.85), "does": "shadow_double", "card": "shadow_double_card", "frames": 4,
		"blurb": "Copies your swings at enemies near it, wherever you are"},
	{"id": "spike_trap", "name": "Spike Trap", "kind": "trap", "solid": false,
		"color": Color(0.6, 0.6, 0.6), "does": "floor_trap", "frames": 3,
		"blurb": "Hurts whatever walks over it"},
	{"id": "goo_pool", "name": "Goo Pool", "kind": "trap", "solid": false,
		"color": Color(0.45, 0.85, 0.3), "does": "floor_trap", "frames": 4,
		"blurb": "Slows and corrodes what walks through it"},
	{"id": "razor_wire", "name": "Razor Wire", "kind": "trap", "solid": false,
		"color": Color(0.75, 0.75, 0.8), "does": "floor_trap",
		"blurb": "Slows and cuts whatever pushes through"},
	{"id": "caltrops", "name": "Caltrops", "kind": "trap", "solid": false,
		"color": Color(0.7, 0.7, 0.75), "does": "floor_trap", "art": "caltrop_sack",
		"blurb": "Very cheap; covers a wide patch"},
	{"id": "razor_grass", "name": "Razor Grass", "kind": "trap", "solid": false,
		"color": Color(0.45, 0.75, 0.5), "does": "floor_trap", "frames": 4, "by_speed": true,
		"blurb": "Hurts more the faster an enemy moves"},
	{"id": "tar_pit", "name": "Tar Pit", "kind": "trap", "solid": false,
		"color": Color(0.35, 0.32, 0.45), "does": "floor_trap", "frames": 4,
		"blurb": "Slows heavily, and burns if fire touches it"},
	{"id": "deadfall_pit", "name": "Deadfall Pit", "kind": "trap", "solid": false,
		"color": Color(0.6, 0.45, 0.3), "does": "deadfall_pit", "frames": 4,
		"blurb": "Swallows one ordinary enemy every few seconds"},
	{"id": "springboard", "name": "Springboard", "kind": "trap", "solid": false,
		"color": Color(0.95, 0.8, 0.25), "does": "springboard", "frames": 3,
		"blurb": "Flings whatever stands on it back up the lane"},
	{"id": "conveyor_belt", "name": "Conveyor Belt", "kind": "trap", "solid": false,
		"color": Color(0.95, 0.75, 0.2), "does": "conveyor_belt", "frames": 16,
		"blurb": "Carries enemies back up the lane"},
	{"id": "sleep_gas_vent", "name": "Sleep Gas Vent", "kind": "trap", "solid": false,
		"color": Color(0.75, 0.55, 1.0), "does": "pulse", "frames": 2,
		"blurb": "Puts enemies to sleep every few seconds"},
	{"id": "freeze_pylon", "name": "Freeze Pylon", "kind": "trap", "solid": true,
		"color": Color(0.6, 0.9, 1.0), "does": "pulse", "frames": 2, "wave": Color(0.7, 0.95, 1.0, 0.4),
		"blurb": "Freezes everything near it every few seconds"},
	{"id": "flashbang_post", "name": "Flashbang Post", "kind": "trap", "solid": true,
		"color": Color(1.0, 0.95, 0.75), "does": "pulse", "frames": 2, "wave": Color(1.0, 0.98, 0.85, 0.6),
		"blurb": "Stuns everything near it every few seconds"},
	{"id": "gravity_well", "name": "Gravity Well", "kind": "trap", "solid": true,
		"color": Color(0.7, 0.5, 1.0), "does": "gravity_well", "frames": 2,
		"blurb": "Pulls enemies together every few seconds"},
	{"id": "explosive_barrel", "name": "Explosive Barrel", "kind": "trap", "solid": true,
		"color": Color(1.0, 0.4, 0.25), "does": "explosive_barrel", "frames": 2,
		"blurb": "Shoot it to set it off; refills each wave"},
	{"id": "claymore", "name": "Claymore", "kind": "trap", "solid": false,
		"color": Color(0.55, 0.65, 0.35), "does": "claymore", "frames": 8,
		"blurb": "One blast up the lane, then it rearms itself"},
	{"id": "bear_trap", "name": "Bear Trap", "kind": "trap", "solid": false,
		"color": Color(0.65, 0.6, 0.55), "does": "bear_trap", "frames": 4,
		"blurb": "Grabs one enemy and holds it, then resets"},
	{"id": "shredder", "name": "Shredder", "kind": "trap", "solid": false,
		"color": Color(0.8, 0.55, 0.35), "does": "shredder", "frames": 4,
		"blurb": "Saw blades that hurt more the longer an enemy stays"},
	{"id": "arc_fence", "name": "Arc Fence", "kind": "trap", "solid": true,
		"color": Color(0.5, 0.75, 1.0), "does": "arc_fence", "frames": 2, "head": 24.4,
		"blurb": "Two of them make an electric line between them"},
	{"id": "saw_rail", "name": "Saw Rail", "kind": "trap", "solid": false,
		"color": Color(0.8, 0.8, 0.85), "does": "saw_rail", "frames": 2,
		"blurb": "A saw that slides back and forth across the lane"},
	{"id": "breaching_charge", "name": "Breaching Charge", "kind": "trap", "solid": false,
		"color": Color(0.9, 0.55, 0.3), "does": "breaching_charge", "frames": 3,
		"blurb": "One huge blast under a group; you rearm it by hand"},
	{"id": "frost_rune", "name": "Frost Rune", "kind": "trap", "solid": false,
		"color": Color(0.55, 0.85, 1.0), "does": "frost_rune", "frames": 4,
		"blurb": "Slows whoever is on it more and more, then freezes them"},
	{"id": "blink_gate", "name": "Blink Gate", "kind": "trap", "solid": false,
		"color": Color(0.7, 0.4, 1.0), "does": "blink_gate", "frames": 6,
		"blurb": "Sends an enemy back to the start of the lane, once each"},
	{"id": "plague_pit", "name": "Plague Pit", "kind": "trap", "solid": false,
		"color": Color(0.6, 0.8, 0.25), "does": "floor_trap", "frames": 4,
		"blurb": "Poison that spreads when whoever has it dies"},
	{"id": "minefield", "name": "Minefield", "kind": "trap", "solid": false,
		"color": Color(0.7, 0.5, 0.3), "does": "minefield",
		"blurb": "Three mines that grow back one at a time"},
	{"id": "furnace_grate", "name": "Furnace Grate", "kind": "trap", "solid": false,
		"color": Color(1.0, 0.5, 0.2), "does": "floor_trap", "frames": 4,
		"blurb": "Sets enemies alight and makes every hit on them hurt more"},
	{"id": "smoke_vent", "name": "Smoke Vent", "kind": "trap", "solid": false,
		"color": Color(0.6, 0.62, 0.68), "does": "smoke_vent", "frames": 2, "gas": Color(0.62, 0.64, 0.7),
		"blurb": "Enemies in its smoke don't know where to go"},
	{"id": "lure_totem", "name": "Lure Totem", "kind": "support", "solid": true,
		"color": Color(1.0, 0.75, 0.3), "does": "lure_totem", "frames": 2,
		"blurb": "Draws enemies near it to attack it"},
	{"id": "repair_post", "name": "Repair Post", "kind": "support", "solid": true,
		"color": Color(0.4, 1.0, 0.6), "does": "repair_post", "frames": 2,
		"blurb": "Slowly mends defenses near it"},
	{"id": "spotter_post", "name": "Spotter Post", "kind": "support", "solid": true,
		"color": Color(1.0, 0.4, 0.3), "does": "spotter_post", "frames": 32, "head": 18.8, "tip": 8.4,
		"blurb": "Marks enemies so they take more damage from everyone"},
	{"id": "ammo_depot", "name": "Ammo Depot", "kind": "support", "solid": true,
		"color": Color(0.75, 0.7, 0.35), "does": "aura",
		"blurb": "Players near it fire faster"},
	{"id": "foxhole", "name": "Foxhole", "kind": "support", "solid": false,
		"color": Color(0.6, 0.5, 0.35), "does": "foxhole",
		"blurb": "A player standing in it takes fewer hits"},
	{"id": "rally_banner", "name": "Rally Banner", "kind": "support", "solid": true,
		"color": Color(0.75, 0.65, 0.3), "does": "aura", "frames": 4,
		"blurb": "Players and towers near it fire faster"},
	{"id": "magnet_post", "name": "Magnet Post", "kind": "support", "solid": true,
		"color": Color(0.9, 0.35, 0.35), "does": "magnet_post", "frames": 3,
		"blurb": "Pulls in resources, and sometimes finds an extra one"},
	{"id": "recycler", "name": "Recycler", "kind": "support", "solid": true,
		"color": Color(0.45, 0.8, 0.45), "does": "recycler", "frames": 3,
		"blurb": "Broken defenses near it cost half to rebuild"},
	{"id": "bounty_post", "name": "Bounty Post", "kind": "support", "solid": true,
		"color": Color(0.45, 0.85, 0.4), "does": "bounty_post", "frames": 2,
		"blurb": "Kills near it pay you extra, up to a limit each wave"},
	{"id": "flare_post", "name": "Flare Post", "kind": "support", "solid": true,
		"color": Color(1.0, 0.6, 0.3), "does": "aura", "frames": 4,
		"blurb": "Towers near it see further"},
	{"id": "generator", "name": "Generator", "kind": "support", "solid": true,
		"color": Color(0.95, 0.8, 0.3), "does": "aura", "frames": 4,
		"blurb": "Towers near it fire faster"},
	{"id": "shield_generator", "name": "Shield Generator", "kind": "support", "solid": true,
		"color": Color(0.45, 0.8, 1.0), "does": "shield_generator", "frames": 4,
		"blurb": "A bubble that stops bullets and grenades, till it's worn"},
	{"id": "close_quarters_post", "name": "Close Quarters Post", "kind": "support", "solid": true,
		"color": Color(1.0, 0.45, 0.3), "does": "close_quarters_post",
		"blurb": "Players near it hit harder while an enemy is close"},
	{"id": "hex_totem", "name": "Hex Totem", "kind": "support", "solid": true,
		"color": Color(0.7, 0.45, 0.95), "does": "hex_totem", "frames": 2,
		"blurb": "Turns the toughest enemy near it into a frog for a while"},
	{"id": "echo_stone", "name": "Echo Stone", "kind": "support", "solid": true,
		"color": Color(0.75, 0.55, 1.0), "does": "echo_stone", "frames": 2,
		"blurb": "Repeats every shot of the nearest tower at half strength"},
	{"id": "healing_station", "name": "Healing Station", "kind": "support", "solid": true,
		"color": Color(0.4, 1.0, 0.6), "does": "healing_station", "frames": 2,
		"blurb": "Heals a player near it half a heart now and then"},
	{"id": "stim_post", "name": "Stim Post", "kind": "support", "solid": true,
		"color": Color(0.4, 0.9, 0.95), "does": "aura", "frames": 2,
		"blurb": "Players near it move and shoot faster"},
	{"id": "revive_beacon", "name": "Revive Beacon", "kind": "support", "solid": true,
		"color": Color(0.55, 1.0, 0.75), "does": "revive_beacon", "frames": 2,
		"blurb": "Brings one fallen player back each wave"},
	{"id": "tracer_post", "name": "Tracer Post", "kind": "support", "solid": true,
		"color": Color(1.0, 0.5, 0.25), "does": "tracer_post", "frames": 2,
		"blurb": "Towers near it shoot whatever you're shooting"},
	{"id": "guardian_statue", "name": "Guardian Statue", "kind": "support", "solid": true,
		"color": Color(0.65, 0.75, 0.95), "does": "guardian_statue", "frames": 2,
		"blurb": "Takes half the damage meant for defenses near it"},
	{"id": "dash_pad", "name": "Dash Pad", "kind": "support", "solid": false,
		"color": Color(1.0, 0.85, 0.35), "does": "dash_pad", "frames": 4,
		"blurb": "A burst of speed, and your next swing hits harder"},
	{"id": "duel_banner", "name": "Duel Banner", "kind": "support", "solid": true,
		"color": Color(0.9, 0.25, 0.25), "does": "duel_banner", "frames": 4,
		"blurb": "The toughest enemy near it takes more from your swings"},
]

static var LIST: Array[Dictionary] = []
static var level_hp := 1.0
static var level_damage := 1.0
static var level_effect := 1.0
static var upgrade_cost := 1.0
## For whoever is editing the file.
static var problems := PackedStringArray()


static func _static_init() -> void:
	read_numbers()


## Every run starts with this, so changed numbers don't need a restart.
static func read_numbers(path := NUMBERS) -> void:
	problems.clear()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		_complain("line %d: %s" % [json.get_error_line() + 1, json.get_error_message()])
		if not LIST.is_empty():
			return
	var data: Dictionary = json.data if json.data is Dictionary else {}
	var numbers: Dictionary = data.get("defenses", {})
	var levels: Dictionary = data.get("levels", {})
	level_hp = levels.get("hp", 1.0)
	level_damage = levels.get("damage", 1.0)
	level_effect = levels.get("effect", 1.0)
	upgrade_cost = levels.get("upgrade_cost", 1.0)
	var ids := LOOKS.map(func(looks: Dictionary) -> String: return looks["id"])
	for id: String in numbers:
		if not id in ids:
			_complain("there is no defense called \"%s\"" % id)
	LIST.clear()
	for looks: Dictionary in LOOKS:
		var id: String = looks["id"]
		var item := {"cost": 0, "hp": 0}
		item.merge(looks)
		if not numbers.has(id):
			_complain("nothing about \"%s\"" % id)
		var own: Dictionary = numbers.get(id, {})
		for key: String in own:
			if not data.get("_help", {}).has(key):
				_complain("%s: there is no \"%s\"" % [id, key])
			elif (own[key] is Dictionary) != (key in ["dot", "burns"]) or own[key] is String:
				_complain("%s: \"%s\" should be a number" % [id, key])
			else:
				item[key] = _whole(own[key])
		LIST.append(item)


static func _complain(what: String) -> void:
	problems.append("%s: %s" % [NUMBERS.get_file(), what])
	push_warning(problems[-1])


# JSON has only one kind of number, and "30.0" is no way to show a price.
static func _whole(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: String in value:
			out[key] = _whole(value[key])
		return out
	return int(value) if value is float and value == floorf(value) else value


static func make(item: Dictionary) -> Node:
	var does: String = item.get("does", "")
	# Loaded, not preloaded: the scripts preload this one.
	return load("res://game/siege/siege_defense.gd" if does == "" else "res://game/siege/defenses/%s.gd" % does).new()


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


static func price(item: Dictionary, level: int) -> int:
	if level <= 0:
		return int(item["cost"])
	return roundi(item["cost"] * upgrade_cost * level)


static func engineering_power(engineering: float) -> float:
	return pow(2.0, clampf(engineering, -100.0, 100.0) / 100.0)


static func wave_damage(enemy_health_mult: float) -> float:
	return 1.0 + WAVE_DAMAGE * maxf(enemy_health_mult - 1.0, 0.0)
