extends Node
## A guest's data is never kept. The session isn't saved either: a sign-in lasts
## until the player signs out or the game closes. The mouse always reaches the
## menus whoever is player 1, and so does the keyboard while a text box has
## focus. A controller that disconnects stays signed in until it comes back
## (Godot gives it its old id when it can) or another takes its place.

signal session_changed
signal profile_lost(slot: int)
## Comes before session_changed.
signal slots_moved(moves: Dictionary)

const XboxProfiles := preload("res://game/profiles/xbox_profiles.gd")
const SafeConfig := preload("res://game/core/safe_config.gd")

const SAVE_PATH := "user://profiles.cfg"
const META := "_meta"
const KIND_LOCAL := "local"
const KIND_XBOX := "xbox"
const KIND_GUEST := "guest"
const MAX_NAME_LENGTH := 12
const GUEST_NAME := "Guest"
const MOUSE := -2
const NO_DEVICE := -3
const LEGACY_KEYS := ["campaign_cleared"]

var session: Array[Dictionary] = []
## is_available() is false until the GDK addon is installed.
var xbox := XboxProfiles.new()
var player_one_menus := false
var menu_gate: Callable
var held_slots: Callable
## Tests point it somewhere else.
var save_path := SAVE_PATH

var _config := ConfigFile.new()
var _gate: Node


func _ready() -> void:
	session.resize(Global.MAX_PLAYERS)
	for i in session.size():
		session[i] = {}
	load_profiles()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	xbox.signed_out.connect(_on_xbox_signed_out)
	# The gate sits last under the root, so its _input runs before anyone else's
	# (the screens, their pop-ups, menu_repeat's repeats).
	_gate = _InputGate.new()
	_gate.service = self
	_gate.name = "ProfileInputGate"
	get_tree().root.add_child.call_deferred(_gate)
	get_tree().root.child_entered_tree.connect(_keep_gate_last)


func load_profiles() -> void:
	_config = SafeConfig.load_config(save_path)  # Fine if it isn't there yet.


func _save() -> void:
	if Global.dummy_squad:
		return
	SafeConfig.save_config(_config, save_path)


func profile_ids(kind := KIND_LOCAL) -> Array:
	var ids := []
	for id in _config.get_sections():
		if id != META and str(_config.get_value(id, "kind", "")) == kind:
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(_config.get_value(a, "last_used", 0)) > int(_config.get_value(b, "last_used", 0)))
	return ids


func has_profile(id: String) -> bool:
	return id != "" and id != META and _config.has_section(id)


func profile_name(id: String) -> String:
	return str(_config.get_value(id, "name", "")) if has_profile(id) else ""


func profile_kind(id: String) -> String:
	return str(_config.get_value(id, "kind", "")) if has_profile(id) else KIND_GUEST


static func clean_name(text: String) -> String:
	return text.strip_edges().left(MAX_NAME_LENGTH).strip_edges()


func name_problem(text: String, except_id := "") -> String:
	var clean := clean_name(text)
	if clean == "":
		return "Type a name first"
	for id in profile_ids(KIND_LOCAL):
		if id != except_id and profile_name(id).to_lower() == clean.to_lower():
			return "There's already a %s" % clean
	return ""


func create_local_profile(text: String) -> String:
	if name_problem(text) != "":
		return ""
	var now := int(Time.get_unix_time_from_system())
	var id := "local-%d-%05d" % [now, randi() % 100000]
	while _config.has_section(id):
		id = "local-%d-%05d" % [now, randi() % 100000]
	_config.set_value(id, "kind", KIND_LOCAL)
	_config.set_value(id, "name", clean_name(text))
	_config.set_value(id, "created", now)
	_config.set_value(id, "last_used", now)
	_inherit_legacy(id)
	_save()
	return id


func rename_profile(id: String, text: String) -> bool:
	if profile_kind(id) != KIND_LOCAL or name_problem(text, id) != "":
		return false
	_config.set_value(id, "name", clean_name(text))
	_save()
	for entry in session:
		if not entry.is_empty() and entry["id"] == id:
			entry["name"] = clean_name(text)
	session_changed.emit()
	return true


