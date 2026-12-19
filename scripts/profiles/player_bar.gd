extends Control
## The title screen's row of players (scripts/ui/title_screen.gd), across the
## top of the screen: who's signed in on which controller, and where the
## others join. Players sign in here and stay signed in through every menu
## and game until they sign out or the game closes (Global.profiles).
##
##   Nobody signed in - the title screen asks to "Press A to start"; the
##                      first controller (or the keyboard / a click) to do it
##                      picks a profile and becomes player 1.
##   Player 1         - drives the menus. Y opens their profile picker
##                      (switch profile, sign out).
##   Anyone else      - A on a controller that isn't signed in joins (opens
##                      a profile picker in the next free card); Y on a
##                      signed-in one opens its picker. Their other presses
##                      go nowhere: only player 1 drives the menus.
##   Disconnected     - the card says so; A on any controller that isn't
##                      signed in takes that player over.
##
## Every input event comes here first (gate(), as Global.profiles.menu_gate)
## and only player 1's (and the mouse's) go on to the menus.
## The mouse acts for the keyboard player: click an empty card to join, your
## own card to switch, a picker's rows to choose.

## Player 1 signed in or out (the title screen shows or hides its menus).
signal player_one_changed

const MenuInput := preload("res://scripts/ui/menu_input.gd")
const ProfilePicker := preload("res://scripts/profiles/profile_picker.gd")
const ProfileService := preload("res://scripts/profiles/profile_service.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const SlabStyle := preload("res://scripts/ui/slab_style.gd")

const CARD_SIZE := Vector2(600, 150)
const CARD_GAP := 28.0
const TOP_MARGIN := 18.0
## The cards' rims: player 1's (who drives the menus), everyone else's.
const LEAD_RIM := Color(1, 0.86, 0.5)
const RIM := Color(1, 1, 1, 0.35)
const EMPTY_TINT := Color(0.7, 0.7, 0.7)
const MUTED := Color(1, 1, 1, 0.55)
const WARN := Color(1, 0.5, 0.4)
## What the kinds of profile are called on the cards.
const KIND_TEXT := {
	ProfileService.KIND_LOCAL: "Local profile",
	ProfileService.KIND_XBOX: "Xbox",
	ProfileService.KIND_GUEST: "Guest",
}

var menu_input := MenuInput.new()
## Per slot: {"column", "card", "style", "tag", "name", "status", "drop",
## "picker"}.
var _views: Array[Dictionary] = []
## Waiting for someone to press A to start (nobody signed in or choosing).
var _splash := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(CARD_GAP))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = TOP_MARGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for i in Global.MAX_PLAYERS:
		_views.append(_build_card(row, i))
	var profiles := Global.profiles
	profiles.session_changed.connect(_refresh)
	profiles.slots_moved.connect(_on_slots_moved)
	profiles.held_slots = _held_slots
	_splash = profiles.player_one() == -1
	_refresh()


func _exit_tree() -> void:
	if Global.profiles.menu_gate == gate:
		Global.profiles.menu_gate = Callable()
	if Global.profiles.held_slots == _held_slots:
		Global.profiles.held_slots = Callable()


## Nobody's signed in (or choosing a profile to): the title screen should
## ask someone to press A.
func waiting_to_start() -> bool:
	return _splash


func _process(delta: float) -> void:
	for press in menu_input.held_repeats(delta):
		var slot := _picking_slot(press["device"])
		if slot != -1:
			_views[slot]["picker"].press(press["intent"])


# --- Input --------------------------------------------------------------------

## Global.profiles.menu_gate: every input event, first. True keeps it from the
## menus.
func gate(event: InputEvent, device: int) -> bool:
	var profiles := Global.profiles
	if device == ProfileService.MOUSE:
		if _splash and event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT:
			_start(Global.KEYBOARD)
			return true
		return false
	if device == ProfileService.NO_DEVICE:
		# Presses made by code (menu_repeat's held-direction repeats come
		# from player 1's controller): not while player 1 is in their picker.
		return _splash or _picking_slot(profiles.menu_device()) != -1
	var picking := _picking_slot(device)
	# The keyboard player typing a new profile's name gets every key.
	if picking != -1 and event is InputEventKey and _views[picking]["picker"].is_typing():
		_views[picking]["picker"].type_key(event)
		return true
	var press := menu_input.read(event)
	var intent: String = press.get("intent", "")
	if _splash:
		if intent in ["accept", "start"]:
			_start(device)
		return true
	if picking != -1:
		if intent != "":
			_views[picking]["picker"].press(intent)
		return true
	# A text box has focus: the keyboard types in it.
	if device == Global.KEYBOARD and profiles.allowed_in_menus(device) \
			and device != profiles.menu_device():
		return false
	if device == profiles.menu_device():
		if intent == "reroll" and not _typing_in_text_box(device):
			_open_picker(profiles.slot_of_device(device), device, true)
			return true
		return false
	if intent != "":
		_other_press(device, intent)
	return true


func _typing_in_text_box(device: int) -> bool:
	if device != Global.KEYBOARD:
		return false
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


## A press from a controller (or the keyboard) that isn't player 1's.
func _other_press(device: int, intent: String) -> void:
	var profiles := Global.profiles
	var slot := profiles.slot_of_device(device)
	if slot != -1:
		if intent == "reroll":
			_open_picker(slot, device, true)
		return
	if intent not in ["accept", "start"]:
		return
	# Take over a player whose controller disconnected, else join.
	var waiting := profiles.waiting_slot()
	if waiting != -1:
		profiles.reassign(waiting, device)
		return
	var free := profiles.free_slot(-1, _picking_slots())
	if free != -1:
		_open_picker(free, device, false)


