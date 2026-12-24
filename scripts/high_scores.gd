extends RefCounted
## Local high scores: the best MAX_ENTRIES player scores on this machine, one
## table per game mode (Campaign, Standard, Custom, Boss Rush), saved to
## SAVE_PATH. Each player in a finished run is an entry with their final
## score (after the resource cash-in). Shown by
## scripts/ui/high_score_screen.gd after the end-of-run scoreboard.
##
## Entry: {"id": String (unique), "name": String, "profile": String (the
## player's profile id, "" for a guest: Global.profiles), "points": int,
## "class": String (class id, scripts/character_classes.gd), "skin": int
## (scripts/player/player_skins.gd), "color": Color, "time": int (unix)}.

const SafeConfig := preload("res://scripts/safe_config.gd")

const SAVE_PATH := "user://high_scores.cfg"
const MAX_ENTRIES := 10
const SECTION := "scores"


## The table for `mode` (a Global.MODE_* id), best first.
static func load_table(mode: String) -> Array:
	var config := SafeConfig.load_config(SAVE_PATH)
	var stored: Variant = config.get_value(SECTION, mode, [])
	var table := []
	if stored is Array:
		for entry: Variant in stored:
			if entry is Dictionary and entry.has("points"):
				table.append(entry)
	_sort(table)
	return table


## Adds `entries` (see the top of this file; "id" and "time" are filled in)
## to `mode`'s table, keeps the best MAX_ENTRIES and saves it. Returns the
## ids of the new entries, whether or not they made the table.
static func record(mode: String, entries: Array) -> Array:
	var table := load_table(mode)
	var now := int(Time.get_unix_time_from_system())
	var ids := []
	for entry: Dictionary in entries:
		var e := entry.duplicate()
		e["id"] = "%d-%d" % [now, randi()]
		e["time"] = now
		ids.append(e["id"])
		table.append(e)
	_sort(table)
	table.resize(mini(table.size(), MAX_ENTRIES))

	var config := SafeConfig.load_config(SAVE_PATH)  # keeps the other modes' tables
	config.set_value(SECTION, mode, table)
	SafeConfig.save_config(config, SAVE_PATH)
	return ids


## Most points first; on a tie the older score keeps the higher place.
static func _sort(table: Array) -> void:
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["points"]) != int(b["points"]):
			return int(a["points"]) > int(b["points"])
		return int(a.get("time", 0)) < int(b.get("time", 0)))
