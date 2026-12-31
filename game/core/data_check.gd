extends RefCounted
## Checks the game's hand-written data tables (guns, melee weapons, equipment,
## shop items, classes, characters, bosses, objectives, the standard run,
## Class Mod trees, challenges, Campaign modifiers and BraidTuning's tables)
## for the mistakes a typo makes: a missing or misspelled key, an id that
## names nothing, a script path that doesn't exist. They're plain
## Dictionaries, so nothing else catches those until the game trips over
## them mid-run.
##
## Global runs this at startup when playing from the editor and reports each
## problem with push_error; tests/test_data.gd runs it too.

const Guns := preload("res://game/weapons/guns.gd")
const Melee := preload("res://game/weapons/melee.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Items := preload("res://game/items/items.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")
const ClassMod := preload("res://game/class_mods/class_mod.gd")
const ChallengeList := preload("res://game/challenges/challenge_list.gd")
const BraidModifiers := preload("res://game/braid/braid_modifiers.gd")
const BraidTuning := preload("res://game/braid/braid_tuning.gd")
const STANDARD_RUN := "res://balance/waves/standard_run.tres"

## Keys every entry of each table must have, and the type of their values
## (TYPE_FLOAT also accepts ints).
const GUN_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "type": TYPE_STRING,
	"cost": TYPE_FLOAT, "damage": TYPE_FLOAT, "interval": TYPE_FLOAT, "range": TYPE_FLOAT}
const MELEE_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "type": TYPE_STRING,
	"cost": TYPE_FLOAT, "damage": TYPE_FLOAT, "interval": TYPE_FLOAT, "range": TYPE_FLOAT,
	"arc": TYPE_FLOAT}
const EQUIPMENT_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "cost": TYPE_FLOAT,
	"blurb": TYPE_STRING}
const ITEM_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "cost": TYPE_FLOAT,
	"effects": TYPE_DICTIONARY}
const CLASS_KEYS := {"name": TYPE_STRING, "gun": TYPE_STRING, "melee": TYPE_STRING,
	"attributes": TYPE_DICTIONARY}
const BOSS_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "epithet": TYPE_STRING,
	"color": TYPE_COLOR, "script": TYPE_STRING, "summary": TYPE_STRING}
const OBJECTIVE_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "color": TYPE_COLOR,
	"script": TYPE_STRING, "summary": TYPE_STRING}
const CLASS_MOD_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "mechanic": TYPE_STRING,
	"stages": TYPE_ARRAY}
const CHALLENGE_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "section": TYPE_STRING,
	"text": TYPE_STRING}
const MODIFIER_KEYS := {"id": TYPE_STRING, "name": TYPE_STRING, "score": TYPE_FLOAT,
	"blurb": TYPE_STRING}


