extends Node
## Challenges (achievements) each player has earned, and the popup that
## says so (Global.challenges). The list is scripts/challenges/challenge_list.gd;
## what earns them is scripts/challenges/challenge_tracker.gd.
##
## Kept per profile (Global.profiles, scripts/profiles/profile_service.gd):
##   "challenges"          {id: unix time it was earned}
##   "challenge_progress"  {id: count} for the counters kept over every game
##                          (ChallengeList "goal")
## A guest keeps nothing: they still get the popup (saying a profile would
## keep it), once per challenge per session, and their counters last the
## session. A guest is known by their seat ("guest:<slot>").
##
## Counters change often (every half heart healed), so they're kept here and
## written to the profile by flush() (the tracker calls it after every wave,
## chapter and game) or when a challenge is earned.
##
## Who: a Dictionary {"profile": id or "", "key": guest key, "name": shown
## name, "color": their class colour}; who_for_player() / who_for_slot() make
## one.

signal earned(who: Dictionary, id: String)

const ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
const ChallengeToast := preload("res://scripts/challenges/challenge_toast.gd")

const KEY_EARNED := "challenges"
const KEY_PROGRESS := "challenge_progress"

## The popup (shown over every scene, menus and games alike).
var toast: ChallengeToast
## Guest key -> {id: true} earned this session.
var _guest_earned := {}
## Profile id or guest key -> {id: count}: counters as they stand now
## (a profile's start from what it has saved).
var _progress := {}
## Profile ids whose counters changed since the last flush.
var _dirty := {}


func _ready() -> void:
	toast = ChallengeToast.new()
	add_child(toast)


## Who `player` (scripts/player/character_body.gd) is, for earning.
static func who_for_player(player: Node) -> Dictionary:
	return {
		"profile": str(player.profile_id),
		"key": "guest:%d" % int(player.player_index),
		"name": player.display_name(),
		"color": player.color,
	}


## Who's signed in at `slot` on the title screen, for earning (a menu's
## challenge: Read the Manual). Their colour is their last class's.
func who_for_slot(slot: int) -> Dictionary:
	var profiles := Global.profiles
	var id := profiles.profile_id(slot)
	return {
		"profile": id,
		"key": "guest:%d" % slot,
		"name": Global.player_label(slot, profiles.player_name(slot)),
		"color": class_color(str(profiles.get_value(id, "last_class", ""))),
	}


## The character colour of class `class_id` (Global.CHARACTERS), white if
## there's no such class.
static func class_color(class_id: String) -> Color:
	for character: Dictionary in Global.CHARACTERS:
		if character["class"] == class_id:
			return character["color"]
	return Color.WHITE


# --- Reading ------------------------------------------------------------------

## {id: unix time} profile `profile_id` has earned ({} for "" or an unknown id).
func earned_by(profile_id: String) -> Dictionary:
	var value: Variant = Global.profiles.get_value(profile_id, KEY_EARNED, {})
	return value if value is Dictionary else {}


func has_earned(who: Dictionary, id: String) -> bool:
	var profile := str(who.get("profile", ""))
	if profile != "" and Global.profiles.has_profile(profile):
		return earned_by(profile).has(id)
	return _guest_earned.get(str(who.get("key", "")), {}).has(id)


## How far `who` is towards counter `id`.
func progress(who: Dictionary, id: String) -> int:
	return int(_counters(who).get(id, 0))


## Counter `id` for profile `profile_id`, as the Challenges page shows it.
func profile_progress(profile_id: String, id: String) -> int:
	return progress({"profile": profile_id, "key": ""}, id)


# --- Earning ------------------------------------------------------------------

## `who` earns challenge `id`, with the popup, unless they already have it.
## True if it's new.
func unlock(who: Dictionary, id: String) -> bool:
	var entry := ChallengeList.find(id)
	if entry.is_empty() or has_earned(who, id):
		return false
	var profile := str(who.get("profile", ""))
	var guest := profile == "" or not Global.profiles.has_profile(profile)
	if guest:
		var key := str(who.get("key", ""))
		if not _guest_earned.has(key):
			_guest_earned[key] = {}
		_guest_earned[key][id] = true
	else:
		var list := earned_by(profile).duplicate()
		list[id] = int(Time.get_unix_time_from_system())
		# The new challenge and the counters so far, in one save.
		var values := {KEY_EARNED: list}
		_dirty.erase(profile)
		if _progress.has(profile):
			values[KEY_PROGRESS] = _progress[profile].duplicate()
		Global.profiles.set_values(profile, values)
	toast.show_challenge(str(who.get("name", "")), who.get("color", Color.WHITE), entry, guest)
	earned.emit(who, id)
	if id.begins_with("diploma_") and _has_every_diploma(who):
		unlock(who, "full_roster")
	return true


## Adds `amount` to `who`'s counter `id`; reaching its goal earns it.
func add_progress(who: Dictionary, id: String, amount: int) -> void:
	var entry := ChallengeList.find(id)
	if entry.is_empty() or amount <= 0 or has_earned(who, id):
		return
	var counters := _counters(who)
	var goal := int(entry.get("goal", 1))
	counters[id] = mini(int(counters.get(id, 0)) + amount, goal)
	var profile := str(who.get("profile", ""))
	if profile != "" and Global.profiles.has_profile(profile):
		_dirty[profile] = true
	if int(counters[id]) >= goal:
		unlock(who, id)


## Writes every changed counter to its profile.
func flush() -> void:
	for profile: String in _dirty.keys():
		_flush_profile(profile)


func _flush_profile(profile: String) -> void:
	_dirty.erase(profile)
	if _progress.has(profile) and Global.profiles.has_profile(profile):
		Global.profiles.set_value(profile, KEY_PROGRESS, _progress[profile].duplicate())


## `who`'s live counters (loaded from their profile the first time).
func _counters(who: Dictionary) -> Dictionary:
	var profile := str(who.get("profile", ""))
	var known := profile != "" and Global.profiles.has_profile(profile)
	var key := profile if known else str(who.get("key", ""))
	if not _progress.has(key):
		var saved: Variant = Global.profiles.get_value(profile, KEY_PROGRESS, {}) if known else {}
		_progress[key] = (saved as Dictionary).duplicate() if saved is Dictionary else {}
	return _progress[key]


func _has_every_diploma(who: Dictionary) -> bool:
	for class_id: String in ChallengeList.DIPLOMA_CLASSES:
		if not has_earned(who, ChallengeList.diploma_id(class_id)):
			return false
	return true


## Forgets a profile's live counters (it was deleted, or a test reset the
## profiles file).
func forget(profile_id: String) -> void:
	_progress.erase(profile_id)
	_dirty.erase(profile_id)


## Forgets everything held in memory (guests' challenges, every counter).
func reset_session() -> void:
	_guest_earned.clear()
	_progress.clear()
	_dirty.clear()
