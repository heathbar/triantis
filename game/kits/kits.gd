extends RefCounted
# docs/alternate-kits.md has the design and the reasons. "mods" changes the
# Class Mods that would undo a kit's cost, or that its item can't use as they
# are.

const CharacterClasses := preload("res://game/player/character_classes.gd")

const STANDARD := ""
# One shared dictionary: ClassMod's cache tells changes apart by identity.
const NO_CHANGES := {}

const KITS := {
	"soldier": [
		{"id": "booby_trap", "name": "Booby Trap", "equipment": "booby_trap",
			"challenge": "kit_crash_test",
			"text": "Your Decoy blows up when it breaks or runs out, but it's gone in 3 hits"},
		{"id": "one_two", "name": "One-Two",
			"perks": {"gun_damage": 8.0 / 9.0, "loaded_shots": 5, "loaded_bonus": 1.35, "swing_after": 10},
			"text": "Knife hits charge your shots, and shots that hit charge your knife"},
		{"id": "standard_bearer", "name": "Standard Bearer", "equipment": "battle_standard",
			"text": "Plant a flag: everyone near it attacks faster and takes fewer hits"},
	],
	"scavenger": [
		{"id": "tightwad", "name": "Tightwad", "challenge": "kit_penny_pincher",
			"perks": {"tightwad": 20.0},
			"text": "Full pockets make you attack faster, empty ones slower"},
		{"id": "smash_and_grab", "name": "Smash and Grab", "equipment": "grab_pack",
			"text": "Your dash pulls in the resources near it, but it's shorter and harmless"},
		{"id": "prospector", "name": "Prospector", "melee": "scrap_pickaxe",
			"perks": {"mine_enemy": 5, "mine_boss": 10},
			"text": "A pickaxe that knocks resources out of Brutes, elites and bosses",
			"mods": {"clearcut": [
				{"arc": 180.0, "text": "The pickaxe sweeps a half circle in front of you."},
				{"arc": 180.0, "text": "The pickaxe sweeps a half circle in front of you and reaches 10% further."},
				{"arc": 180.0, "text": "The pickaxe sweeps a half circle in front of you and reaches 10% further, and melee kills always drop an extra resource."},
			]}},
	],
	"sniper": [
		{"id": "marksman", "name": "Marksman", "gun": "scrap_marksman_rifle",
			"challenge": "kit_steady_hands",
			"text": "A lighter rifle: faster, but weaker shots and a shorter reach",
			"mods": {"spotter": [
				{"secs": 1.5, "text": "Hits mark enemies for 1.5 s: they take +25% damage from everyone, other squads too."},
				{"secs": 2.5, "text": "Hits mark enemies for 2.5 s: they take +50% damage from everyone, other squads too."},
				{"secs": 2.5, "text": "Hits mark enemies for 2.5 s (+50% damage from everyone). A marked enemy that dies passes its mark to nearby enemies."},
			]}},
		{"id": "crossbow", "name": "Crossbow", "gun": "scrap_crossbow",
			"text": "Slow bolts throw back whatever survives them, and pin it to walls"},
		{"id": "ghillie_suit", "name": "Ghillie Suit", "equipment": "ghillie_suit",
			"text": "Hide for up to 8 seconds. Your first shot ends it and does 2.5x damage"},
	],
	"engineer": [
		{"id": "two_for_one", "name": "Two for One", "equipment": "mini_turret",
			"challenge": "kit_delegating",
			"text": "Small, half-strength turrets, twice as often, but they can't be moved",
			"mods": {
				"torque": [{}, {}, {"pickup_cd": 0.15,
					"text": "The wrench swings all the way round and reaches 40% further, and each resource you pick up takes 0.15 s off your equipment's cooldown."}],
				"overclock": [
					{"per_swing": 0.25, "text": "Each swing that lands takes 0.25 s off your equipment's cooldown."},
					{"per_swing": 0.4, "text": "Each swing that lands takes 0.4 s off your equipment's cooldown."},
					{"per_swing": 0.4, "text": "Each swing that lands takes 0.4 s off your equipment's cooldown, and using your equipment makes your next 3 swings do double damage."},
				]}},
		{"id": "percussive_maintenance", "name": "Percussive Maintenance",
			"perks": {"hurry_secs": 4.0},
			"tuning": {"turret": {"interval": 1.0 / 0.7}, "tesla_coil": {"interval": 1.0 / 0.7}},
			"text": "Hit your turret to make it fire twice as fast. Left alone, it's slower"},
		{"id": "live_wire", "name": "Live Wire", "equipment": "live_wire",
			"text": "Set two posts. The wire between them shocks and stops enemies"},
	],
	"brawler": [
		{"id": "both_barrels", "name": "Both Barrels", "gun": "scrap_double_barrel",
			"challenge": "kit_full_house",
			"text": "Ten pellets and a big kick, but twice the wait between shots",
			"mods": {
				"pump": [{}, {}, {"cut_hits": 8,
					"text": "A shot that kills or lands 8 or more pellets cuts 50% off the wait before your next shot."}],
				"stockbash": [{},
					{"reload_share": 0.5, "text": "Melee hits push enemies back, stun them for 0.4 s and cut half the wait before your next shot."},
					{"reload_share": 0.5, "text": "Melee hits push back, stun for 0.4 s and cut half the wait before your next shot, which does +50% damage."},
				]}},
		{"id": "door_kicker", "name": "Door Kicker", "equipment": "breaching_shield",
			"text": "Charge behind your shield. Enemies you drive into a wall are stunned"},
		{"id": "flash_and_clear", "name": "Flash and Clear", "equipment": "flashbang",
			"text": "Throw a flashbang that stuns everything near it, but does no damage"},
	],
	"mage": [
		{"id": "fireball", "name": "Fireball", "gun": "scrap_fire_staff",
			"challenge": "kit_critical_mass",
			"text": "Fireballs explode on the first enemy. Ranged Dmg makes the blast bigger",
			"mods": {
				"void": [{},
					{"feed_next": true, "feed_slow": 0.0, "text": "Fireballs drag enemies harder. Each enemy a fireball kills (up to 10) feeds your next one: its blast hits 10% harder and slightly wider."},
					{"feed_next": true, "feed_slow": 0.0, "text": "As Void II, and where a fireball explodes it leaves a vortex that drags in everything nearby for 1.5 s, then collapses as hard as the blast."},
				],
				"focus": [{}, {}, {"pop_first": false, "wide": 1.25,
					"text": "The enemy each fireball hits takes +100% damage from the hit, fireballs fly 25% faster, and their blast is 25% wider."}],
			}},
		{"id": "round_trip", "name": "Round Trip", "gun": "scrap_echo_staff",
			"text": "Weaker orbs that come back to you, hitting everything again on the way",
			"mods": {
				"void": [
					{"text": "Your orbs drag nearby enemies into their path on the way out."},
					{"text": "Orbs drag enemies harder on the way out. Each enemy an orb kills feeds it (up to 10): it grows and slows, and its pop hits 10% harder and slightly wider."},
					{"text": "As Void II, and where an orb turns round it leaves a vortex that drags in everything nearby for 1.5 s, then collapses as hard as the pop."},
				]}},
		{"id": "smoke_and_mirrors", "name": "Smoke and Mirrors", "equipment": "mirror_image",
			"text": "Blink through enemies and leave a double of yourself to draw them off"},
	],
	"medic": [
		{"id": "plague_doctor", "name": "Plague Doctor", "equipment": "plague_bubble",
			"challenge": "kit_quarantine",
			"text": "Your Healing Bubble poisons enemies, but it's smaller and heals half as fast"},
		{"id": "bonesaw", "name": "Bonesaw", "melee": "scrap_bonesaw",
			"attributes": {"melee_damage": 35, "ranged_damage": -15},
			"perks": {"gun_range": 0.625, "saw_kills": 20},
			"text": "A fast saw that heals someone every 20 kills. Your Pistol is weaker"},
		{"id": "house_call", "name": "House Call", "equipment": "bubble_grenade",
			"text": "Throw your Healing Bubble. It's smaller and doesn't last as long"},
	],
	"gunner": [
		{"id": "redline", "name": "Redline", "gun": "scrap_redline_minigun",
			"challenge": "kit_running_hot",
			"text": "A hot gun hits harder, but overheating locks it for longer"},
		{"id": "daisy_chain", "name": "Daisy Chain", "equipment": "daisy_chain",
			"text": "Lay three small mines in a row. When one goes off, they all do"},
		{"id": "coolant_flush", "name": "Coolant Flush", "equipment": "coolant_flush",
			"text": "Your gun can't overheat for 4 s, and steam pushes enemies back"},
	],
	"tank": [
		{"id": "special_delivery", "name": "Special Delivery", "equipment": "grapple_hook",
			"challenge": "kit_signed_for",
			"text": "The hook pulls you to the enemy, and your landing stuns"},
		{"id": "ball_and_chain", "name": "Ball and Chain", "melee": "scrap_ball_and_chain",
			"text": "Reaches much further, but only hits hard at the far end of the swing",
			"mods": {"wideswing": [{},
				{"reach": 1.2, "text": "Swings go all the way round and reach 20% further."},
				{"reach": 1.2, "text": "Swings go all the way round and reach 20% further, and hits pull enemies a little toward you."},
			]}},
		{"id": "scorched_earth", "name": "Scorched Earth", "gun": "scrap_napalm_thrower",
			"text": "Flames set the ground on fire where they land, but overheat sooner"},
	],
	"duelist": [
		{"id": "fencer", "name": "Fencer", "melee": "scrap_rapier",
			"challenge": "kit_touche",
			"text": "A rapier: long, hard thrusts that only hit what's right in front of you",
			"mods": {
				"whirlwind": [
					{"arc": 180.0, "text": "The rapier sweeps a half circle in front of you."},
					{"arc": 180.0, "text": "The rapier sweeps a half circle in front of you and reaches 40% further."},
					{"arc": 180.0, "text": "The rapier sweeps a half circle in front of you, reaches 40% further, and each sweep hits a second time."},
				],
				"deadeye": [{}, {}, {"text": "Hits mark enemies for 5 s (+50% damage from everyone), and a rapier hit on a marked enemy does double damage and uses up the mark."}],
			}},
		{"id": "pocketful_of_knives", "name": "Pocketful of Knives", "gun": "scrap_throwing_knives",
			"text": "Throw three knives. Each one stuck in an enemy adds to your next Katana hit"},
		{"id": "killing_spree", "name": "Killing Spree", "equipment": "bloodlust_shot",
			"text": "A short, weaker Adrenaline Shot that every melee kill makes last longer"},
	],
}


