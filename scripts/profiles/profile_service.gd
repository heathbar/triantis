extends Node
## Player profiles, and who's signed in on which controller (Global.profiles).
##
## A profile is who a player is from one game to the next: their name for now,
## and later their saved games, collectibles and unlocks. Kinds:
##   KIND_LOCAL - made on this computer (the profile creator: just a name).
##   KIND_XBOX  - an Xbox account (scripts/profiles/xbox_profiles.gd), once
##                the GDK addon is in.
##   KIND_GUEST - not a profile: a guest plays like anyone else, but nothing
##                is kept for them.
## Every profile's data lives in SAVE_PATH, one section per profile id (an
## Xbox profile's too, for now: it'll move to Xbox cloud saves later).
## Profile data is a set of keys: "kind", "name", "created", "last_used" (unix
## times), plus whatever the game keeps for that player (get_value /
## set_value): "last_class" + "last_skin" (character select),
## "campaign_cleared" (BraidModifiers.page_unlocked)...
##
## Players sign in on the title screen (scripts/profiles/player_bar.gd) or by
## joining on character select. A sign-in lasts through every menu and game
## until the player signs out or the game closes: the session isn't saved.
##
## The session: one entry per player slot (0 .. Global.MAX_PLAYERS - 1), {}
## where nobody's signed in, else
##   {"device": int (joypad id or Global.KEYBOARD), "id": String (the profile;
##    "" for a guest), "kind": String, "name": String, "connected": bool}
## Player 1 is whoever is signed in in the lowest slot. While
## `player_one_menus` is on (the title screen), only player 1 drives the
## menus: every other controller's input goes to `menu_gate` (the title
## screen's player bar, which lets them join, sign in and out) and never
## reaches the menus. The mouse always reaches them, and so does the keyboard
## while a text box has focus (typing a join address).
##
## A controller that disconnects stays signed in ("connected" false) until it
## comes back (Godot gives it its old id when it can) or another controller
## takes its place (reassign()).

signal session_changed
## A profile was signed out from outside the game (an Xbox account signed out
## of Windows): the player in `slot` carries on as a guest.
signal profile_lost(slot: int)
## Player 1 signed out and everyone else moved up a place: old slot -> new
## slot for each player still signed in. Comes before session_changed.
signal slots_moved(moves: Dictionary)

const XboxProfiles := preload("res://scripts/profiles/xbox_profiles.gd")
const SafeConfig := preload("res://scripts/safe_config.gd")

const SAVE_PATH := "user://profiles.cfg"
## SAVE_PATH's section for things about the file rather than a profile.
const META := "_meta"
const KIND_LOCAL := "local"
const KIND_XBOX := "xbox"
const KIND_GUEST := "guest"
## Longest name the profile creator lets anyone type.
const MAX_NAME_LENGTH := 12
## What a guest is called (then "Guest 2", "Guest 3"...).
const GUEST_NAME := "Guest"
## menu_gate's device for mouse events; device_of() gives it, and NO_DEVICE
## for events from no player (actions pushed by code, touch...).
const MOUSE := -2
const NO_DEVICE := -3
## Data from before profiles that the first profile made inherits: settings
## key -> profile key (see adopt_legacy).
const LEGACY_KEYS := ["campaign_cleared"]

var session: Array[Dictionary] = []
## Xbox sign-in; is_available() is false until the GDK addon is installed.
var xbox := XboxProfiles.new()
## On while a screen wants only player 1 driving the menus (the title screen).
var player_one_menus := false
## While player_one_menus: gets every input event first, as
## menu_gate.call(event, device_of(event)), and returns true to keep it from
## the rest of the screen. Unset: player 1's input goes on, everyone else's
## (but the mouse's) is dropped.
var menu_gate: Callable
## Set by the screen showing the player cards: () -> Array of slots it's
## using for someone not signed in yet (a card choosing a profile, an NPC).
## Promotion (sign_out()) leaves those where they are.
var held_slots: Callable
## Where to save; tests point it somewhere else.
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
	# The gate sits last under the root, so its _input runs before anyone
	# else's (the screens, their pop-ups, menu_repeat's repeats).
	_gate = _InputGate.new()
	_gate.service = self
	_gate.name = "ProfileInputGate"
	get_tree().root.add_child.call_deferred(_gate)
	get_tree().root.child_entered_tree.connect(_keep_gate_last)


func load_profiles() -> void:
	_config = SafeConfig.load_config(save_path)  # (fine if it isn't there yet)


func _save() -> void:
	if Global.dummy_squad:
		return
	SafeConfig.save_config(_config, save_path)


# --- Profiles -----------------------------------------------------------------

## Profile ids of `kind`, most recently used first.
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


## A typed name, tidied: no spaces at the ends, at most MAX_NAME_LENGTH long.
static func clean_name(text: String) -> String:
	return text.strip_edges().left(MAX_NAME_LENGTH).strip_edges()


## Why `text` can't name a local profile ("" if it can). `except_id`: the
## profile being renamed, which may keep its own name.
func name_problem(text: String, except_id := "") -> String:
	var clean := clean_name(text)
	if clean == "":
		return "Type a name first"
	for id in profile_ids(KIND_LOCAL):
		if id != except_id and profile_name(id).to_lower() == clean.to_lower():
			return "There's already a %s" % clean
	return ""


## Makes a local profile called `text`; returns its id ("" if the name won't
## do: see name_problem).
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


