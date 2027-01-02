extends Node
## Counters change often (every half heart healed), so they're kept here and only
## written to the profile by flush(), or when a challenge is earned.

signal earned(who: Dictionary, id: String)

const ChallengeList := preload("res://game/challenges/challenge_list.gd")
const ChallengeToast := preload("res://game/challenges/challenge_toast.gd")

const KEY_EARNED := "challenges"
const KEY_PROGRESS := "challenge_progress"

var toast: ChallengeToast
var _guest_earned := {}
var _progress := {}
var _dirty := {}


func _ready() -> void:
	toast = ChallengeToast.new()
	add_child(toast)


static func who_for_player(player: Node) -> Dictionary:
	return {
		"profile": str(player.profile_id),
		"key": "guest:%d" % int(player.player_index),
		"name": player.display_name(),
		"color": player.color,
	}


func who_for_slot(slot: int) -> Dictionary:
	var profiles := Global.profiles
	var id := profiles.profile_id(slot)
	return {
		"profile": id,
		"key": "guest:%d" % slot,
		"name": Global.player_label(slot, profiles.player_name(slot)),
		"color": class_color(str(profiles.get_value(id, "last_class", ""))),
	}


static func class_color(class_id: String) -> Color:
	for character: Dictionary in Global.CHARACTERS:
		if character["class"] == class_id:
			return character["color"]
	return Color.WHITE


func earned_by(profile_id: String) -> Dictionary:
	var value: Variant = Global.profiles.get_value(profile_id, KEY_EARNED, {})
	return value if value is Dictionary else {}


func is_guest(who: Dictionary) -> bool:
	var profile := str(who.get("profile", ""))
	return profile == "" or not Global.profiles.has_profile(profile)


func has_earned(who: Dictionary, id: String) -> bool:
	if not is_guest(who):
		return earned_by(str(who["profile"])).has(id)
	return _guest_earned.get(str(who.get("key", "")), {}).has(id)


func progress(who: Dictionary, id: String) -> int:
	return int(_counters(who).get(id, 0))


func profile_progress(profile_id: String, id: String) -> int:
	return progress({"profile": profile_id, "key": ""}, id)


func unlock(who: Dictionary, id: String) -> bool:
	var entry := ChallengeList.find(id)
	if entry.is_empty() or has_earned(who, id):
		return false
	if is_guest(who):
		var key := str(who.get("key", ""))
		if not _guest_earned.has(key):
			_guest_earned[key] = {}
		_guest_earned[key][id] = true
	else:
		var profile := str(who["profile"])
		var list := earned_by(profile).duplicate()
		list[id] = int(Time.get_unix_time_from_system())
		var values := {KEY_EARNED: list}
		_dirty.erase(profile)
		if _progress.has(profile):
			values[KEY_PROGRESS] = _progress[profile].duplicate()
		Global.profiles.set_values(profile, values)
	toast.show_challenge(str(who.get("name", "")), who.get("color", Color.WHITE), entry)
	earned.emit(who, id)
	if id.begins_with("diploma_") and _has_every_diploma(who):
		unlock(who, "full_roster")
	return true


func add_progress(who: Dictionary, id: String, amount: int) -> void:
	var entry := ChallengeList.find(id)
	if entry.is_empty() or amount <= 0 or has_earned(who, id):
		return
	var counters := _counters(who)
	var goal := int(entry.get("goal", 1))
	counters[id] = mini(int(counters.get(id, 0)) + amount, goal)
	if not is_guest(who):
		_dirty[str(who["profile"])] = true
	if int(counters[id]) >= goal:
		unlock(who, id)


func flush() -> void:
	for profile: String in _dirty.keys():
		_flush_profile(profile)


func _flush_profile(profile: String) -> void:
	_dirty.erase(profile)
	if _progress.has(profile) and Global.profiles.has_profile(profile):
		Global.profiles.set_value(profile, KEY_PROGRESS, _progress[profile].duplicate())


func _counters(who: Dictionary) -> Dictionary:
	var guest := is_guest(who)
	var key := str(who.get("key" if guest else "profile", ""))
	if not _progress.has(key):
		var saved: Variant = {} if guest else Global.profiles.get_value(key, KEY_PROGRESS, {})
		_progress[key] = (saved as Dictionary).duplicate() if saved is Dictionary else {}
	return _progress[key]


func _has_every_diploma(who: Dictionary) -> bool:
	for class_id: String in ChallengeList.DIPLOMA_CLASSES:
		if not has_earned(who, ChallengeList.diploma_id(class_id)):
			return false
	return true


func forget(profile_id: String) -> void:
	_progress.erase(profile_id)
	_dirty.erase(profile_id)


func reset_session() -> void:
	_guest_earned.clear()
	_progress.clear()
	_dirty.clear()