func delete_profile(id: String) -> bool:
	if profile_kind(id) != KIND_LOCAL or is_signed_in(id):
		return false
	_config.erase_section(id)
	_save()
	return true


func get_value(id: String, key: String, default: Variant = null) -> Variant:
	if not has_profile(id):
		return default
	return _config.get_value(id, key, default)


func set_value(id: String, key: String, value: Variant) -> void:
	set_values(id, {key: value})


func set_values(id: String, values: Dictionary) -> void:
	if not has_profile(id):
		return
	for key: String in values:
		if key not in ["kind", "name"]:
			_config.set_value(id, key, values[key])
	_save()


func adopt_legacy(key: String, value: Variant) -> void:
	if key not in LEGACY_KEYS or not value or _config.get_value(META, "legacy_given_" + key, false):
		return
	_config.set_value(META, "legacy_" + key, value)


func _inherit_legacy(id: String) -> void:
	for key: String in LEGACY_KEYS:
		if _config.has_section_key(META, "legacy_" + key) \
				and not _config.get_value(META, "legacy_given_" + key, false):
			_config.set_value(id, key, _config.get_value(META, "legacy_" + key))
			_config.set_value(META, "legacy_given_" + key, true)
			_config.erase_section_key(META, "legacy_" + key)


func is_signed_in(id: String) -> bool:
	return id != "" and slot_of_profile(id) != -1


func slot_of_profile(id: String) -> int:
	for i in session.size():
		if not session[i].is_empty() and session[i]["id"] == id:
			return i
	return -1


func slot_of_device(device: int) -> int:
	for i in session.size():
		if not session[i].is_empty() and session[i]["device"] == device:
			return i
	return -1


func is_signed_in_slot(slot: int) -> bool:
	return slot >= 0 and slot < session.size() and not session[slot].is_empty()


func signed_in_count() -> int:
	var n := 0
	for entry in session:
		if not entry.is_empty():
			n += 1
	return n


func player_one() -> int:
	for i in session.size():
		if not session[i].is_empty():
			return i
	return -1


func menu_device() -> int:
	var slot := player_one()
	return session[slot]["device"] if slot != -1 else NO_DEVICE


func free_slot(prefer := -1, also_taken: Array = []) -> int:
	if prefer >= 0 and prefer < session.size() and session[prefer].is_empty() \
			and prefer not in also_taken:
		return prefer
	for i in session.size():
		if session[i].is_empty() and i not in also_taken:
			return i
	return -1


func waiting_slot() -> int:
	for i in session.size():
		if not session[i].is_empty() and not session[i]["connected"]:
			return i
	return -1


func player_name(slot: int) -> String:
	return session[slot]["name"] if is_signed_in_slot(slot) else ""


func profile_id(slot: int) -> String:
	return session[slot]["id"] if is_signed_in_slot(slot) else ""


func is_guest(slot: int) -> bool:
	return is_signed_in_slot(slot) and session[slot]["kind"] == KIND_GUEST


func sign_in(slot: int, device: int, id: String) -> bool:
	if not has_profile(id) or slot < 0 or slot >= session.size():
		return false
	var at := slot_of_profile(id)
	if at != -1 and at != slot:
		return false
	_drop_device(device, slot)
	session[slot] = {"device": device, "id": id, "kind": profile_kind(id),
		"name": profile_name(id), "connected": true}
	_config.set_value(id, "last_used", int(Time.get_unix_time_from_system()))
	_save()
	session_changed.emit()
	return true


func sign_in_guest(slot: int, device: int, guest_name := "") -> bool:
	if slot < 0 or slot >= session.size():
		return false
	_drop_device(device, slot)
	session[slot] = {}  # So whoever was here doesn't keep their guest name.
	session[slot] = {"device": device, "id": "", "kind": KIND_GUEST,
		"name": guest_name if guest_name != "" else _next_guest_name(), "connected": true}
	session_changed.emit()
	return true