## Someone pressed A (or clicked) to start: they choose a profile as player 1.
func _start(device: int) -> void:
	var slot := Global.profiles.free_slot(0)
	if slot == -1:
		return
	_splash = false
	_open_picker(slot, device, false)
	player_one_changed.emit()


func _open_picker(slot: int, device: int, switching: bool) -> void:
	var v := _views[slot]
	v["device"] = device
	v["drop"].show()
	v["picker"].open(slot, device, switching)
	_refresh()


func _on_picker_finished(changed: bool, slot: int) -> void:
	var v := _views[slot]
	v["drop"].hide()
	v["device"] = null
	var was_splash := _splash
	_splash = Global.profiles.player_one() == -1 and _picking_slots().is_empty()
	_refresh()
	if _splash != was_splash or changed:
		player_one_changed.emit()


## The slot whose picker `device` is using, or -1.
func _picking_slot(device: int) -> int:
	for i in _views.size():
		if _views[i]["drop"].visible and _views[i].get("device") == device:
			return i
	return -1


## Global.profiles.held_slots: cards choosing a profile for someone who
## isn't signed in yet stay put when player 1 leaves.
func _held_slots() -> Array:
	return _picking_slots().filter(func(i: int) -> bool:
		return not Global.profiles.is_signed_in_slot(i))


## Player 1 signed out and the others moved up: anyone who'd opened their
## own picker (to switch) closes it, as it's on their old card.
func _on_slots_moved(moves: Dictionary) -> void:
	for from: int in moves:
		var v := _views[from]
		if v["drop"].visible:
			v["drop"].hide()
			v["device"] = null


func _picking_slots() -> Array:
	var out := []
	for i in _views.size():
		if _views[i]["drop"].visible:
			out.append(i)
	return out


func _on_card_mouse(event: InputEvent, slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	var profiles := Global.profiles
	var kb := Global.KEYBOARD
	if _splash:
		_start(kb)
		return
	if _views[slot]["drop"].visible:
		if _views[slot].get("device") == kb:
			_views[slot]["picker"].click(get_global_mouse_position())
		return
	if _picking_slot(kb) != -1:
		return
	var own := profiles.slot_of_device(kb)
	if own == slot:
		_open_picker(slot, kb, true)
	elif own == -1 and not profiles.is_signed_in_slot(slot):
		_open_picker(slot, kb, false)


# --- Cards --------------------------------------------------------------------

func _build_card(row: HBoxContainer, slot: int) -> Dictionary:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)

	var style := StonePanelStyle.make(18, slot + 1) as StonePanelStyle
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_mouse.bind(slot))
	column.add_child(card)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)
	var tag := _label(vbox, 30, MUTED)
	var name_label := _label(vbox, 52, Color.WHITE)
	SlabStyle.style_label(name_label)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var status := ButtonPrompts.label("", Color.WHITE, 30, 6)
	vbox.add_child(status)

	# The profile picker drops down under the card.
	var drop := PanelContainer.new()
	drop.add_theme_stylebox_override("panel", StonePanelStyle.make(26, slot + 1))
	drop.mouse_filter = Control.MOUSE_FILTER_STOP
	drop.gui_input.connect(_on_card_mouse.bind(slot))
	drop.hide()
	column.add_child(drop)
	var picker := ProfilePicker.new()
	picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picker.finished.connect(_on_picker_finished.bind(slot))
	drop.add_child(picker)
	return {"column": column, "card": card, "style": style, "tag": tag, "name": name_label,
		"status": status, "drop": drop, "picker": picker, "device": null}


func _refresh() -> void:
	var profiles := Global.profiles
	visible = not _splash
	var lead := profiles.player_one()
	for i in _views.size():
		var v := _views[i]
		var entry: Dictionary = profiles.session[i]
		var picking: bool = v["drop"].visible
		var style: StonePanelStyle = v["style"]
		v["tag"].text = "P%d" % (i + 1)
		if entry.is_empty():
			style.tint = EMPTY_TINT
			style.rim_color = RIM if picking else Color.TRANSPARENT
			v["name"].text = "Choosing..." if picking else " "
			v["name"].modulate = Color.WHITE
			# (Nobody joins till player 1 has signed in.)
			ButtonPrompts.set_text(v["status"], "Press {A} to join" if lead != -1 and not picking
				else " ")
			v["status"].modulate = MUTED
			continue
		style.tint = Color.WHITE
		# Player 1's card has the gold rim: they drive the menus.
		style.rim_color = LEAD_RIM if i == lead else RIM
		v["name"].text = entry["name"]
		# (A guest's name says it already.)
		var kind: String = "" if entry["kind"] == ProfileService.KIND_GUEST \
			else KIND_TEXT.get(entry["kind"], "")
		v["tag"].text = "P%d   %s" % [i + 1, kind] if kind != "" else "P%d" % (i + 1)
		if not entry["connected"]:
			ButtonPrompts.set_text(v["status"], "Disconnected: {A} on a controller")
			v["status"].modulate = WARN
		elif picking:
			ButtonPrompts.set_text(v["status"], " ")
		else:
			ButtonPrompts.set_text(v["status"], "{Y} switch / sign out")
			v["status"].modulate = MUTED


func _label(parent: Node, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
