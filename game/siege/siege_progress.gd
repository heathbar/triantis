extends RefCounted

const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")

const XP_KEY := "siege_xp_%s"
const STARTERS := 2
const WAVE_XP := 10
const WAVE_XP_STEP := 2
const WIN_XP := 100
const RANK_XP := 40

# A wall and a tower first, then what suits the class.
const ORDER := {
	"soldier": ["wall", "gun_turret", "razor_wire", "grenade_launcher", "lure_totem",
		"suppressor", "claymore", "foxhole", "ap_cannon", "rally_banner"],
	"scavenger": ["scrap_heap", "scrap_slinger", "goo_pool", "caltrops", "junkyard_dog",
		"magnet_post", "bear_trap", "shredder", "recycler", "bounty_post"],
	"sniper": ["stake_wall", "marksman_tower", "mortar", "spotter_post", "deadfall_pit",
		"ricochet_tower", "drone_perch", "flare_post", "ballista", "laser_tower"],
	"engineer": ["piston_wall", "gun_turret", "repair_post", "tesla_coil", "conveyor_belt",
		"generator", "arc_fence", "saw_rail", "shield_generator", "missile_rack"],
	"brawler": ["spike_wall", "scattergun", "springboard", "flame_turret", "flashbang_post",
		"powder_wall", "breaching_charge", "riot_screen", "close_quarters_post", "flak_gun"],
	"mage": ["crystal_wall", "orb_spire", "gravity_well", "freeze_pylon", "storm_obelisk",
		"frost_rune", "prism", "hex_totem", "blink_gate", "echo_stone"],
	"medic": ["hazard_wall", "dart_turret", "repair_post", "sleep_gas_vent", "tesla_coil",
		"healing_station", "plague_pit", "stim_post", "leech_coil", "revive_beacon"],
	"gunner": ["gun_slit_wall", "minigun_nest", "mortar", "explosive_barrel", "ammo_depot",
		"minefield", "bulldozer_cannon", "tracer_post", "napalm_mortar", "mounted_gun"],
	"tank": ["iron_bulwark", "flame_turret", "lure_totem", "pounder", "tar_pit",
		"chain_winch", "furnace_grate", "guardian_statue", "wrecking_ball", "boulder_chute"],
	"duelist": ["riposte_wall", "blade_spinner", "spike_trap", "razor_grass", "wind_tower",
		"dash_pad", "smoke_vent", "executioner", "shadow_double", "duel_banner"],
}

# A guest's last until the game closes, as their challenges do.
static var _guest_xp := {}


static func wave_xp(wave_number: int) -> int:
	return WAVE_XP + WAVE_XP_STEP * wave_number


static func max_rank(class_id: String) -> int:
	return order(class_id).size() - STARTERS + 1


static func xp_for_rank(rank: int) -> int:
	@warning_ignore("integer_division")
	return RANK_XP * rank * (rank - 1) / 2


static func rank_at(xp: int, class_id: String) -> int:
	var rank := 1
	while rank < max_rank(class_id) and xp >= xp_for_rank(rank + 1):
		rank += 1
	return rank


static func is_guest(profile: String) -> bool:
	return not Global.profiles.has_profile(profile)


static func xp_of(profile: String, slot: int, class_id: String) -> int:
	if is_guest(profile):
		return int(_guest_xp.get([slot, class_id], 0))
	return int(Global.profiles.get_value(profile, XP_KEY % class_id, 0))


static func add_xp(profile: String, slot: int, class_id: String, amount: int) -> void:
	var xp := xp_of(profile, slot, class_id) + amount
	if is_guest(profile):
		_guest_xp[[slot, class_id]] = xp
	else:
		Global.profiles.set_value(profile, XP_KEY % class_id, xp)


static func reset_guests() -> void:
	_guest_xp.clear()


# The sandbox class is for testing, so it has everything and earns nothing.
static func has_ranks(class_id: String) -> bool:
	return ORDER.has(class_id)


static func order(class_id: String) -> Array:
	if not has_ranks(class_id):
		return SiegeDefenses.LIST
	return ORDER[class_id].map(SiegeDefenses.find)


static func unlocked(class_id: String, rank: int) -> Array:
	var all := order(class_id)
	return all.slice(0, STARTERS + rank - 1) if has_ranks(class_id) else all


static func row(player: Node, xp_before: int) -> Dictionary:
	var xp := xp_of(player.profile_id, player.player_index, player.class_id)
	return {
		"label": player.display_name(),
		"slot": player.player_index,
		"color": player.color,
		"class": player.class_id,
		"guest": is_guest(player.profile_id),
		"xp": xp,
		"xp_before": xp_before,
	}
