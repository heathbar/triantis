extends RefCounted
## Helpful modifiers cut the score multiplier by a share rather than subtracting
## from it, so no mix gets to 0. In a squads game the host's picks go to everyone
## as the game starts.

const ICON_DIR := "res://assets/ui/modifiers/%s.png"

const LIST := [
	{"id": "champions", "name": "Champions", "score": 0.2,
		"blurb": "More elites: about 1 in 15 more enemies spawn as an elite, bosses' adds too."},
	{"id": "riptide", "name": "Riptide", "score": 0.25,
		"blurb": "The tide moves 25% faster, and its enemies come just as fast."},
	{"id": "ambush", "name": "Ambush", "score": 0.2,
		"blurb": "More enemies come from behind and through doors, and doors give less warning."},
	{"id": "tyrants", "name": "Tyrants", "score": 0.25,
		"blurb": "Bosses have 40% more health, and rain mortar shells on the room."},
	{"id": "glass_heart", "name": "Glass Heart", "score": 0.3,
		"blurb": "Everyone starts with one heart fewer (never below one)."},
	{"id": "horde", "name": "Horde", "score": 0.15,
		"blurb": "25% more enemies, in chapters and boss fights."},
	{"id": "ironhide", "name": "Ironhide", "score": 0.2,
		"blurb": "Enemies have 25% more health."},
	{"id": "famine", "name": "Famine", "score": 0.25,
		"blurb": "Enemies drop 30% fewer resources."},
	{"id": "lionheart", "name": "Lionheart", "score": -0.75,
		"blurb": "Everyone starts with 3 extra hearts."},
	{"id": "bounty", "name": "Bounty", "score": -0.5,
		"blurb": "Everything drops twice as many resources."},
]

const ELITE_CHANCE_BONUS := 1.0 / 15.0
const TIDE_SPEED_MULT := 1.25
const AMBUSH_BEHIND_SHARE := 0.4
const AMBUSH_DOOR_SHARE := 0.4
const AMBUSH_DOOR_WARNING := 0.5
const BOSS_HEALTH_MULT := 1.4
const HEARTS_LOST := 1
const ENEMY_COUNT_MULT := 1.25
const ENEMY_HEALTH_MULT := 1.25
const DROP_KEEP_CHANCE := 0.7
const HEARTS_ADDED := 3
const DROP_MULT := 2


static func find(id: String) -> Dictionary:
	for m: Dictionary in LIST:
		if m["id"] == id:
			return m
	return {}


static func icon(id: String) -> Texture2D:
	var path := ICON_DIR % id
	return load(path) if ResourceLoader.exists(path) else null


static func is_on(id: String) -> bool:
	return id in Global.current_modifiers()


static func score_multiplier(ids: Array) -> float:
	var total := 1.0
	var kept := 1.0
	for id in ids:
		var score := float(find(str(id)).get("score", 0.0))
		if score < 0.0:
			kept *= 1.0 + score
		else:
			total += score
	return total * kept


static func multiplier_text(mult: float) -> String:
	return "x%.2f" % mult


static func names(ids: Array) -> String:
	var parts := PackedStringArray()
	for m: Dictionary in LIST:
		if m["id"] in ids:
			parts.append(m["name"])
	return ", ".join(parts)


static func page_unlocked() -> bool:
	return Global.profiles.anyone_has("campaign_cleared") or Global.sandbox_enabled()
