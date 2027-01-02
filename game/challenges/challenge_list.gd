extends RefCounted

const CharacterClasses := preload("res://game/player/character_classes.gd")

const SECTIONS := ["Basics", "Class Signatures", "Kit Challenges", "Feats", "Bosses", "Diplomas", "Team Play", "Extras"]

const DIPLOMA_CLASSES := ["soldier", "scavenger", "sniper", "engineer", "brawler", "mage",
	"medic", "gunner", "tank", "duelist"]

const LIST := [
	{"id": "full_roster", "name": "Full Roster", "section": "Diplomas",
		"text": "Earn all ten class diplomas."},

	{"id": "shish_kebab", "name": "Shish Kebab", "section": "Basics",
		"text": "Kill 4 enemies with one shot."},
	{"id": "lawnmower", "name": "Lawnmower", "section": "Basics",
		"text": "Kill 4 enemies with one melee swing."},
	{"id": "band_aid_budget", "name": "Band-Aid Budget", "section": "Basics", "goal": 100, "per": 2,
		"text": "Heal 50 hearts over all your games, your own or anyone else's."},
	{"id": "zoomies", "name": "Zoomies", "section": "Basics",
		"text": "Reach +100 speed."},
	{"id": "wet_tissue", "name": "Unencumbered. Unforgiving.", "section": "Basics",
		"text": "Reach -100 armor."},
	{"id": "repulsive", "name": "Repulsive", "section": "Basics",
		"text": "Reach +100 knockback."},
	{"id": "pest_control", "name": "Pest Control", "section": "Basics", "goal": 10000, "bar": true,
		"text": "Kill 10,000 enemies over all your games."},
	{"id": "brand_loyalty", "name": "Brand Loyalty", "section": "Basics", "goal": 100000, "bar": true,
		"text": "Spend 100,000 resources in the shop over all your games."},
	{"id": "retail_therapy", "name": "Retail Therapy", "section": "Basics",
		"text": "Spend 1,000 resources in one shop visit."},

	{"id": "danger_close", "name": "Danger Close", "section": "Class Signatures", "class": "soldier",
		"text": "As the Soldier, kill 8 enemies with one Air Strike."},
	{"id": "hoover", "name": "Hoover", "section": "Class Signatures", "class": "scavenger",
		"text": "As the Scavenger, pick up 25 resources within 1 second."},
	{"id": "trick_shot", "name": "Trick Shot", "section": "Class Signatures", "class": "sniper",
		"text": "As the Sniper, kill an enemy with a shot that has bounced 3 times (Ricochet III)."},
	{"id": "middle_management", "name": "Middle Management", "section": "Class Signatures",
		"class": "engineer",
		"text": "As the Engineer, have your turrets kill 25 enemies in one wave or chapter."},
	{"id": "bouncer", "name": "Bouncer", "section": "Class Signatures", "class": "brawler",
		"text": "As the Breacher, shove 25 different enemies with your Riot Shield in one wave or chapter."},
	{"id": "crowd_surfer", "name": "Crowd Surfer", "section": "Class Signatures", "class": "mage",
		"text": "As the Mage, hit 12 enemies with one Arcane Orb."},
	{"id": "lullaby", "name": "Lullaby", "section": "Class Signatures", "class": "medic",
		"text": "As the Medic, have 5 enemies asleep at once (Anesthesia)."},
	{"id": "friendly_fire", "name": "Friendly Fire", "section": "Class Signatures", "class": "medic",
		"text": "As the Medic, heal someone by shooting them (Triage)."},
	{"id": "dont_let_go", "name": "Don't Let Go", "section": "Class Signatures", "class": "gunner",
		"text": "As the Gunner, kill 100 enemies without letting go of the trigger."},
	{"id": "flashover", "name": "Flashover", "section": "Class Signatures", "class": "tank",
		"text": "As the Tank, kill 8 enemies within 4 s of catching them in one Afterburner vent."},
	{"id": "en_garde", "name": "En Garde", "section": "Class Signatures", "class": "duelist",
		"text": "As the Duelist, block 10 hits with Riposte in one wave or chapter."},

	{"id": "kit_crash_test", "name": "Crash Test", "section": "Kit Challenges", "class": "soldier",
		"text": "With Booby Trap, kill 8 enemies with one exploding Decoy."},
	{"id": "kit_penny_pincher", "name": "Penny Pincher", "section": "Kit Challenges", "class": "scavenger",
		"text": "With Tightwad, beat the Lighthouse having not spent any money at the stores in act 2."},
	{"id": "kit_steady_hands", "name": "Steady Hands", "section": "Kit Challenges", "class": "sniper",
		"text": "With Marksman, hit with 25 shots in a row. (Shots at bosses don't count.)"},
	{"id": "kit_delegating", "name": "Delegating", "section": "Kit Challenges", "class": "engineer",
		"text": "With Two for One, your turrets kill 30 in a chapter, and more than you do."},
	{"id": "kit_full_house", "name": "Full House", "section": "Kit Challenges", "class": "brawler",
		"text": "With Both Barrels, kill 6 enemies with one shot."},
	{"id": "kit_critical_mass", "name": "Critical Mass", "section": "Kit Challenges", "class": "mage",
		"text": "With Fireball, kill 8 enemies with one fireball."},
	{"id": "kit_quarantine", "name": "Quarantine", "section": "Kit Challenges", "class": "medic",
		"text": "With Plague Doctor, kill 10 enemies with one bubble's poison."},
	{"id": "kit_running_hot", "name": "Running Hot", "section": "Kit Challenges", "class": "gunner",
		"text": "With Redline, kill 30 enemies above three-quarters heat without overheating."},
	{"id": "kit_signed_for", "name": "Signed For", "section": "Kit Challenges", "class": "tank",
		"text": "With Special Delivery, stun 8 enemies with one landing."},
	{"id": "kit_touche", "name": "Touché", "section": "Kit Challenges", "class": "duelist",
		"text": "With Fencer, kill 3 elites with the rapier without being hit."},

	{"id": "defused", "name": "Defused", "section": "Feats",
		"text": "Kill 5 bombers with melee in one run. (A melee kill spares you from the blast.)"},
	{"id": "chain_reaction", "name": "Chain Reaction", "section": "Feats",
		"text": "Set off a bomber whose blast sets off 3 more bombers."},
	{"id": "regicide", "name": "Regicide", "section": "Feats",
		"text": "Kill 3 crowned elites within 5 seconds."},
	{"id": "too_slow", "name": "Too Slow", "section": "Feats",
		"text": "Kill a shooter while it's dodging."},
	{"id": "matador", "name": "Matador", "section": "Feats",
		"text": "Kill a charger with melee while it's charging."},
	{"id": "splitsville", "name": "Splitsville", "section": "Feats",
		"text": "Kill a splitter, then every one of its pieces within 2 seconds."},
	{"id": "untouchable", "name": "Untouchable", "section": "Feats",
		"text": "Get through a Campaign chapter, or an arena wave from wave 10 on, without taking damage."},
	{"id": "close_shave", "name": "Close Shave", "section": "Feats",
		"text": "Beat a boss with half a heart left."},
	{"id": "clutch", "name": "Clutch", "section": "Feats",
		"text": "Finish off a boss during its enrage rampage."},
	{"id": "express_delivery", "name": "Express Delivery", "section": "Feats",
		"text": "Kill a boss in half its enrage time."},
	{"id": "shiny", "name": "Shiny", "section": "Feats",
		"text": "Own a Mythic weapon."},
	{"id": "bullet_hose", "name": "Bullet Hose", "section": "Feats",
		"text": "Fire a Minigun 60 times in one second."},
	{"id": "air_traffic_control", "name": "Air Traffic Control", "section": "Feats",
		"text": "Have 8 of your Drones flying at once."},

	{"id": "whack_a_mole", "name": "Whack-a-Mole", "section": "Bosses",
		"text": "Finish the Great Mole with a melee hit."},
	{"id": "fin_ished", "name": "Fin-ished", "section": "Bosses",
		"text": "Kill 3 of the Lighthouse's sharks mid-leap in one fight."},
	{"id": "road_rules", "name": "Road Rules", "section": "Bosses",
		"text": "Beat the Crusher without anyone in your squad getting run over."},
	{"id": "safecracker", "name": "Safecracker", "section": "Bosses",
		"text": "Crack the Vault's keypad without touching a laser."},
	{"id": "youre_welcome", "name": "You're Welcome", "section": "Bosses",
		"text": "Read the thank-you note: beat the game for the first time."},

	{"id": "back_on_your_feet", "name": "Back on Your Feet", "section": "Team Play",
		"text": "Revive a downed player."},
	{"id": "good_samaritan", "name": "Good Samaritan", "section": "Team Play",
		"text": "Revive a player from a rival squad."},
	{"id": "lifeguard", "name": "Lifeguard", "section": "Team Play",
		"text": "Revive 3 players in one wave or chapter."},
	{"id": "nine_lives", "name": "Nine Lives", "section": "Team Play", "goal": 9,
		"text": "Get revived 9 times over all your games."},
	{"id": "secret_santa", "name": "Secret Santa", "section": "Team Play",
		"text": "Buy a Gift."},
	{"id": "air_mail", "name": "Air Mail", "section": "Team Play",
		"text": "Kill an enemy in another squad's lane with an Airstrike pad."},
	{"id": "last_one_standing", "name": "Last One Standing", "section": "Team Play",
		"text": "Be the only one of your team still up when a wave, chapter or boss fight ends."},
	{"id": "conscientious_objector", "name": "Conscientious Objector", "section": "Team Play",
		"secret": true,
		"text": "Get through a whole wave or chapter without killing anything while your team does the work."},

	{"id": "spare_tire", "name": "Spare Tire", "section": "Extras", "secret": true,
		"text": "Get hit by one of the Crusher's flying wheels."},
	{"id": "read_the_manual", "name": "Read the Manual", "section": "Extras",
		"text": "Finish the Tutorial."},
	{"id": "left_behind", "name": "Left Behind", "section": "Extras",
		"text": "Get knocked out by the Campaign's tide."},
]

static var _all: Array = []
static var _by_id := {}


static func all() -> Array:
	if _all.is_empty():
		var entries := []
		for class_id: String in DIPLOMA_CLASSES:
			var class_name_text: String = CharacterClasses.get_class_data(class_id)["name"]
			entries.append({"id": diploma_id(class_id), "name": "%s Diploma" % class_name_text,
				"section": "Diplomas", "class": class_id,
				"text": "Beat the game as the %s: the whole Campaign, or all 20 arena waves." % class_name_text})
		entries.append_array(LIST)
		for section: String in SECTIONS:
			for entry: Dictionary in entries:
				if entry["section"] == section:
					_all.append(entry)
		for entry: Dictionary in _all:
			_by_id[entry["id"]] = entry
	return _all


static func find(id: String) -> Dictionary:
	all()
	return _by_id.get(id, {})


static func diploma_id(class_id: String) -> String:
	return "diploma_" + class_id