## Renames local profile `id`; false if the name won't do.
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


## Deletes local profile `id` and everything kept for it. Not while it's
## signed in (false).
func delete_profile(id: String) -> bool:
	if profile_kind(id) != KIND_LOCAL or is_signed_in(id):
		return false
	_config.erase_section(id)
	_save()
	return true


## Something kept for profile `id` (`default` for a guest, or if it's not set).
func get_value(id: String, key: String, default: Variant = null) -> Variant:
	if not has_profile(id):
		return default
	return _config.get_value(id, key, default)


## Keeps `value` for profile `id` (and saves). Does nothing for a guest.
func set_value(id: String, key: String, value: Variant) -> void:
	set_values(id, {key: value})


## Keeps every key -> value in `values` for profile `id`, saving once.
func set_values(id: String, values: Dictionary) -> void:
	if not has_profile(id):
		return
	for key: String in values:
		if key not in ["kind", "name"]:
			_config.set_value(id, key, values[key])
	_save()


## Settings saved before profiles existed (the Campaign unlock): the first
## profile made (or the first Xbox account signed in) gets them, once.
## Global.load_settings passes them in.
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


# --- Who's signed in ------------------------------------------------------------

func is_signed_in(id: String) -> bool:
	return id != "" and slot_of_profile(id) != -1


func slot_of_profile(id: String) -> int:
	for i in session.size():
		if not session[i].is_empty() and session[i]["id"] == id:
			return i
	return -1


## The slot signed in on `device`, or -1.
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


## Player 1's slot (the lowest one signed in), or -1 with nobody signed in.
func player_one() -> int:
	for i in session.size():
		if not session[i].is_empty():
			return i
	return -1


## Player 1's device, or NO_DEVICE with nobody signed in.
func menu_device() -> int:
	var slot := player_one()
	return session[slot]["device"] if slot != -1 else NO_DEVICE


## `prefer` if nobody's signed in there, else the lowest free slot; -1 when
## every slot is taken. Slots in `also_taken` count as taken too.
func free_slot(prefer := -1, also_taken: Array = []) -> int:
	if prefer >= 0 and prefer < session.size() and session[prefer].is_empty() \
			and prefer not in also_taken:
		return prefer
	for i in session.size():
		if session[i].is_empty() and i not in also_taken:
			return i
	return -1


## The lowest slot whose controller has disconnected, or -1.
func waiting_slot() -> int:
	for i in session.size():
		if not session[i].is_empty() and not session[i]["connected"]:
			return i
	return -1


## What the player in `slot` is called ("" with nobody there).
func player_name(slot: int) -> String:
	return session[slot]["name"] if is_signed_in_slot(slot) else ""


func profile_id(slot: int) -> String:
	return session[slot]["id"] if is_signed_in_slot(slot) else ""


func is_guest(slot: int) -> bool:
	return is_signed_in_slot(slot) and session[slot]["kind"] == KIND_GUEST


## Signs profile `id` in on `device` in `slot` (replacing whoever's there).
## False if it doesn't exist or is signed in elsewhere.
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


## Signs a guest in on `device` in `slot`. `guest_name`: what to call them
## ("" = "Guest", "Guest 2"...).
func sign_in_guest(slot: int, device: int, guest_name := "") -> bool:
	if slot < 0 or slot >= session.size():
		return false
	_drop_device(device, slot)
	session[slot] = {}  # (so whoever was here doesn't keep their guest name)
	session[slot] = {"device": device, "id": "", "kind": KIND_GUEST,
		"name": guest_name if guest_name != "" else _next_guest_name(), "connected": true}
	session_changed.emit()
	return true


## Signs in whoever `account` is: {"id", "name"} from xbox.add_user(). Keeps
## a section for them in SAVE_PATH. False if they're signed in elsewhere.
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


## Signs out the player in `slot`. When that's player 1, everyone else moves
## up a place (player 2 becomes player 1...): see slots_moved.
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


## Moves the players still signed in down into the lowest slots, in order,
## skipping slots held_slots says are in use (except `leaving`'s).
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


## Puts `device` in charge of `slot` (another controller taking over one that
## disconnected).
func reassign(slot: int, device: int) -> void:
	if not is_signed_in_slot(slot):
		return
	_drop_device(device, slot)
	session[slot]["device"] = device
	session[slot]["connected"] = true
	session_changed.emit()


## Whether any signed-in profile has `key` set (truthy): an unlock any
## player here has earned.
func anyone_has(key: String) -> bool:
	for entry in session:
		if not entry.is_empty() and get_value(entry["id"], key, false):
			return true
	return false


## Signs out whoever else is on `device` (one sign-in per device).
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


# --- Player 1's menus -----------------------------------------------------------

## Which player `event` is from: a joypad id, Global.KEYBOARD, MOUSE, or
## NO_DEVICE.
static func device_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return Global.KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device
	if event is InputEventMouse:
		return MOUSE
	return NO_DEVICE


## True if `event` should stop at the gate (see player_one_menus).
func _gate_blocks(event: InputEvent) -> bool:
	if not player_one_menus:
		return false
	var device := device_of(event)
	if menu_gate.is_valid():
		return menu_gate.call(event, device)
	return not allowed_in_menus(device)


## Whether input from `device` may reach the menus (with player_one_menus on).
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


## The joypads whose held directions repeat in focus-navigated menus
## (scripts/ui/menu_repeat.gd): player 1's while player_one_menus, else all.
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
