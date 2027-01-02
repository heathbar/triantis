extends RefCounted

const SafeConfig := preload("res://game/core/safe_config.gd")

const MAX_ENTRIES := 10
const SECTION := "scores"

## The test runner points this elsewhere, to keep test runs out of the player's
## scores.
static var save_path := "user://high_scores.cfg"


static func load_table(mode: String) -> Array:
	var config := SafeConfig.load_config(save_path)
	var stored: Variant = config.get_value(SECTION, mode, [])
	var table := []
	if stored is Array:
		for entry: Variant in stored:
			if entry is Dictionary and entry.has("points"):
				table.append(entry)
	_sort(table)
	return table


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

	var config := SafeConfig.load_config(save_path)
	config.set_value(SECTION, mode, table)
	SafeConfig.save_config(config, save_path)
	return ids


## On a tie the older score keeps the higher place.
static func _sort(table: Array) -> void:
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["points"]) != int(b["points"]):
			return int(a["points"]) > int(b["points"])
		return int(a.get("time", 0)) < int(b.get("time", 0)))