static func of_class(class_id: String) -> Array:
	return KITS.get(class_id, [])


static func find(class_id: String, kit_id: String) -> Dictionary:
	for kit: Dictionary in of_class(class_id):
		if kit["id"] == kit_id:
			return kit
	return {}


static func kit_name(class_id: String, kit_id: String) -> String:
	return find(class_id, kit_id).get("name", "Standard")


static func loadout(class_id: String, kit_id: String) -> Dictionary:
	var out := {}
	var kit := find(class_id, kit_id)
	for slot in ["gun", "melee", "equipment"]:
		if kit.has(slot):
			out[slot] = kit[slot]
	return out


static func attributes(class_id: String, kit_id: String) -> Dictionary:
	return find(class_id, kit_id).get("attributes", {})


static func tuning(player: Node) -> Dictionary:
	return find(player.class_id, player.kit).get("tuning", {})


static func perk(player: Node, id: String, default := 0.0) -> float:
	return float(find(player.class_id, player.kit).get("perks", {}).get(id, default))


# Equipment can be swapped in the shop, and then the kit's changes to Class
# Mods have nothing left to make up for.
static func mod_changes(player: Node) -> Dictionary:
	if player.kit == STANDARD:
		return NO_CHANGES
	var kit := find(player.class_id, player.kit)
	if kit.has("equipment") and player.equipment_id != kit["equipment"]:
		return NO_CHANGES
	return kit.get("mods", NO_CHANGES)
