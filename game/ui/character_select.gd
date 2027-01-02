extends Control
## Everyone goes through the steps in their own card at their own pace. Anyone
## whose squad changes is un-readied, to look again. NPCs and dummies are for
## testing, so a run with one doesn't go in the high score tables.

const MenuInput := preload("res://game/ui/menu_input.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const AttributeBar := preload("res://game/ui/attribute_bar.gd")
const Hearts := preload("res://game/ui/hearts.gd")
const KitList := preload("res://game/ui/kit_list.gd")
const LoadoutView := preload("res://game/ui/loadout_view.gd")
const PlayerSprite := preload("res://game/player/player_sprite.gd")
const PlayerSkins := preload("res://game/player/player_skins.gd")
const ButtonPrompts := preload("res://game/ui/button_prompts.gd")
const MenuDecals := preload("res://game/ui/menu_decals.gd")
const SandboxEditor := preload("res://game/ui/sandbox_editor.gd")
const BossTest := preload("res://game/waves/boss_test.gd")
const DummySquad := preload("res://game/net/dummy_squad.gd")
const PlayerBot := preload("res://game/player/player_bot.gd")
const ModifiersMenu := preload("res://game/ui/modifiers_menu.gd")
const BraidModifiers := preload("res://game/braid/braid_modifiers.gd")
const StonePanelStyle := preload("res://game/ui/stone_panel_style.gd")
const ProfilePicker := preload("res://game/profiles/profile_picker.gd")
const WaveSummary := preload("res://game/ui/wave_summary.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeProgressCard := preload("res://game/siege/siege_progress_card.gd")
const Kits := preload("res://game/kits/kits.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")
enum Step { CLASS, KIT, SKIN }
## Time for it to start and join, so a second press doesn't add another.
const DUMMY_JOIN_WAIT := 4.0
const EMPTY_COLOR := Color(0.18, 0.2, 0.18)
const EMPTY_TINT := Color(0.75, 0.75, 0.75)
## Clear of the tablet's raised border (6 texels = 30 UI units) with room to
## spare. Four slots and their gaps still fit the 2880 layout.
const CARD_MARGIN := 56.0
const SLOT_WIDTH := 660.0
const SQUAD_WIDTH := 660.0
## Thinner than a card's: the boxes are short.
const SQUAD_MARGIN := 40.0
const RIM_IDLE_ALPHA := 0.45
## Both pages get the same room, so turning one (or changing class on it) doesn't
## resize every card.
const CARD_TABS := ["STATS", "DEFENSES"]
const CARD_TAB_BG := Color(0, 0, 0, 0.35)
const KIT_TAB_BG := Color(0, 0, 0, 0.6)
const CARD_PAGE_HEIGHT := 724.0
const SIEGE_STATS_GAP := 22
const STATS_GAP := 10
const CARD_GAP := 6
const CLASS_GAP := 20
# Every step of a card gets the same room, so that nobody's card changes size
# as another player moves on. Enough for the wordiest class's kits, and about
# all a Squads lobby has.
const STEP_HEIGHT := 932.0
const SIEGE_STEP_HEIGHT := 1114.0
const SKIN_SCALE := 1864.0 / 360.0
const SKIN_HEIGHT := 36.0 * SKIN_SCALE
const SKIN_GAP := 24
const DOT_SIZE := 22.0
const DOT_SIZE_HERE := 32.0
const DOT_AHEAD := Color(1, 1, 1, 0.22)
const OUTLINE_COLOR := Color(0.2, 0.11, 0.04)
const TRACK_COLOR := Color(0.11, 0.12, 0.12)
const POSITIVE_COLOR := AttributeBar.POSITIVE_COLOR
const NEGATIVE_COLOR := AttributeBar.NEGATIVE_COLOR
const TAB_MUTED := Color(0.55, 0.55, 0.55)
const WARN_COLOR := Color(1, 0.5, 0.4)
## A longer hint (a Squads Campaign lobby's, with {VIEW}) shrinks a step at a
## time, by whole pixels of the font, down to HINT_MIN_FONT_SIZE.
const HINT_FONT_SIZE := 56
const HINT_MAX_WIDTH := 2780.0
const HINT_MIN_FONT_SIZE := 40


@onready var background: TextureRect = %Background
@onready var heading_label: Label = %Heading
@onready var squads_bar: HBoxContainer = %SquadsBar
@onready var slots_box: HBoxContainer = %Slots
@onready var hint_label: RichTextLabel = %Hint

## A slot's index is its player's Global.profiles slot.
var slots: Array[Dictionary] = []
var views: Array[Dictionary] = []
var squad_views: Array[Dictionary] = []
var _last_mates: Variant = null
var menu_input := MenuInput.new()
var sandbox_editor: Control
var sandbox_slot := -1
var modifiers_menu: Control
var last_game_screen: CanvasLayer
var dummy_button: Button
var dummy_mate_button: Button
var _dummy_wait := 0.0
var _squads_before_dummy := 0
var npc_button: Button
var _boards := 0


func _ready() -> void:
	add_to_group(StonePanelStyle.MEADOW_MENUS)
	menu_input.repeats = ["up", "down", "left", "right"]
	resized.connect(_fit_background)
	_fit_background()
	MenuDecals.attach(background, 1)
	StonePanelStyle.back_hint(hint_label)
	for i in Global.MAX_PLAYERS:
		slots.append({})
		views.append(_build_slot_view(i))
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	Global.profiles.session_changed.connect(_on_session_changed)
	Global.profiles.slots_moved.connect(_on_slots_moved)
	Global.profiles.held_slots = _held_slots
	if Squads.is_active():
		_setup_squads()
	_join_signed_in()
	_restore_lineup()
	_build_back_button()
	if Global.sandbox_enabled():
		_build_npc_button()
	_refresh()
	# So beginning doesn't hitch.
	Global.preload_game_scene()


func _join_signed_in() -> void:
	for i in slots.size():
		if Global.profiles.is_signed_in_slot(i):
			_join_as_signed_in(i)


func _join_as_signed_in(i: int) -> void:
	var last := Global.last_played(i)
	var character: int = last["character"]
	if character < 0 or not _is_offered(character) or _is_locked(character, i):
		character = _free_character()
	slots[i] = {"device": Global.profiles.session[i]["device"], "character": character,
		"skin": last["skin"], "step": Step.CLASS, "ready": false, "bot": false, "picking": false}


func _is_shown(character: int, except_idx: int) -> bool:
	for i in slots.size():
		if i != except_idx and not slots[i].is_empty() and slots[i]["character"] == character:
			return true
	return false


func _free_character() -> int:
	for c in Global.CHARACTERS.size():
		if not _is_shown(c, -1) and _is_offered(c):
			return c
	return 0


func _restore_lineup() -> void:
	if not Global.sandbox_enabled():
		return
	for p: Dictionary in Global.last_lineup:
		if not p.get("bot", false):
			continue
		var slot := int(p.get("slot", -1))
		var character := int(p.get("character", 0))
		if slot < 0 or slot >= slots.size() or not slots[slot].is_empty() \
				or Global.profiles.is_signed_in_slot(slot):
			continue
		if character < 0 or character >= Global.CHARACTERS.size() or not _is_offered(character):
			continue
		slots[slot] = {"device": int(p.get("device", PlayerBot.device_for(slot))),
			"character": character, "skin": posmod(int(p.get("skin", 0)), PlayerSkins.count()),
			"step": Step.CLASS, "ready": true, "name": str(p.get("name", "NPC %d" % (slot + 1))), "bot": true,
			"picking": false}


func _fit_background() -> void:
	background.scale = Vector2.ONE * Global.MENU_GRASS_SCALE
	background.size = size / Global.MENU_GRASS_SCALE


func _setup_squads() -> void:
	# To save vertical space.
	heading_label.hide()
	squads_bar.show()
	squads_bar.get_parent().move_child(squads_bar, slots_box.get_index())
	for i in Squads.MAX_SQUADS:
		squad_views.append(_build_squad_view(i))
	Squads.roster_changed.connect(_refresh)
	Squads.game_starting.connect(_start_game)
	if Squads.is_host() and Global.sandbox_enabled():
		_build_dummy_button()


func _input(event: InputEvent) -> void:
	# The sandbox loadout screen (or the modifiers page, or the last game's
	# screen) takes all input while it's open.
	if sandbox_editor or modifiers_menu or last_game_screen:
		return
	# The keyboard player typing a new profile's name gets every key.
	var kb := _slot_of(Global.KEYBOARD)
	if kb != -1 and slots[kb]["picking"] and event is InputEventKey \
			and views[kb]["picker"].is_typing():
		get_viewport().set_input_as_handled()
		views[kb]["picker"].type_key(event)
		return
	if event.is_action_pressed("stats_menu") and not event.is_echo() \
			and not Global.last_run.is_empty():
		get_viewport().set_input_as_handled()
		_open_last_game()
		return
	var press := menu_input.read(event)
	if press.is_empty():
		return
	var intent: String = press["intent"]
	var idx := _slot_of(press["device"])
	if idx != -1 and slots[idx]["picking"]:
		get_viewport().set_input_as_handled()
		views[idx]["picker"].press(intent)
		return
	if intent == "reroll":
		if idx != -1 and _connected(idx):
			get_viewport().set_input_as_handled()
			_open_picker(idx, true)
		return
	if intent == "start":
		intent = "accept"
	elif intent == "prev_tab":
		intent = "left"
	elif intent == "next_tab":
		intent = "right"
	if intent == "bank" and _is_siege():
		if idx != -1 and _connected(idx):
			get_viewport().set_input_as_handled()
			_turn_card(idx)
		return
	if intent == "bank":
		if press["device"] == Global.profiles.menu_device() and Squads.sharing_allowed() \
				and Squads.is_active():
			get_viewport().set_input_as_handled()
			_move_to_next_squad()
		return
	if intent not in ["accept", "back", "left", "right", "up", "down"]:
		return
	get_viewport().set_input_as_handled()
	_handle(press["device"], intent)


func _handle(device: int, intent: String) -> void:
	var idx := _slot_of(device)
	if idx != -1 and slots[idx]["picking"]:
		views[idx]["picker"].press(intent)
		return

	if intent == "back":
		if idx != -1 and _step_back(idx):
			_refresh()
		elif device == Global.profiles.menu_device():
			_go_back()
		return

	if idx == -1:
		if intent == "accept":
			_join(device)
		_refresh()
		return

	var slot := slots[idx]
	if not _connected(idx):
		return  # Waiting for its controller.
	match intent:
		"left", "right":
			_change(idx, -1 if intent == "left" else 1)
		"up", "down":
			if slot["step"] == Step.KIT:
				_change(idx, -1 if intent == "up" else 1)
		"accept":
			if not slot["ready"]:
				if slot["step"] == Step.CLASS and _is_sandbox(slot["character"]):
					_open_sandbox_editor(idx)
				elif not _is_locked(slot["character"], idx):
					_step_on(idx)
			elif _all_ready():
				if not Squads.is_active():
					if not _open_modifiers():
						_start_game()
					return
				# Squads: the host starts everyone at once (via game_starting).
				if Squads.is_host() and Squads.all_squads_ready():
					if _open_modifiers() or Squads.start_game():
						return
	_refresh()


func _steps_of(idx: int) -> Array:
	if not Kits.of_class(_class_of(idx)).is_empty():
		return [Step.CLASS, Step.KIT, Step.SKIN]
	return [Step.CLASS, Step.SKIN]


func _step_on(idx: int) -> void:
	var steps := _steps_of(idx)
	var next := steps.find(slots[idx]["step"]) + 1
	if next < steps.size():
		slots[idx]["step"] = steps[next]
	else:
		slots[idx]["ready"] = true


func _step_back(idx: int) -> bool:
	if slots[idx]["ready"]:
		slots[idx]["ready"] = false
		return true
	var steps := _steps_of(idx)
	var at := steps.find(slots[idx]["step"])
	if at <= 0:
		return false
	slots[idx]["step"] = steps[at - 1]
	return true


func _change(idx: int, dir: int) -> void:
	var slot := slots[idx]
	if slot["ready"]:
		return
	match slot["step"]:
		Step.CLASS:
			_cycle(idx, dir)
		Step.KIT:
			_cycle_kit(idx, dir)
		Step.SKIN:
			slot["skin"] = posmod(slot["skin"] + dir, PlayerSkins.count())


func _turn_card(idx: int) -> void:
	if slots[idx]["step"] != Step.CLASS:
		return
	var class_id: String = Global.CHARACTERS[slots[idx]["character"]]["class"]
	slots[idx]["progress"] = posmod(slots[idx].get("progress", 0) + 1, SiegeProgressCard.pages(class_id) + 1)
	_refresh()


## Nothing here changes meanwhile, but in a Squads game the others carry on, and
## the host starting still starts us.
func _open_last_game() -> void:
	last_game_screen = WaveSummary.new()
	add_child(last_game_screen)
	last_game_screen.continued.connect(func() -> void: last_game_screen = null)
	last_game_screen.show_replay(Global.last_run)


func _go_back() -> void:
	Global.return_to_menu = true
	Global.go_to_title()


func _join(device: int) -> void:
	var profiles := Global.profiles
	var signed_in := profiles.slot_of_device(device)
	if signed_in != -1:
		if not slots[signed_in].is_empty() and slots[signed_in]["bot"]:
			slots[signed_in] = {}  # An NPC makes way.
		if slots[signed_in].is_empty():
			_join_as_signed_in(signed_in)
		return
	var waiting := profiles.waiting_slot()
	if waiting != -1:
		profiles.reassign(waiting, device)
		return
	var taken := []
	for i in slots.size():
		if not slots[i].is_empty():
			taken.append(i)
	var free := profiles.free_slot(-1, taken)
	if free == -1:
		return
	slots[free] = {"device": device, "character": _free_character(), "skin": 0,
		"step": Step.CLASS, "ready": false, "bot": false, "picking": false}
	_open_picker(free, false)


func _open_picker(idx: int, switching: bool) -> void:
	var slot := slots[idx]
	if slot["bot"]:
		return
	slot["ready"] = false
	slot["picking"] = true
	var picker: ProfilePicker = views[idx]["picker"]
	picker.accent = Global.CHARACTERS[slot["character"]]["color"].lerp(Color.WHITE, 0.35)
	picker.open(idx, slot["device"], switching)
	_refresh()


func _on_picker_finished(changed: bool, idx: int) -> void:
	var slot := slots[idx]
	if slot.is_empty() or not slot["picking"]:
		return  # Player 1 signed out here and someone moved up into it.
	slot["picking"] = false
	if not Global.profiles.is_signed_in_slot(idx):
		slots[idx] = {}  # Backed out, or signed out.
		if _nobody_left():
			return
	elif changed and Global.profiles.profile_id(idx) != "":
		var device: int = slot["device"]
		slots[idx] = {}
		_join_as_signed_in(idx)
		slots[idx]["device"] = device
	_refresh()


func _on_session_changed() -> void:
	var profiles := Global.profiles
	for i in slots.size():
		var s := slots[i]
		if s.is_empty() or s["bot"] or s["picking"]:
			continue
		if not profiles.is_signed_in_slot(i):
			slots[i] = {}
		else:
			s["device"] = profiles.session[i]["device"]
	if _nobody_left():
		return
	_refresh()


func _nobody_left() -> bool:
	if Global.profiles.player_one() != -1 or _picking_count() > 0:
		return false
	Global.go_to_title.call_deferred()
	return true


func _held_slots() -> Array:
	var out := []
	for i in slots.size():
		if not slots[i].is_empty() and not Global.profiles.is_signed_in_slot(i):
			out.append(i)
	return out


## Anyone mid-switch closes their picker, which was on the old card.
func _on_slots_moved(moves: Dictionary) -> void:
	var moved := {}
	for from: int in moves:
		var card := slots[from]
		if not card.is_empty():
			card["picking"] = false
			moved[moves[from]] = card
		slots[from] = {}
	for to: int in moved:
		slots[to] = moved[to]


func _exit_tree() -> void:
	if Global.profiles.held_slots == _held_slots:
		Global.profiles.held_slots = Callable()


func _connected(idx: int) -> bool:
	var s := slots[idx]
	if s.is_empty() or s["bot"] or not Global.profiles.is_signed_in_slot(idx):
		return true
	return Global.profiles.session[idx]["connected"]


func _slot_name(idx: int) -> String:
	var s := slots[idx]
	if not s.is_empty() and s["bot"]:
		return str(s.get("name", ""))
	return Global.profiles.player_name(idx)


func _cycle(idx: int, dir: int) -> void:
	var c: int = slots[idx]["character"]
	for _i in Global.CHARACTERS.size():
		c = posmod(c + dir, Global.CHARACTERS.size())
		if _is_offered(c) and not _is_locked(c, idx):
			break
	slots[idx]["character"] = c


func _shared_unlocks() -> Dictionary:
	return Squads.shared_unlocks() if Squads.is_active() else _local_unlocks()


func _local_unlocks() -> Dictionary:
	var out := {}
	for i in slots.size():
		if not slots[i].is_empty() and not slots[i]["bot"] and not slots[i]["picking"]:
			Unlocks.merge(out, Global.unlocks.owned(Global.challenges.who_for_slot(i)))
	return out


func _class_of(idx: int) -> String:
	return Global.CHARACTERS[slots[idx]["character"]]["class"]


func _own_unlocks(idx: int) -> Dictionary:
	return Global.unlocks.owned(Global.challenges.who_for_slot(idx))


# A guest's unlocks don't last, so it may not be theirs any more.
func _kit_of(idx: int) -> String:
	if slots[idx]["bot"]:
		return Kits.STANDARD
	var class_id := _class_of(idx)
	var picked: Dictionary = slots[idx].get("kits", {})
	var kit: String = picked.get(class_id, Global.last_kit(idx, class_id))
	return kit if kit in Unlocks.playable_kits(class_id, _own_unlocks(idx)) else Kits.STANDARD


func _cycle_kit(idx: int, dir: int) -> void:
	var kits := Unlocks.playable_kits(_class_of(idx), _own_unlocks(idx))
	_pick_kit(idx, kits[posmod(kits.find(_kit_of(idx)) + dir, kits.size())])


func _pick_kit(idx: int, kit: String) -> void:
	if not slots[idx].has("kits"):
		slots[idx]["kits"] = {}
	slots[idx]["kits"][_class_of(idx)] = kit


func _is_locked(character: int, except_idx: int) -> bool:
	for i in slots.size():
		var s := slots[i]
		if i != except_idx and not s.is_empty() and s["character"] == character \
				and (s["ready"] or s["step"] != Step.CLASS):
			return true
	return false


func _is_offered(character: int) -> bool:
	return not _is_sandbox(character) or Global.sandbox_enabled()


func _is_sandbox(character: int) -> bool:
	return Global.CHARACTERS[character].get("sandbox", false)


func _open_sandbox_editor(idx: int) -> void:
	if sandbox_editor or _is_locked(slots[idx]["character"], idx):
		return
	sandbox_slot = idx
	sandbox_editor = SandboxEditor.new()
	sandbox_editor.finished.connect(_on_sandbox_editor_finished)
	add_child(sandbox_editor)


func _on_sandbox_editor_finished(confirmed: bool) -> void:
	sandbox_editor = null
	var idx := sandbox_slot
	sandbox_slot = -1
	if confirmed and idx >= 0 and not slots[idx].is_empty() \
			and _is_sandbox(slots[idx]["character"]) and not _is_locked(slots[idx]["character"], idx):
		_step_on(idx)
	_refresh()


func _slot_of(device: int) -> int:
	for i in slots.size():
		if not slots[i].is_empty() and slots[i]["device"] == device:
			return i
	return -1


func _joined_count() -> int:
	var n := 0
	for s in slots:
		if not s.is_empty():
			n += 1
	return n


func _ready_count() -> int:
	var n := 0
	for s in slots:
		if not s.is_empty() and s["ready"]:
			n += 1
	return n


func _all_ready() -> bool:
	if _joined_count() == 0:
		return false
	for s in slots:
		if not s.is_empty() and (not s["ready"] or s["picking"]):
			return false
	return true


func _start_game() -> void:
	var chosen: Array[Dictionary] = []
	for i in slots.size():
		var s := slots[i]
		if s.is_empty():
			continue
		var bot: bool = s["bot"]
		var profile := "" if bot else Global.profiles.profile_id(i)
		var class_id := _class_of(i)
		var entry := {"slot": i, "device": s["device"], "character": s["character"],
			"skin": s["skin"], "name": _slot_name(i), "profile": profile, "bot": bot,
			"kit": _kit_of(i), "raised_cap": Unlocks.CAP in _shared_unlocks().get(class_id, [])}
		chosen.append(entry)
		var last_kits: Variant = Global.profiles.get_value(profile, "last_kits", {})
		last_kits = last_kits.duplicate() if last_kits is Dictionary else {}
		last_kits.merge(s.get("kits", {}), true)
		Global.profiles.set_value(profile, "last_kits", last_kits)
		Global.profiles.set_value(profile, "last_class", class_id)
		Global.profiles.set_value(profile, "last_skin", s["skin"])
	Global.start_game(chosen)


func _wants_modifiers() -> bool:
	return Global.current_mode() == Global.MODE_BRAID and BraidModifiers.page_unlocked() \
		and (not Squads.is_active() or Squads.is_host())


func _open_modifiers() -> bool:
	if not _wants_modifiers() or modifiers_menu:
		return false
	modifiers_menu = ModifiersMenu.new()
	modifiers_menu.finished.connect(_on_modifiers_finished)
	add_child(modifiers_menu)
	return true


func _on_modifiers_finished(confirmed: bool) -> void:
	modifiers_menu = null
	if confirmed and _all_ready():
		if not Squads.is_active():
			_start_game()
			return
		# Someone may have un-readied meanwhile: then we stay here.
		if Squads.start_game(Global.campaign_modifiers):
			return
	_refresh()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	menu_input.forget(device)
	var idx := _slot_of(device)
	if idx != -1 and not slots[idx]["bot"]:
		if slots[idx]["picking"] or not Global.profiles.is_signed_in_slot(idx):
			slots[idx] = {}
		else:
			slots[idx]["ready"] = false
		if idx == sandbox_slot and sandbox_editor:
			sandbox_editor.queue_free()
			sandbox_editor = null
			sandbox_slot = -1
		_refresh()


func _on_slot_mouse(event: InputEvent, i: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if slots[i].get("bot", false):
		_on_npc_mouse(event, i)
		accept_event()
		return
	var kb := Global.KEYBOARD
	var own := _slot_of(kb)
	var picking: bool = own == i and slots[i]["picking"]
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if own == -1:
				if slots[i].is_empty():
					_join(kb)
					_refresh()
			elif picking:
				views[i]["picker"].click(get_global_mouse_position())
			elif own == i and _on(views[i]["tabs"]):
				_turn_card(i)
			elif own == i:
				_click(i)
		MOUSE_BUTTON_RIGHT:
			if own == i and not picking and _step_back(i):
				_refresh()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
			if own == i and not picking:
				_handle(kb, "left")
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			if own == i and not picking:
				_handle(kb, "right")
		_:
			return
	accept_event()


func _click(i: int) -> void:
	if slots[i]["ready"]:
		_handle(Global.KEYBOARD, "accept")
		return
	for arrows: Array in views[i]["arrows"].values():
		if _on(arrows[0]) or _on(arrows[1]):
			_handle(Global.KEYBOARD, "left" if _on(arrows[0]) else "right")
			return
	if _on(views[i]["square"]):
		_handle(Global.KEYBOARD, "right")
		return
	var clicked: Variant = views[i]["kits"].kit_at(get_global_mouse_position()) if _on(views[i]["kits"]) else null
	if clicked == null or clicked == _kit_of(i):
		_handle(Global.KEYBOARD, "accept")
	elif clicked in Unlocks.playable_kits(_class_of(i), _own_unlocks(i)):
		_pick_kit(i, clicked)
		_refresh()


func _on(control: Control) -> bool:
	return control.is_visible_in_tree() and control.get_global_rect().has_point(get_global_mouse_position())


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


func _build_back_button() -> void:
	var back := Button.new()
	back.text = "< Back"
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_size_override("font_size", 48)
	back.custom_minimum_size = Vector2(300, 100)
	back.position = Vector2(40, 40)
	back.pressed.connect(_go_back)
	add_child(back)


func _build_dummy_button() -> void:
	dummy_button = Button.new()
	dummy_button.text = "+ Dummy squad"
	dummy_button.tooltip_text = "Testing: start another copy of the game that joins as a squad of one idle player."
	dummy_button.focus_mode = Control.FOCUS_NONE
	dummy_button.add_theme_font_size_override("font_size", 48)
	dummy_button.custom_minimum_size = Vector2(480, 100)
	dummy_button.anchor_left = 1.0
	dummy_button.anchor_right = 1.0
	dummy_button.offset_left = -520
	dummy_button.offset_right = -40
	dummy_button.offset_top = 160
	dummy_button.offset_bottom = 260
	dummy_button.pressed.connect(_add_dummy_squad.bind(false))
	add_child(dummy_button)
	if not Squads.sharing_allowed():
		return
	dummy_mate_button = Button.new()
	dummy_mate_button.text = "+ Dummy teammate"
	dummy_mate_button.tooltip_text = "Testing: start another copy of the game that joins the host's squad (sharing its lane) with one idle player."
	dummy_mate_button.focus_mode = Control.FOCUS_NONE
	dummy_mate_button.add_theme_font_size_override("font_size", 48)
	dummy_mate_button.custom_minimum_size = Vector2(480, 100)
	dummy_mate_button.anchor_left = 1.0
	dummy_mate_button.anchor_right = 1.0
	dummy_mate_button.offset_left = -520
	dummy_mate_button.offset_right = -40
	dummy_mate_button.offset_top = 280
	dummy_mate_button.offset_bottom = 380
	dummy_mate_button.pressed.connect(_add_dummy_squad.bind(true))
	add_child(dummy_mate_button)


func _build_npc_button() -> void:
	npc_button = Button.new()
	npc_button.text = "+ NPC player"
	npc_button.tooltip_text = "Testing: add a computer-controlled teammate. Click its slot to change its character, right-click to remove it."
	npc_button.focus_mode = Control.FOCUS_NONE
	npc_button.add_theme_font_size_override("font_size", 48)
	npc_button.custom_minimum_size = Vector2(480, 100)
	npc_button.anchor_left = 1.0
	npc_button.anchor_right = 1.0
	npc_button.offset_left = -520
	npc_button.offset_right = -40
	npc_button.offset_top = 40
	npc_button.offset_bottom = 140
	npc_button.pressed.connect(_add_npc)
	add_child(npc_button)


func _add_npc() -> void:
	for i in slots.size():
		# Not a signed-in player's slot: they may come back to it.
		if not slots[i].is_empty() or Global.profiles.is_signed_in_slot(i):
			continue
		var device := PlayerBot.device_for(i)
		var taken := []
		for other in slots:
			if not other.is_empty():
				taken.append(other["character"])
		var first := 0
		for c in Global.CHARACTERS.size():
			if c not in taken and not _is_sandbox(c):
				first = c
				break
		slots[i] = {"device": device, "character": first - 1, "skin": 0, "ready": false,
			"step": Step.CLASS, "name": "NPC %d" % (i + 1), "bot": true, "picking": false}
		_cycle_npc(i, 1)
		break
	_refresh()


## Never the sandbox one: it needs its loadout set by hand.
func _cycle_npc(i: int, dir: int) -> void:
	var s := slots[i]
	s["ready"] = false
	var c: int = s["character"]
	for _k in Global.CHARACTERS.size():
		c = posmod(c + dir, Global.CHARACTERS.size())
		if not _is_sandbox(c) and not _is_locked(c, i):
			break
	s["character"] = c
	s["ready"] = true


func _on_npc_mouse(event: InputEventMouseButton, i: int) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			_cycle_npc(i, 1)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
			_cycle_npc(i, -1)
		MOUSE_BUTTON_RIGHT:
			slots[i] = {}
		_:
			return
	_refresh()


func _add_dummy_squad(teammate: bool) -> void:
	if DummySquad.launch(teammate) == -1:
		(dummy_mate_button if teammate else dummy_button).text = "Couldn't start one"
		return
	_dummy_wait = DUMMY_JOIN_WAIT
	_squads_before_dummy = Squads.roster.size()
	_refresh_dummy_button()


func _refresh_dummy_button() -> void:
	if dummy_button == null:
		return
	if Squads.roster.size() > _squads_before_dummy:
		_dummy_wait = 0.0  # It's in.
	var full := Squads.roster.size() >= Squads.MAX_SQUADS
	dummy_button.disabled = full or _dummy_wait > 0.0
	dummy_button.text = "Joining..." if _dummy_wait > 0.0 and not full else "+ Dummy squad"
	if dummy_mate_button:
		var room := Squads.team_player_count(Squads.my_team()) < Squads.MAX_TEAM_PLAYERS
		dummy_mate_button.disabled = full or _dummy_wait > 0.0 or not room
		dummy_mate_button.text = "Joining..." if _dummy_wait > 0.0 and not full else "+ Dummy teammate"


func _process(delta: float) -> void:
	if sandbox_editor or modifiers_menu or last_game_screen:
		menu_input.release_all()
	else:
		for press in menu_input.held_repeats(delta):
			var idx := _slot_of(press["device"])
			if press["device"] == Global.KEYBOARD and idx != -1 and slots[idx]["picking"] \
					and views[idx]["picker"].is_typing():
				continue
			# There are few enough classes and kits to overshoot.
			if press["intent"] in ["left", "right"] and (idx == -1 or slots[idx]["step"] != Step.SKIN):
				continue
			_handle(press["device"], press["intent"])
	if _dummy_wait > 0.0:
		_dummy_wait -= delta
		if _dummy_wait <= 0.0:
			_refresh_dummy_button()


## Its own copy, so its tint and rim can change.
func _board_style(margin: float) -> StonePanelStyle:
	var style := get_theme_stylebox("panel", "PanelContainer").duplicate() as StonePanelStyle
	style.set_content_margin_all(margin)
	_boards += 1
	style.variation = _boards
	return style


func _build_slot_view(i: int) -> Dictionary:
	var style := _board_style(CARD_MARGIN)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(SLOT_WIDTH, 0)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(_on_slot_mouse.bind(i))
	slots_box.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", CARD_GAP)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var tag_label := _label(vbox, "", 44)
	var dots := _build_step_dots(vbox)
	var class_style := StyleBoxFlat.new()
	class_style.set_corner_radius_all(10)
	class_style.content_margin_left = 28
	class_style.content_margin_right = 28
	class_style.content_margin_top = 4
	class_style.content_margin_bottom = 4
	var class_tab := PanelContainer.new()
	class_tab.add_theme_stylebox_override("panel", class_style)
	var name_label := _label(class_tab, "", 56)
	var arrows := {Step.CLASS: _add_between_arrows(vbox, class_tab, 52)}

	var body := VBoxContainer.new()
	body.custom_minimum_size.y = SIEGE_STEP_HEIGHT if _is_siege() else STEP_HEIGHT
	vbox.add_child(body)
	var pages := {}
	for step: Step in Step.values():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", CARD_GAP)
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(page)
		pages[step] = page
	var width := SLOT_WIDTH - CARD_MARGIN * 2.0

	if not _is_siege():
		pages[Step.CLASS].add_theme_constant_override("separation", CLASS_GAP)
	var blurb := _label(pages[Step.CLASS], "", 32)
	blurb.modulate = Color(1, 1, 1, 0.7)
	# Siege's tabs leave less room.
	var loadout := LoadoutView.new(3 if _is_siege() else 5)
	pages[Step.CLASS].add_child(loadout)
	var tabs := _build_card_tabs()
	pages[Step.CLASS].add_child(tabs["row"])
	var tab_page := VBoxContainer.new()
	tab_page.add_theme_constant_override("separation", CARD_GAP)
	pages[Step.CLASS].add_child(tab_page)
	if _is_siege():
		tab_page.custom_minimum_size.y = CARD_PAGE_HEIGHT
	var progress := SiegeProgressCard.new(width)
	tab_page.add_child(progress)
	var stats := _build_stats(tab_page)

	var kit_title := _label(null, "Choose a kit", 44)
	arrows[Step.KIT] = _add_between_arrows(pages[Step.KIT], kit_title, 44)
	var kits := KitList.new(width)
	kits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages[Step.KIT].add_child(kits)

	var kit_style: StyleBoxFlat = class_style.duplicate()
	kit_style.bg_color = KIT_TAB_BG
	var kit_tab := PanelContainer.new()
	kit_tab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kit_tab.add_theme_stylebox_override("panel", kit_style)
	pages[Step.SKIN].add_theme_constant_override("separation", SKIN_GAP)
	pages[Step.SKIN].add_child(kit_tab)
	var kit_label := _label(kit_tab, "", 48)
	var skin_label := _label(null, "", 48)
	arrows[Step.SKIN] = _add_between_arrows(pages[Step.SKIN], skin_label, 48)
	# On the same spot however tall the skin is.
	var square := TextureRect.new()
	square.custom_minimum_size = Vector2(width, SKIN_HEIGHT)
	square.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	square.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	square.material = PlayerSprite.make_material(EMPTY_COLOR)
	# The screen otherwise filters smoothly.
	square.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Beside the card's contents, not among them, so it's in the middle of the
	# card whatever room those take.
	var nobody := square.duplicate() as TextureRect
	nobody.material = PlayerSprite.make_material(EMPTY_COLOR)
	nobody.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nobody.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_preview(nobody, EMPTY_COLOR, 0.5)
	_show_skin(nobody, 0)
	panel.add_child(nobody)
	var stand := VBoxContainer.new()
	stand.alignment = BoxContainer.ALIGNMENT_END
	stand.custom_minimum_size = Vector2(width, SKIN_HEIGHT)
	stand.add_child(square)
	pages[Step.SKIN].add_child(stand)

	var picker := ProfilePicker.new()
	picker.max_rows = 4
	picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker.finished.connect(_on_picker_finished.bind(i))
	picker.hide()
	body.add_child(picker)

	var status := ButtonPrompts.label("", Color.WHITE, 56, 10)
	status.add_theme_font_override("normal_font", UiFonts.BOLD)
	status.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	# The same height for "{A} next" and "READY!", so the card doesn't shrink.
	ButtonPrompts.keep_icon_height(status)
	vbox.add_child(status)
	# Clicks anywhere on the slot reach the panel (see _on_slot_mouse).
	_ignore_mouse(vbox)

	return {
		"style": style, "tag": tag_label, "picker": picker, "dots": dots, "pages": pages,
		"arrows": arrows, "name": name_label, "class_style": class_style, "status": status,
		"blurb": blurb, "loadout": loadout,
		"stats": stats["grid"], "bars": stats["bars"], "values": stats["values"],
		"tabs": tabs["row"], "tab_styles": tabs["styles"], "tab_labels": tabs["labels"], "progress": progress,
		"kits": kits, "square": square, "nobody": nobody, "skin": skin_label, "kit": kit_label, "kit_tab": kit_tab,
	}


# As tall with the icons hidden as shown, so the row doesn't jump.
func _add_between_arrows(parent: Node, middle: Control, icon_size: int) -> Array[Control]:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size.y = roundi(icon_size * ButtonPrompts.ICON_SCALE)
	parent.add_child(row)
	var arrows: Array[Control] = [ButtonPrompts.label("{LB}", TAB_MUTED, icon_size),
		ButtonPrompts.label("{RB}", TAB_MUTED, icon_size)]
	row.add_child(arrows[0])
	row.add_child(middle)
	row.add_child(arrows[1])
	return arrows


func _build_step_dots(parent: Node) -> Dictionary:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var out := {"row": row}
	for step: Step in Step.values():
		# Room for a big one, so they stay put as it moves along.
		var spot := CenterContainer.new()
		spot.custom_minimum_size = Vector2.ONE * DOT_SIZE_HERE
		row.add_child(spot)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", StyleBoxFlat.new())
		spot.add_child(dot)
		out[step] = dot
	return out


func _build_stats(parent: Node) -> Dictionary:
	var stats := GridContainer.new()
	stats.columns = 3
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", SIEGE_STATS_GAP if _is_siege() else STATS_GAP)
	parent.add_child(stats)
	var bars: Array = []
	var values: Array = []
	for attr in CharacterClasses.ATTRIBUTES:
		var attr_name := _label(stats, attr["name"], 32)
		attr_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		attr_name.custom_minimum_size.x = 190
		# Lives is a heart count, so it gets hearts instead of a -100..+100 bar.
		var bar: Control
		if attr.get("hearts", false):
			bar = Hearts.new()
			bar.heart_size = 30
			bar.max_width = 220
		else:
			bar = AttributeBar.new()
			bar.track_color = TRACK_COLOR
			bar.custom_minimum_size = Vector2(220, 24)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stats.add_child(bar)
		bars.append(bar)
		var value_label := _label(stats, "", 32)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.custom_minimum_size.x = 76
		values.append(value_label)
	return {"grid": stats, "bars": bars, "values": values}


func _build_card_tabs() -> Dictionary:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.visible = _is_siege()
	row.add_child(ButtonPrompts.label("{X}", TAB_MUTED, 44))
	var styles: Array[StyleBoxFlat] = []
	var labels: Array[Label] = []
	for tab_name: String in CARD_TABS:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(10)
		style.content_margin_left = 24
		style.content_margin_right = 24
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		var tab := PanelContainer.new()
		tab.add_theme_stylebox_override("panel", style)
		row.add_child(tab)
		styles.append(style)
		labels.append(_label(tab, tab_name, 40))
	return {"row": row, "styles": styles, "labels": labels}


func _build_squad_view(team: int) -> Dictionary:
	var color := Squads.team_color(team)
	var style := _board_style(SQUAD_MARGIN)
	style.rim_color = color

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(SQUAD_WIDTH, 0)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_squad_mouse.bind(team))
	squads_bar.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)
	var title := _label(vbox, Squads.team_name(team), 56)
	title.add_theme_color_override("font_color", color)
	# Always there, so the boxes don't change height.
	var lines: Array[Label] = []
	for i in Squads.MAX_TEAM_PLAYERS:
		var line := _label(vbox, " ", 36)
		lines.append(line)
	var status := ButtonPrompts.label("", Color.WHITE, 36, 6)
	status.add_theme_font_override("normal_font", UiFonts.BOLD)
	status.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	ButtonPrompts.keep_icon_height(status)
	vbox.add_child(status)
	_ignore_mouse(vbox)
	return {"panel": panel, "style": style, "lines": lines, "status": status}


func _local_players() -> Array:
	var out := []
	for i in slots.size():
		var s := slots[i]
		if s.is_empty():
			continue
		var player_name := _slot_name(i)
		if player_name == "":
			player_name = "P%d" % (i + 1)
		out.append([player_name, int(s["character"]), bool(s["ready"]) and not s["picking"]])
	return out


func _refresh_squads() -> void:
	Squads.set_local_status(_joined_count(), _ready_count(), _local_players(), _local_unlocks())
	_check_squad_changed()
	var mine := Squads.my_team()
	var sharing := Squads.sharing_allowed()
	for team in squad_views.size():
		var v := squad_views[team]
		var color := Squads.team_color(team)
		var members := Squads.team_members(team)
		v["style"].tint = Color.WHITE.lerp(color, 0.3) if team == mine else Color.WHITE
		var lines: Array = v["lines"]
		for line: Label in lines:
			line.text = " "
			line.remove_theme_color_override("font_color")
		var can_move := sharing and Squads.can_move_to(team)
		if members.is_empty():
			v["panel"].modulate.a = 1.0 if can_move else 0.35
			if can_move:
				ButtonPrompts.set_text(v["status"], "{X} new squad")
			else:
				v["status"].text = "Open"
			v["status"].modulate = Color(1, 1, 1, 0.7)
			continue
		v["panel"].modulate.a = 1.0
		var n := 0
		var joined := 0
		var ready := 0
		for squad: int in members:
			var e := Squads.squad_entry(squad)
			joined += int(e.get("joined", 0))
			ready += int(e.get("ready", 0))
			var players: Array = e.get("players", [])
			if players.is_empty() and n < lines.size():
				lines[n].text = "%s  (choosing)" % str(e.get("name", "?"))
				lines[n].add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
				n += 1
			for p: Variant in players:
				if n >= lines.size() or not (p is Array and p.size() >= 3):
					continue
				var character := clampi(int(p[1]), 0, Global.CHARACTERS.size() - 1)
				var c: Dictionary = Global.CHARACTERS[character]
				var class_name_text: String = CharacterClasses.get_class_data(c["class"])["name"]
				lines[n].text = "%s  %s" % [str(p[0]), class_name_text]
				lines[n].add_theme_color_override("font_color",
					Color(c["color"].lerp(Color.WHITE, 0.35), 1.0 if p[2] else 0.55))
				n += 1
		var status := "%d / %d" % [joined, Squads.MAX_TEAM_PLAYERS] if sharing else "%d" % joined
		if joined > 0 and ready == joined:
			status = "READY  " + status
		if can_move:
			status += "     {X} join"
		ButtonPrompts.set_text(v["status"], status)
		v["status"].modulate = color.lerp(Color.WHITE, 0.4) if joined > 0 and ready == joined \
			else Color(1, 1, 1, 0.8)


func _check_squad_changed() -> void:
	var mates := Squads.team_mates()
	var changed: bool = _last_mates != null and _last_mates != mates
	_last_mates = mates
	if not changed:
		return
	var any := false
	for s in slots:
		if not s.is_empty() and not s["bot"] and s["ready"]:
			s["ready"] = false
			any = true
	if any:
		Squads.set_local_status(_joined_count(), _ready_count(), _local_players(), _local_unlocks())


func _move_to_next_squad() -> void:
	var mine := Squads.my_team()
	for k in range(1, Squads.MAX_SQUADS + 1):
		var team := posmod(mine + k, Squads.MAX_SQUADS)
		if Squads.can_move_to(team):
			Squads.request_team(team)
			return


func _on_squad_mouse(event: InputEvent, team: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Squads.can_move_to(team):
			Squads.request_team(team)
		accept_event()


func _is_siege() -> bool:
	return Global.current_mode() == Global.MODE_SIEGE


func _show_page(i: int) -> void:
	var s := slots[i]
	var v := views[i]
	for step: Step in v["pages"]:
		v["pages"][step].visible = not s["picking"] and step == s["step"]
	v["picker"].visible = s["picking"]
	var on_progress: bool = _is_siege() and s.get("progress", 0) > 0
	v["stats"].visible = not on_progress
	v["progress"].visible = on_progress
	v["tabs"].modulate.a = 0.0 if s["bot"] else 1.0
	var character: Dictionary = Global.CHARACTERS[s["character"]]
	for tab in CARD_TABS.size():
		var open := on_progress == (tab == 1)
		v["tab_styles"][tab].bg_color = character["color"].darkened(0.45) if open else CARD_TAB_BG
		v["tab_labels"][tab].modulate = Color.WHITE if open else Color(1, 1, 1, 0.5)
	if on_progress:
		var profile := Global.profiles.profile_id(i)
		v["progress"].show_progress(character["class"], SiegeProgress.xp_of(profile, i, character["class"]),
			SiegeProgress.is_guest(profile), mini(s["progress"], SiegeProgressCard.pages(character["class"])))


func _mode_name() -> String:
	return Global.mode_name(Global.current_mode())


func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)  # Bold reads better, like the shop.
	# The theme's outline is sized for big menu text.
	if font_size < 48:
		label.add_theme_constant_override("outline_size", 6)
	if parent:
		parent.add_child(label)
	return label


func _boss_test_name() -> String:
	if not BossTest.is_active():
		return ""
	return Boss.boss_info(str(BossTest.settings()["boss"]))["name"]


func _refresh() -> void:
	if Squads.is_active():
		_refresh_squads()
	_refresh_dummy_button()
	if npc_button:
		npc_button.disabled = _joined_count() >= slots.size()
	var test_name := _boss_test_name()
	if not Squads.is_active():
		heading_label.text = "Boss Test  -  %s" % test_name if test_name != "" \
			else "Choose Your Character  -  %s Mode" % _mode_name()
	for i in slots.size():
		if slots[i].is_empty():
			_show_empty(views[i])
		else:
			_refresh_card(i)

	var hint := ""
	if _all_ready() and Squads.is_active():
		if not Squads.is_host():
			hint = "Ready! Waiting for the host to start     {B} un-ready"
		elif Squads.all_squads_ready():
			hint = "All squads are ready! Press {A} or Start to %s" % _begin_word()
		else:
			hint = "Ready! Waiting for the other squads     {B} un-ready"
	elif _all_ready():
		hint = "Everyone's ready! Press {A} or Start to %s" % _begin_word()
	elif _joined_count() == 0 and Squads.is_active():
		hint = "Press {A} to join     {B} leave squads game (player 1)"
	elif _joined_count() == 0:
		hint = "Press {A} to join     {B} back (player 1)"
	else:
		hint = "{LEFT}{RIGHT} or {LB}{RB} choose     {A} next     {B} back     {Y} profile / sign out"
	if _picking_count() > 0 and not _all_ready():
		hint = "Choosing a profile:  {UP}{DOWN} choose     {A} pick     {B} back"
	if Squads.is_active():
		var move := "     {X} change squad" if Squads.sharing_allowed() and _can_move_anywhere() else ""
		hint = "%s mode     %s%s" % [_mode_name(), hint, move]
	if not Global.last_run.is_empty():
		hint += "     {VIEW} last game"
	_set_hint(hint)


func _show_empty(v: Dictionary) -> void:
	v["nobody"].show()
	for page: Control in v["pages"].values():
		page.hide()
	v["picker"].hide()
	for text: String in ["tag", "name"]:
		v[text].text = " "
	v["dots"]["row"].modulate.a = 0.0
	v["class_style"].bg_color = Color.TRANSPARENT
	for arrows: Array in v["arrows"].values():
		arrows[0].hide()
		arrows[1].hide()
	ButtonPrompts.set_text(v["status"], "Press {A} to join")
	v["status"].modulate = Color(1, 1, 1, 0.5)
	v["style"].rim_color = Color.TRANSPARENT
	v["style"].tint = EMPTY_TINT


func _refresh_card(i: int) -> void:
	var s := slots[i]
	var v := views[i]
	var character: Dictionary = Global.CHARACTERS[s["character"]]
	var class_id: String = character["class"]
	var class_data := CharacterClasses.get_class_data(class_id)
	var color: Color = character["color"]
	var locked := _is_locked(s["character"], i)
	var kit := _kit_of(i)
	v["style"].tint = Color.WHITE
	v["nobody"].hide()
	_show_page(i)
	_refresh_name(i)
	_refresh_dots(i)
	v["name"].text = class_data["name"]
	v["class_style"].bg_color = Color(color.darkened(0.45), 0.5 if locked else 1.0)
	_refresh_arrows(i)

	v["blurb"].text = class_data["description"]
	# The sandbox character's is its hand-set loadout.
	var standard := Global.loadout_for_character(s["character"])
	v["loadout"].show_loadout(class_id, standard)
	v["loadout"].modulate.a = 0.5 if locked else 1.0
	_refresh_stats(v, standard["attributes"])
	v["stats"].modulate.a = 0.5 if locked else 1.0

	var has_kits := Step.KIT in _steps_of(i)
	if has_kits:
		v["kits"].show_kits(class_id, _own_unlocks(i).get(class_id, []), kit, color.lerp(Color.WHITE, 0.25))
	v["kit"].text = "%s kit" % Kits.kit_name(class_id, kit) if has_kits else " "
	v["kit_tab"].visible = has_kits

	_tint_preview(v["square"], color, 1.0)
	_show_skin(v["square"], s["skin"])
	v["skin"].text = PlayerSkins.get_skin(s["skin"])["name"]
	_refresh_status(i, locked)


func _refresh_dots(i: int) -> void:
	var s := slots[i]
	var dots: Dictionary = views[i]["dots"]
	dots["row"].modulate.a = 0.0 if s["bot"] or s["picking"] else 1.0
	var steps := _steps_of(i)
	var color: Color = Global.CHARACTERS[s["character"]]["color"]
	for step: Step in Step.values():
		var dot: Panel = dots[step]
		dot.get_parent().visible = step in steps
		var ahead := steps.find(step) - steps.find(s["step"])
		var here: bool = ahead == 0 and not s["ready"]
		var dot_size := DOT_SIZE_HERE if here else DOT_SIZE
		dot.custom_minimum_size = Vector2.ONE * dot_size
		var style := dot.get_theme_stylebox("panel") as StyleBoxFlat
		style.set_corner_radius_all(roundi(dot_size / 2.0))
		style.bg_color = Color.WHITE if here else (color if ahead <= 0 else DOT_AHEAD)


func _refresh_arrows(i: int) -> void:
	var s := slots[i]
	var can_change: bool = not s["ready"] and not s["picking"] and _connected(i)
	for step: Step in views[i]["arrows"]:
		var arrows: Array = views[i]["arrows"][step]
		var show: bool = can_change and step == s["step"]
		if step == Step.KIT:
			show = show and Unlocks.playable_kits(_class_of(i), _own_unlocks(i)).size() > 1
		arrows[0].visible = show
		arrows[1].visible = show


func _refresh_stats(v: Dictionary, attrs: Dictionary) -> void:
	for a in CharacterClasses.ATTRIBUTES.size():
		var attr: Dictionary = CharacterClasses.ATTRIBUTES[a]
		var value: int = attrs[attr["id"]]
		var value_label: Label = v["values"][a]
		if attr.get("hearts", false):
			v["bars"][a].max_health = value * CharacterClasses.HALVES_PER_HEART
			v["bars"][a].health = value * CharacterClasses.HALVES_PER_HEART
			value_label.text = str(value)
		else:
			v["bars"][a].value = value
			value_label.text = "%+d" % value if value != 0 else "0"
		var diff: int = value - CharacterClasses.default_value(attr["id"])
		value_label.modulate = POSITIVE_COLOR if diff > 0 \
			else (NEGATIVE_COLOR if diff < 0 else Color(1, 1, 1, 0.6))


func _refresh_status(i: int, locked: bool) -> void:
	var s := slots[i]
	var v := views[i]
	var color: Color = Global.CHARACTERS[s["character"]]["color"]
	v["style"].rim_color = Color(color, RIM_IDLE_ALPHA)
	v["status"].modulate = Color.WHITE
	if s["picking"]:
		v["status"].text = " "
	elif not _connected(i):
		ButtonPrompts.set_text(v["status"], "Reconnect, or {A} on a controller")
		v["status"].modulate = WARN_COLOR
		v["style"].rim_color = Color(WARN_COLOR, RIM_IDLE_ALPHA)
	elif s["ready"]:
		v["status"].text = "NPC READY" if s["bot"] else "READY!"
		v["status"].modulate = color
		v["style"].rim_color = color
	elif locked:
		v["status"].text = "Taken"
		v["status"].modulate = Color(1, 0.4, 0.4)
	elif s["step"] == Step.SKIN:
		ButtonPrompts.set_text(v["status"], "{A} ready")
	else:
		ButtonPrompts.set_text(v["status"], "{A} edit loadout" if s["step"] == Step.CLASS \
			and _is_sandbox(s["character"]) else "{A} next")


func _set_hint(hint: String) -> void:
	var font_size := HINT_FONT_SIZE
	while true:
		hint_label.add_theme_font_size_override("normal_font_size", font_size)
		ButtonPrompts.set_text(hint_label, hint)
		if font_size <= HINT_MIN_FONT_SIZE or hint_label.get_content_width() <= HINT_MAX_WIDTH:
			return
		font_size -= 8


func _can_move_anywhere() -> bool:
	for team in Squads.MAX_SQUADS:
		if Squads.can_move_to(team):
			return true
	return false


func _begin_word() -> String:
	return "pick modifiers" if _wants_modifiers() else "begin"


func _picking_count() -> int:
	var n := 0
	for s in slots:
		if not s.is_empty() and s["picking"]:
			n += 1
	return n


func _refresh_name(i: int) -> void:
	var s := slots[i]
	var v := views[i]
	var character: Dictionary = Global.CHARACTERS[s["character"]]
	var picking: bool = s["picking"]
	var text := _slot_name(i)
	v["tag"].modulate = Color.WHITE if text != "" else Color(1, 1, 1, 0.55)
	v["tag"].add_theme_color_override("font_color", character["color"].lerp(Color.WHITE, 0.35))
	if picking and text == "":
		v["tag"].text = "P%d" % (i + 1)
	else:
		@warning_ignore("static_called_on_instance")
		v["tag"].text = Global.player_label(i, text)


static func _show_skin(preview: TextureRect, skin: int) -> void:
	preview.texture = PlayerSkins.cropped_texture(skin)
	preview.custom_minimum_size.y = preview.texture.get_height() * SKIN_SCALE


static func _tint_preview(preview: TextureRect, color: Color, brightness: float) -> void:
	var m := preview.material as ShaderMaterial
	m.set_shader_parameter("armor_color", color)
	m.set_shader_parameter("brightness", brightness)