func sign_in_xbox(slot: int, device: int, account: Dictionary) -> bool:
	var id := str(account.get("id", ""))
	if id == "":
		return false
	var at := slot_of_profile(id)
	if at != -1 and at != slot:
		return false
	var fresh := not _config.has_section(id)
	_config.set_value(id, "kind", KIND_XBOX)
	_config.set_value(id, "name", str(account.get("name", "Xbox player")))
	if fresh:
		_config.set_value(id, "created", int(Time.get_unix_time_from_system()))
		_inherit_legacy(id)
	return sign_in(slot, device, id)


func sign_out(slot: int) -> void:
	if not is_signed_in_slot(slot):
		return
	var was_player_one := slot == player_one()
	var id: String = session[slot]["id"]
	session[slot] = {}
	if profile_kind(id) == KIND_XBOX:
		xbox.remove_user(id)
	if was_player_one:
		_promote(slot)
	session_changed.emit()


func _promote(leaving: int) -> void:
	var held: Array = held_slots.call() if held_slots.is_valid() else []
	held.erase(leaving)
	var free: Array[int] = []
	for i in session.size():
		if i not in held:
			free.append(i)
	var moves := {}
	var moved: Array[Dictionary] = []
	moved.resize(session.size())
	for i in session.size():
		if session[i].is_empty():
			continue
		var to: int = free.pop_front()
		moved[to] = session[i]
		if to != i:
			moves[i] = to
	if moves.is_empty():
		return
	for i in session.size():
		session[i] = moved[i]
	slots_moved.emit(moves)


func reassign(slot: int, device: int) -> void:
	if not is_signed_in_slot(slot):
		return
	_drop_device(device, slot)
	session[slot]["device"] = device
	session[slot]["connected"] = true
	session_changed.emit()


func anyone_has(key: String) -> bool:
	for entry in session:
		if not entry.is_empty() and get_value(entry["id"], key, false):
			return true
	return false


func _drop_device(device: int, except_slot: int) -> void:
	for i in session.size():
		if i != except_slot and not session[i].is_empty() and session[i]["device"] == device:
			session[i] = {}


func _next_guest_name() -> String:
	var taken := []
	for entry in session:
		if not entry.is_empty():
			taken.append(entry["name"])
	var n := 1
	while (GUEST_NAME if n == 1 else "%s %d" % [GUEST_NAME, n]) in taken:
		n += 1
	return GUEST_NAME if n == 1 else "%s %d" % [GUEST_NAME, n]


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	var slot := slot_of_device(device)
	if slot == -1:
		return
	session[slot]["connected"] = connected
	session_changed.emit()


func _on_xbox_signed_out(id: String) -> void:
	var slot := slot_of_profile(id)
	if slot == -1:
		return
	var entry := session[slot]
	session[slot] = {}
	sign_in_guest(slot, entry["device"])
	profile_lost.emit(slot)


static func device_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return Global.KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device
	if event is InputEventMouse:
		return MOUSE
	return NO_DEVICE


func _gate_blocks(event: InputEvent) -> bool:
	if not player_one_menus:
		return false
	var device := device_of(event)
	if menu_gate.is_valid():
		return menu_gate.call(event, device)
	return not allowed_in_menus(device)


func allowed_in_menus(device: int) -> bool:
	if not player_one_menus or device in [MOUSE, NO_DEVICE]:
		return true
	if device == menu_device():
		return true
	# Typing a join address takes the keyboard, whoever's player 1.
	if device == Global.KEYBOARD:
		var focus := get_viewport().gui_get_focus_owner()
		return focus is LineEdit or focus is TextEdit
	return false


func menu_joypads() -> Array:
	if not player_one_menus:
		return Input.get_connected_joypads()
	var device := menu_device()
	return [device] if device >= 0 else []


func _keep_gate_last(node: Node) -> void:
	if node != _gate and _gate.is_inside_tree():
		_move_gate_last.call_deferred()


func _move_gate_last() -> void:
	var root := get_tree().root
	if _gate.get_parent() == root and _gate.get_index() != root.get_child_count() - 1:
		root.move_child(_gate, -1)


class _InputGate extends Node:
	var service: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if service._gate_blocks(event):
			get_viewport().set_input_as_handled()