## Every problem found, as readable lines ([] if the data is fine).
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var attribute_ids := {}
	for attr: Dictionary in CharacterClasses.ATTRIBUTES:
		attribute_ids[attr["id"]] = true

	_check_table(out, "Guns", Guns.LIST, GUN_KEYS)
	_check_positive(out, "Guns", Guns.LIST, ["damage", "interval", "range"])
	for type: Dictionary in Guns.TYPES:
		if not PlayerGun.TEXTURES.has(type.get("id", "")):
			out.append("Gun type %s: no image in PlayerGun.TEXTURES (it draws as a %s)" % [
				type.get("id", "?"), PlayerGun.DEFAULT_TYPE])
		if not PlayerGun.SHOT_SOUNDS.has(type.get("id", "")):
			out.append("Gun type %s: no sound in PlayerGun.SHOT_SOUNDS (it sounds like a %s)" % [
				type.get("id", "?"), PlayerGun.DEFAULT_TYPE])
	_check_table(out, "Melee", Melee.LIST, MELEE_KEYS)
	_check_positive(out, "Melee", Melee.LIST, ["damage", "interval", "range"])
	_check_table(out, "Equipment", Equipment.LIST, EQUIPMENT_KEYS)
	for item: Dictionary in Equipment.LIST:
		if not Equipment.SCRIPTS.has(item.get("id", "")):
			out.append("Equipment %s: no script in Equipment.SCRIPTS" % item.get("id", "?"))

	_check_table(out, "Items", Items.all(), ITEM_KEYS)
	for item: Dictionary in Items.all():
		var id: String = item.get("id", "?")
		for key: String in item.get("effects", {}):
			if not attribute_ids.has(key):
				out.append("Item %s: effect \"%s\" isn't an attribute" % [id, key])
		if item.has("equipment") and Equipment.find(item["equipment"]).is_empty():
			out.append("Item %s: no equipment \"%s\"" % [id, item["equipment"]])

	for class_id: String in CharacterClasses.CLASSES:
		var data: Dictionary = CharacterClasses.CLASSES[class_id]
		_check_keys(out, "Class %s" % class_id, data, CLASS_KEYS)
		for key: String in data.get("attributes", {}):
			if not attribute_ids.has(key):
				out.append("Class %s: attribute \"%s\" doesn't exist" % [class_id, key])
		if Guns.find(data.get("gun", "")).is_empty():
			out.append("Class %s: no gun \"%s\"" % [class_id, data.get("gun", "")])
		if Melee.find(data.get("melee", "")).is_empty():
			out.append("Class %s: no melee weapon \"%s\"" % [class_id, data.get("melee", "")])
		var equipment: String = data.get("equipment", "")
		if not equipment.is_empty() and Equipment.find(equipment).is_empty():
			out.append("Class %s: no equipment \"%s\"" % [class_id, equipment])
	for character: Dictionary in Global.CHARACTERS:
		var class_id: String = character.get("class", "")
		# The sandbox character's class isn't in the table: its kit is set by hand.
		if not character.get("sandbox", false) and not CharacterClasses.CLASSES.has(class_id):
			out.append("Character %s: no class \"%s\"" % [character.get("name", "?"), class_id])

	for boss_id: String in Boss.BOSSES:
		var info: Dictionary = Boss.BOSSES[boss_id]
		_check_keys(out, "Boss %s" % boss_id, info, BOSS_KEYS)
		if info.get("id", "") != boss_id:
			out.append("Boss %s: its \"id\" says \"%s\"" % [boss_id, info.get("id", "")])
		_check_script(out, "Boss %s" % boss_id, info.get("script", ""))
	_check_table(out, "Objectives", Objective.TYPES, OBJECTIVE_KEYS)
	for type: Dictionary in Objective.TYPES:
		_check_script(out, "Objective %s" % type.get("id", "?"), type.get("script", ""))

	var run: WaveSet = load(STANDARD_RUN)
	if run == null:
		out.append("Can't load %s" % STANDARD_RUN)
	else:
		for i in run.waves.size():
			var wave := run.waves[i]
			if wave == null:
				out.append("Standard run wave %d: missing" % (i + 1))
				continue
			if wave.is_boss_wave() and not Boss.exists(wave.boss_id):
				out.append("Standard run wave %d: no boss \"%s\"" % [i + 1, wave.boss_id])
			for group in wave.enemy_groups:
				if group == null or group.enemy_scene == null:
					out.append("Standard run wave %d: an enemy group has no enemy scene" % (i + 1))
		_check_braid_tuning(out, run)

	_check_class_mods(out)
	_check_challenges(out)
	_check_table(out, "Modifier", BraidModifiers.LIST, MODIFIER_KEYS)
	for modifier: Dictionary in BraidModifiers.LIST:
		var id: String = modifier.get("id", "?")
		# Below 0 is the share of the score a helpful one costs: never all of it.
		var score := float(modifier.get("score", 0.0))
		if score == 0.0 or score <= -1.0:
			out.append("Modifier %s: \"score\" should be above -1 and not 0" % id)
		if not ResourceLoader.exists(BraidModifiers.ICON_DIR % id):
			out.append("Modifier %s: no icon %s" % [id, BraidModifiers.ICON_DIR % id])
	return out


## Each class's tree: a real class, a "main" slot it has, and every branch
## with an id (unique across all classes), a name, a mechanic and one stage
## per STAGE_SUFFIX, each with its card text.
static func _check_class_mods(out: PackedStringArray) -> void:
	var seen := {}
	for class_id: String in ClassMod.TREES:
		var tree: Dictionary = ClassMod.TREES[class_id]
		var what := "Class Mods %s" % class_id
		if not CharacterClasses.CLASSES.has(class_id):
			out.append("%s: no such class" % what)
		var main: String = tree.get("main", "")
		if main not in ["gun", "melee"] or not tree.has(main):
			out.append("%s: \"main\" should be a slot it has (gun or melee)" % what)
		for slot: String in tree:
			if slot == "main":
				continue
			if slot not in ["gun", "melee"]:
				out.append("%s: unknown slot \"%s\"" % [what, slot])
				continue
			for branch: Dictionary in tree[slot]:
				var id: String = str(branch.get("id", "?"))
				_check_keys(out, "Class Mod %s" % id, branch, CLASS_MOD_KEYS)
				if seen.has(id):
					out.append("Class Mods: id \"%s\" is used twice" % id)
				seen[id] = true
				var stages: Array = branch.get("stages", [])
				if stages.size() != ClassMod.STAGE_SUFFIX.size():
					out.append("Class Mod %s: %d stages, not %d" % [id, stages.size(),
						ClassMod.STAGE_SUFFIX.size()])
				for i in stages.size():
					var text: Variant = stages[i].get("text") if stages[i] is Dictionary else null
					if not text is String or text.is_empty():
						out.append("Class Mod %s: stage %d has no text" % [id, i + 1])


