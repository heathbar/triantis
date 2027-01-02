extends RefCounted
# Kits are a player's own: they change how a class plays, not how strong it is.
# A raised cap is plain strength, so the whole lobby shares those and a new
# player is never on worse terms.

signal granted(who: Dictionary, class_id: String, step: String)

const ChallengeList := preload("res://game/challenges/challenge_list.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Kits := preload("res://game/kits/kits.gd")

const CAP := "cap"
const KIT_STEPS := ["kit1", "kit2", "kit3"]
const KIT_3_SCORE := 1.8

const KEY := "unlocks"

var _guests := {}


func owned(who: Dictionary) -> Dictionary:
	if Global.challenges.is_guest(who):
		return _guests.get(str(who.get("key", "")), {})
	var profile := str(who["profile"])
	var saved: Variant = Global.profiles.get_value(profile, KEY, false)
	if saved is Dictionary:
		return saved
	saved = _from_diplomas(profile)
	Global.profiles.set_value(profile, KEY, saved)
	return saved


func has(who: Dictionary, class_id: String, step: String) -> bool:
	return step in owned(who).get(class_id, [])


func grant(who: Dictionary, class_id: String, step: String) -> bool:
	if has(who, class_id, step):
		return false
	var mine := owned(who).duplicate(true)
	mine[class_id] = mine.get(class_id, []) + [step]
	if Global.challenges.is_guest(who):
		_guests[str(who.get("key", ""))] = mine
	else:
		Global.profiles.set_value(str(who["profile"]), KEY, mine)
	Global.challenges.toast.show_challenge(str(who.get("name", "")), who.get("color", Color.WHITE),
		notice(class_id, step))
	granted.emit(who, class_id, step)
	return true


static func notice(class_id: String, step: String) -> Dictionary:
	var name_of: String = CharacterClasses.get_class_data(class_id)["name"]
	var out := {"id": "%s:%s:%s" % [KEY, class_id, step]}
	if step == CAP:
		var caps := CharacterClasses.raised_caps(class_id)
		var stat: String = caps.keys()[0]
		out["name"] = "%s cap: +%d" % [CharacterClasses.attribute_name(stat), caps[stat]]
		out["text"] = "The %s's %s can now go up to +%d, from now on." % [
			name_of, CharacterClasses.attribute_name(stat), caps[stat]]
		return out
	var kit: Dictionary = Kits.of_class(class_id)[KIT_STEPS.find(step)]
	out["name"] = "Kit: %s" % kit["name"]
	out["text"] = "A new %s kit: pick it on character select." % name_of
	return out


static func find_notice(id: String) -> Dictionary:
	var parts := id.split(":")
	if parts.size() != 3 or parts[0] != KEY or not Kits.KITS.has(parts[1]) \
			or parts[2] not in [CAP] + KIT_STEPS:
		return {}
	return notice(parts[1], parts[2])


func reset_session() -> void:
	_guests.clear()


static func merge(into: Dictionary, more: Dictionary) -> void:
	for class_id: String in more:
		var steps: Array = into.get(class_id, []).duplicate()
		for step: String in more[class_id]:
			if step not in steps:
				steps.append(step)
		into[class_id] = steps


# Arriving over the network, so nothing about its shape can be trusted.
static func sanitized(value: Variant) -> Dictionary:
	var out := {}
	if not value is Dictionary:
		return out
	for class_id: String in Kits.KITS:
		var steps: Variant = value.get(class_id)
		if steps is Array:
			out[class_id] = ([CAP] + KIT_STEPS).filter(func(s: String) -> bool: return s in steps)
	return out


static func playable_kits(class_id: String, unlocked: Dictionary) -> Array[String]:
	var out: Array[String] = [Kits.STANDARD]
	var kits := Kits.of_class(class_id)
	for i in kits.size():
		if KIT_STEPS[i] in unlocked.get(class_id, []):
			out.append(kits[i]["id"])
	return out


static func how_to(class_id: String, step: String) -> String:
	var name_of: String = CharacterClasses.get_class_data(class_id)["name"]
	var first: Dictionary = Kits.of_class(class_id)[0]
	match step:
		"kit1":
			return "Beat the Campaign as the %s." % name_of
		"kit2":
			return ChallengeList.find(first["challenge"])["text"]
	return "Beat the Campaign at x%.1f or higher." % KIT_3_SCORE


static func step_of(class_id: String, kit_id: String) -> String:
	var kits := Kits.of_class(class_id)
	for i in kits.size():
		if kits[i]["id"] == kit_id:
			return KIT_STEPS[i]
	return ""


# Profiles from before kits: a diploma took a full run, which is what the first
# two steps ask for.
static func _from_diplomas(profile: String) -> Dictionary:
	var out := {}
	var earned := Global.challenges.earned_by(profile)
	for class_id: String in Kits.KITS:
		if earned.has(ChallengeList.diploma_id(class_id)):
			out[class_id] = [CAP, KIT_STEPS[0]]
	return out