## Every challenge has its keys, a section from SECTIONS and a unique id;
## the diplomas' classes exist.
static func _check_challenges(out: PackedStringArray) -> void:
	_check_table(out, "Challenge", ChallengeList.all(), CHALLENGE_KEYS)
	_check_positive(out, "Challenge", ChallengeList.all(), ["goal", "per"])
	for entry: Dictionary in ChallengeList.all():
		if entry.get("section", "") not in ChallengeList.SECTIONS:
			out.append("Challenge %s: no section \"%s\"" % [entry.get("id", "?"),
				entry.get("section", "")])
	for class_id: String in ChallengeList.DIPLOMA_CLASSES:
		if not CharacterClasses.CLASSES.has(class_id):
			out.append("Challenge diplomas: no class \"%s\"" % class_id)


## The Campaign borrows standard-run waves: BOSS_WAVES (one per act) must be
## boss waves and SEGMENT_WAVES (one per segment) mustn't; its Braid bosses
## must be real bosses with scripts.
static func _check_braid_tuning(out: PackedStringArray, run: WaveSet) -> void:
	if BraidTuning.BOSS_WAVES.size() != BraidTuning.ACTS:
		out.append("BraidTuning.BOSS_WAVES: %d, one per act (%d)" % [
			BraidTuning.BOSS_WAVES.size(), BraidTuning.ACTS])
	for i in BraidTuning.BOSS_WAVES:
		if i < 0 or i >= run.waves.size() or run.waves[i] == null or not run.waves[i].is_boss_wave():
			out.append("BraidTuning.BOSS_WAVES: standard run wave %d isn't a boss wave" % (i + 1))
	var segments := BraidTuning.ACTS * BraidTuning.SEGMENTS_PER_ACT
	if BraidTuning.SEGMENT_WAVES.size() != segments:
		out.append("BraidTuning.SEGMENT_WAVES: %d, one per segment (%d)" % [
			BraidTuning.SEGMENT_WAVES.size(), segments])
	for i in BraidTuning.SEGMENT_WAVES:
		if i < 0 or i >= run.waves.size() or run.waves[i] == null or run.waves[i].is_boss_wave():
			out.append("BraidTuning.SEGMENT_WAVES: standard run wave %d isn't a plain wave" % (i + 1))
	for boss_id: String in BraidTuning.BRAID_BOSSES:
		if not Boss.exists(boss_id):
			out.append("BraidTuning.BRAID_BOSSES: no boss \"%s\"" % boss_id)
		_check_script(out, "BraidTuning.BRAID_BOSSES %s" % boss_id, BraidTuning.BRAID_BOSSES[boss_id])
	if not BraidTuning.BRAID_BOSSES.has(BraidTuning.FALLBACK_BOSS):
		out.append("BraidTuning.FALLBACK_BOSS \"%s\" has no Braid version" % BraidTuning.FALLBACK_BOSS)
	for boss_id: String in BraidTuning.BOSS_ADD_MULTIPLIER:
		if not Boss.exists(boss_id):
			out.append("BraidTuning.BOSS_ADD_MULTIPLIER: no boss \"%s\"" % boss_id)
	if BraidTuning.SLICE_STRIPS_BY_LANES.size() != BraidTuning.MAX_LANES:
		out.append("BraidTuning.SLICE_STRIPS_BY_LANES: one per lane count (%d)" % BraidTuning.MAX_LANES)
	if BraidTuning.BEHIND_SPAWN_SHARE + BraidTuning.DOOR_SPAWN_SHARE > 1.0:
		out.append("BraidTuning: BEHIND_SPAWN_SHARE + DOOR_SPAWN_SHARE is over 1")
	for spot: float in BraidTuning.DOOR_SPOTS_TOP + BraidTuning.DOOR_SPOTS_BOTTOM:
		if spot < 0.0 or spot > 1.0:
			out.append("BraidTuning door spot %s: not a fraction of the slot (0-1)" % spot)


## Every entry has `keys` (of the right types) and ids are unique.
static func _check_table(out: PackedStringArray, table: String, entries: Array,
		keys: Dictionary) -> void:
	var seen := {}
	for entry: Dictionary in entries:
		var id: String = str(entry.get("id", "?"))
		_check_keys(out, "%s %s" % [table, id], entry, keys)
		if seen.has(id):
			out.append("%s: id \"%s\" is used twice" % [table, id])
		seen[id] = true


static func _check_keys(out: PackedStringArray, what: String, entry: Dictionary,
		keys: Dictionary) -> void:
	for key: String in keys:
		if not entry.has(key):
			out.append("%s: missing \"%s\"" % [what, key])
			continue
		var want: int = keys[key]
		var got := typeof(entry[key])
		if got != want and not (want == TYPE_FLOAT and got == TYPE_INT):
			out.append("%s: \"%s\" should be a %s" % [what, key, type_string(want)])


static func _check_positive(out: PackedStringArray, table: String, entries: Array,
		keys: Array) -> void:
	for entry: Dictionary in entries:
		for key: String in keys:
			var value: Variant = entry.get(key)
			if (value is int or value is float) and value <= 0:
				out.append("%s %s: \"%s\" must be above 0" % [table, entry.get("id", "?"), key])


static func _check_script(out: PackedStringArray, what: String, path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		out.append("%s: script \"%s\" doesn't exist" % [what, path])
