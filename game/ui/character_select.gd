extends Control
## Character select: every connected controller (and the keyboard) can join,
## pick a character and ready up. Up to Global.MAX_PLAYERS players.
##
## Controls (per device):
##   A / Enter / Space  - join, then confirm character
##   Left / Right       - change character (D-pad, left stick or arrow keys;
##                        the bumpers / Q / E too). Sets the class and colour.
##   Up / Down, LT / RT - change skin (game/player/player_skins.gd); purely
##                        cosmetic, any class can wear any skin
##   B / Escape         - player 1 only: un-ready if ready, else back to the
##                        menu this was opened from, still signed in
##                        (nothing for anyone else)
##   Start              - same as A; once everyone is ready, A / Start begins
##   Y / R              - switch profile or sign out (the profile picker); a
##                        ready player un-readies doing it
##   X                  - in Siege: turn your card between its STATS tab and
##                        its PROGRESS tab, your rank with the class showing
##                        (game/siege/siege_progress_card.gd)
##   View / Tab         - anyone: the last game's end-of-run screen again
##                        (Global.last_run), B / View to close it. Only once
##                        a game has ended this session (else not in the hint)
##
## Players are who they signed in as (Global.profiles: on the title screen,
## or here): each card shows their profile's name, and score screens use it.
## Everyone signed in is already joined when this screen opens, in their own
## slot (player 1 in the first...), with the class and skin they last played
## (the profile remembers; not ready). To drop out, a player signs out ({Y},
## Sign out); when that's player 1 everyone else moves up a place
## (ProfileService.sign_out), and with nobody left it's back to the title.
## A controller that isn't signed in joins with A: its card shows the profile
## picker (game/profiles/profile_picker.gd) until they choose. A card whose
## controller disconnects waits for it (or for A on any controller that isn't
## signed in, which takes that player over).
##
## The mouse drives the keyboard player: click an empty slot to join it, click
## the arrows beside the name (or scroll) to change character, click the art
## (or the LT / RT icons beside it) to change skin, click the rest of the slot
## to confirm / begin, right-click it to un-ready. The Back button goes back
## to the menu.
##
## A Boss Test (set up from the custom game screen, game/waves/boss_test.gd)
## shows in the heading.
##
## Campaign runs, once the Campaign has been won here
## (BraidModifiers.page_unlocked): beginning opens the modifiers page
## (game/ui/modifiers_menu.gd) first, and the run starts from there. In a
## Squads game only the host gets it.
##
## In a Squads game (see game/net/squads.gd) this screen picks the players
## for this game (this screen), and which squad (team) they play in: the four
## squad boxes, Alpha to Delta, under the player cards list everyone in each.
## A new game starts in a squad of its own. In a Campaign, player 1 presses
## {X} (or clicks a box) to move this screen's players into the next squad
## with room for them, or out to a squad of their own (Squads.request_team);
## squads that share play one lane together. A squad that fills up past
## Squads.MAX_TEAM_PLAYERS as players join loses the screen that came in
## last, to a squad of its own. Anyone whose squad changes (a screen comes
## or goes, or they move) is un-readied, to look again. The host starts once
## every screen is ready. While Global.sandbox_enabled() the host also gets
## "+ Dummy squad" (and, in a Campaign, "+ Dummy teammate", which joins the
## host's squad) buttons, for testing alone (game/net/dummy_squad.gd).
##
## While Global.sandbox_enabled() there's also a "+ NPC player" button: it
## fills the next free slot with an NPC teammate (game/player/player_bot.gd),
## ready at once. Click an NPC's slot to change its character (the wheel
## too), right-click it to remove it. NPCs come back with the line-up like
## anyone else, and a run with one doesn't go in the high score tables.

const MenuInput := preload("res://game/ui/menu_input.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Guns := preload("res://game/weapons/guns.gd")
const Melee := preload("res://game/weapons/melee.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const AttributeBar := preload("res://game/ui/attribute_bar.gd")
const Hearts := preload("res://game/ui/hearts.gd")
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
## After starting a dummy squad, its button waits this long (seconds) for it
## to join before another can be added.
const DUMMY_JOIN_WAIT := 4.0
const EMPTY_COLOR := Color(0.18, 0.2, 0.18)
## Slot cards are the title screen's stone tablets (the theme's
## PanelContainer style, game/ui/stone_panel_style.gd); an empty slot's
## is darker. A joined slot gets a rim in the character's colour, faint
## (RIM_IDLE_ALPHA) until they're ready.
const EMPTY_TINT := Color(0.75, 0.75, 0.75)
## Cards' inner margin: clear of the tablet's raised border (6 texels = 30 UI
## units) with room to spare. Widths grew by the extra margin so the
## contents keep their room (four slots + gaps still fit the 2880 layout).
const CARD_MARGIN := 56.0
const SLOT_WIDTH := 660.0
const SQUAD_WIDTH := 660.0
## A squad box's inner margin (thinner than a card's: the boxes are short).
const SQUAD_MARGIN := 40.0
const RIM_IDLE_ALPHA := 0.45
## Siege: a card's tabs, and the room both their pages get, so that turning
## one (or changing class on it) doesn't resize every card.
const CARD_TABS := ["STATS", "PROGRESS"]
const CARD_TAB_BG := Color(0, 0, 0, 0.35)
const CARD_PAGE_HEIGHT := 724.0
const SIEGE_STATS_GAP := 22
## Text outline, and the empty part of the attribute bars.
const OUTLINE_COLOR := Color(0.2, 0.11, 0.04)
const TRACK_COLOR := Color(0.11, 0.12, 0.12)
const POSITIVE_COLOR := AttributeBar.POSITIVE_COLOR
const NEGATIVE_COLOR := AttributeBar.NEGATIVE_COLOR
## The bumper icons either side of the class tab (wave_summary.gd's TAB_MUTED).
const TAB_MUTED := Color(0.55, 0.55, 0.55)
## A card waiting for its controller to come back.
const WARN_COLOR := Color(1, 0.5, 0.4)
## The hint under the cards: its text size, and the widest its text may get
## (inside its tablet, on the layout's narrowest screen, 2880 wide). A longer
## hint (a Squads Campaign lobby's, with {VIEW}) shrinks a step at a time
## (whole pixels of the font) down to HINT_MIN_FONT_SIZE.
const HINT_FONT_SIZE := 56
const HINT_MAX_WIDTH := 2780.0
const HINT_MIN_FONT_SIZE := 40


@onready var background: TextureRect = %Background
@onready var heading_label: Label = %Heading
@onready var squads_bar: HBoxContainer = %SquadsBar
@onready var slots_box: HBoxContainer = %Slots
@onready var hint_label: RichTextLabel = %Hint

## One entry per slot: {} when empty, else {"device", "character", "skin",
## "ready", "bot", "picking"} (and "progress": on that tab). "skin" indexes PlayerSkins.SKINS. "picking":
## the card's showing the profile picker (a controller that isn't signed in
## yet; it signs in to Global.profiles slot of the same number). An NPC
## ("bot") also has a "name". A slot's index is its player's
## Global.profiles slot.
var slots: Array[Dictionary] = []
## Node references for each slot's UI.
var views: Array[Dictionary] = []
## Squads game only: node references for each squad (team) box.
var squad_views: Array[Dictionary] = []
## Squads game: the other games in our team as last seen (null before the
## first look): when they change, our players un-ready.
var _last_mates: Variant = null
var menu_input := MenuInput.new()
## The sandbox character's loadout screen while it's open (else null), and
## the slot it was opened for.
var sandbox_editor: Control
var sandbox_slot := -1
## The Campaign modifiers page while it's open (else null).
var modifiers_menu: Control
## {VIEW}: the last game's end-of-run screen while it's open (else null).
var last_game_screen: CanvasLayer
## Hosting with the sandbox on: the "+ Dummy squad" button (else null), and
## seconds left waiting for the last one started to join. In a Campaign, the
## "+ Dummy teammate" button too.
var dummy_button: Button
var dummy_mate_button: Button
var _dummy_wait := 0.0
var _squads_before_dummy := 0
## With the sandbox on: the "+ NPC player" button (else null).
var npc_button: Button
var _boards := 0  # stone tablets made so far, each given its own variation


func _ready() -> void:
	# Stone panels sit in the meadow here (grass round their feet).
	add_to_group(StonePanelStyle.MEADOW_MENUS)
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
	# Load the game while everyone picks, so beginning doesn't hitch.
	Global.preload_game_scene()


## Everyone signed in (Global.profiles) joins, in their own slot, not ready.
func _join_signed_in() -> void:
	for i in slots.size():
		if Global.profiles.is_signed_in_slot(i):
			_join_as_signed_in(i)


## Joins the player signed in in profile slot `i` into card `i`, as the
## class and skin they last played.
func _join_as_signed_in(i: int) -> void:
	var last := Global.last_played(i)
	var character: int = last["character"]
	if character < 0 or not _is_offered(character) or _is_locked(character, i):
		character = _free_character()
	slots[i] = {"device": Global.profiles.session[i]["device"], "character": character,
		"skin": last["skin"], "ready": false, "bot": false, "picking": false}


## True if a card other than `except_idx` shows `character`.
func _is_shown(character: int, except_idx: int) -> bool:
	for i in slots.size():
		if i != except_idx and not slots[i].is_empty() and slots[i]["character"] == character:
			return true
	return false


## A character nobody's showing (else any offered one).
func _free_character() -> int:
	for c in Global.CHARACTERS.size():
		if not _is_shown(c, -1) and _is_offered(c):
			return c
	return 0


## Puts the last game's NPCs back (Global.last_lineup), ready.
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
			"ready": true, "name": str(p.get("name", "NPC %d" % (slot + 1))), "bot": true,
			"picking": false}


## Tile the grass over the whole screen at its in-game pixel size.
func _fit_background() -> void:
	background.scale = Vector2.ONE * Global.MENU_GRASS_SCALE
	background.size = size / Global.MENU_GRASS_SCALE


func _setup_squads() -> void:
	# The squad boxes replace the heading to save vertical space, and go under
	# the player cards.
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
		press = menu_input.read_trigger(event)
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
	# The bumpers page through the characters too.
	elif intent == "prev_tab":
		intent = "left"
	elif intent == "next_tab":
		intent = "right"
	# The triggers page through the skins too (while naming they went to
	# _handle_name_entry above, which ignores them).
	elif intent == "prev_trigger":
		intent = "up"
	elif intent == "next_trigger":
		intent = "down"
	if intent == "bank" and _is_siege():
		if idx != -1 and _connected(idx):
			get_viewport().set_input_as_handled()
			_turn_card(idx)
		return
	if intent == "bank":
		# X: player 1 moves this screen to another squad (a Campaign lobby).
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

	# B: player 1 un-readies first, then goes back to the menu (still signed
	# in); nobody else's B does anything.
	if intent == "back":
		if device == Global.profiles.menu_device():
			if idx != -1 and slots[idx]["ready"]:
				slots[idx]["ready"] = false
				_refresh()
			else:
				_go_back()
		return

	if idx == -1:
		if intent == "accept":
			_join(device)
		_refresh()
		return

	var slot := slots[idx]
	if not _connected(idx):
		return  # (waiting for its controller)
	match intent:
		"left", "right":
			if not slot["ready"]:
				_cycle(idx, -1 if intent == "left" else 1)
		"up", "down":
			if not slot["ready"]:
				slot["skin"] = posmod(slot["skin"] + (-1 if intent == "up" else 1), PlayerSkins.count())
		"accept":
			if not slot["ready"]:
				if _is_sandbox(slot["character"]):
					_open_sandbox_editor(idx)
				elif not _is_locked(slot["character"], idx):
					slot["ready"] = true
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


func _turn_card(idx: int) -> void:
	slots[idx]["progress"] = not slots[idx].get("progress", false)
	_refresh()


## {VIEW}: the last game's end-of-run screen (Global.last_run) over this
## one, every page there to flip through, until B / View closes it. Nothing
## here changes meanwhile (in a Squads game the others carry on, and the host
## starting still starts us).
func _open_last_game() -> void:
	last_game_screen = WaveSummary.new()
	add_child(last_game_screen)
	last_game_screen.continued.connect(func() -> void: last_game_screen = null)
	last_game_screen.show_replay(Global.last_run)


## Back to the menu this screen was opened from (the title screen puts it
## back: Global.return_to_menu).
func _go_back() -> void:
	Global.return_to_menu = true
	Global.go_to_title()


## A press of A from `device`, which has no card: back into its own card if
## it's signed in; taking over a player whose controller disconnected; else
## a new card, choosing a profile.
func _join(device: int) -> void:
	var profiles := Global.profiles
	var signed_in := profiles.slot_of_device(device)
	if signed_in != -1:
		if not slots[signed_in].is_empty() and slots[signed_in]["bot"]:
			slots[signed_in] = {}  # (an NPC makes way)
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
		"ready": false, "bot": false, "picking": false}
	_open_picker(free, false)


# --- Profiles -----------------------------------------------------------------

## Shows card `idx`'s profile picker (in place of its stats). `switching`:
## the player's signed in already.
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


func _on_picker_finished(_changed: bool, idx: int) -> void:
	var slot := slots[idx]
	if slot.is_empty() or not slot["picking"]:
		return  # (player 1 signed out here and someone moved up into it)
	slot["picking"] = false
	if not Global.profiles.is_signed_in_slot(idx):
		slots[idx] = {}  # (backed out, or signed out)
		if _nobody_left():
			return
	elif Global.profiles.profile_id(idx) != "":
		# Their profile's class and skin.
		var device: int = slot["device"]
		slots[idx] = {}
		_join_as_signed_in(idx)
		slots[idx]["device"] = device
	_refresh()


## Keeps the cards in step with who's signed in: a player signed out (the
## picker, or from outside the game) leaves; one taken over by another
## controller moves to it.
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


## With nobody signed in or choosing a profile (the last player signed out),
## back to the title. True if so.
func _nobody_left() -> bool:
	if Global.profiles.player_one() != -1 or _picking_count() > 0:
		return false
	Global.go_to_title.call_deferred()
	return true


## Global.profiles.held_slots: cards for someone not signed in (choosing a
## profile, or an NPC) stay where they are when player 1 leaves.
func _held_slots() -> Array:
	var out := []
	for i in slots.size():
		if not slots[i].is_empty() and not Global.profiles.is_signed_in_slot(i):
			out.append(i)
	return out


## Player 1 signed out and everyone else moved up a place: their cards move
## with them (anyone mid-switch closes their picker, which was on the old
## card).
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


## False while card `idx`'s controller is disconnected.
func _connected(idx: int) -> bool:
	var s := slots[idx]
	if s.is_empty() or s["bot"] or not Global.profiles.is_signed_in_slot(idx):
		return true
	return Global.profiles.session[idx]["connected"]


## What card `idx`'s player is called: their profile's name ("P1".. when
## there isn't one).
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


## True if another player has already confirmed this character.
func _is_locked(character: int, except_idx: int) -> bool:
	for i in slots.size():
		var s := slots[i]
		if i != except_idx and not s.is_empty() and s["ready"] and s["character"] == character:
			return true
	return false


## False for the sandbox character unless Global.sandbox_enabled().
func _is_offered(character: int) -> bool:
	return not _is_sandbox(character) or Global.sandbox_enabled()


func _is_sandbox(character: int) -> bool:
	return Global.CHARACTERS[character].get("sandbox", false)


## Shows the sandbox character's loadout screen; Done readies the slot.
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
		slots[idx]["ready"] = true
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
		chosen.append({"slot": i, "device": s["device"], "character": s["character"],
			"skin": s["skin"], "name": _slot_name(i), "profile": profile, "bot": bot})
		# Next time they'll start as this class and skin.
		Global.profiles.set_value(profile, "last_class", Global.CHARACTERS[s["character"]]["class"])
		Global.profiles.set_value(profile, "last_skin", s["skin"])
	Global.start_game(chosen)


## Whether beginning goes through the modifiers page: a Campaign run, once
## it's unlocked (in a Squads game, the host's choice).
func _wants_modifiers() -> bool:
	return Global.current_mode() == Global.MODE_BRAID and BraidModifiers.page_unlocked() \
		and (not Squads.is_active() or Squads.is_host())


## Opens the modifiers page if this run gets one (true), else false.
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
		# (Someone may have un-readied meanwhile: then we stay here.)
		if Squads.start_game(Global.campaign_modifiers):
			return
	_refresh()


## A controller that disconnects keeps its card (waiting for it to come back,
## not ready), unless it was still choosing a profile.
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


# --- Mouse (acts as the keyboard player) ------------------------------------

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
			elif own == i and _is_siege() and views[i]["tabs"].get_global_rect().has_point(get_global_mouse_position()):
				_turn_card(i)
			elif own == i:
				_handle(kb, _name_click_intent(i))
		MOUSE_BUTTON_RIGHT:
			if own == i and not picking:
				slots[i]["ready"] = false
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


## A click on the LB / RB icon (or the left / right third of the class tab)
## changes character, one on the art changes skin; anywhere else on the slot
## confirms.
func _name_click_intent(i: int) -> String:
	if slots[i]["ready"]:
		return "accept"
	var mouse := get_global_mouse_position()
	if views[i]["square"].get_global_rect().has_point(mouse):
		return "down"
	if views[i]["lt"].get_global_rect().has_point(mouse):
		return "up"
	if views[i]["rt"].get_global_rect().has_point(mouse):
		return "down"
	if views[i]["lb"].get_global_rect().has_point(mouse):
		return "left"
	if views[i]["rb"].get_global_rect().has_point(mouse):
		return "right"
	var rect: Rect2 = views[i]["class_tab"].get_global_rect()
	if rect.has_point(mouse):
		if mouse.x < rect.position.x + rect.size.x / 3.0:
			return "left"
		if mouse.x > rect.end.x - rect.size.x / 3.0:
			return "right"
	return "accept"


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


## Testing a squads game alone: starts another copy of the game that joins
## as a squad of one player who stands still (game/net/dummy_squad.gd).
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
	# (Under the "+ NPC player" button.)
	dummy_button.offset_top = 160
	dummy_button.offset_bottom = 260
	dummy_button.pressed.connect(_add_dummy_squad.bind(false))
	add_child(dummy_button)
	if not Squads.sharing_allowed():
		return
	# A Campaign: one that joins our squad (shares our lane), under that.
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


## Testing: fills the next free slot with an NPC teammate
## (game/player/player_bot.gd).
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
		# (Not a signed-in player's slot: they may come back to it.)
		if not slots[i].is_empty() or Global.profiles.is_signed_in_slot(i):
			continue
		var device := PlayerBot.device_for(i)
		# Start just before the first character nobody's showing.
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
			"name": "NPC %d" % (i + 1), "bot": true, "picking": false}
		_cycle_npc(i, 1)
		break
	_refresh()


## Moves NPC slot `i` on to the next character nobody's confirmed (never the
## sandbox one: it needs its loadout set by hand), ready.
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
		_dummy_wait = 0.0  # it's in
	var full := Squads.roster.size() >= Squads.MAX_SQUADS
	dummy_button.disabled = full or _dummy_wait > 0.0
	dummy_button.text = "Joining..." if _dummy_wait > 0.0 and not full else "+ Dummy squad"
	if dummy_mate_button:
		# (Room in the host's squad for one more.)
		var room := Squads.team_player_count(Squads.my_team()) < Squads.MAX_TEAM_PLAYERS
		dummy_mate_button.disabled = full or _dummy_wait > 0.0 or not room
		dummy_mate_button.text = "Joining..." if _dummy_wait > 0.0 and not full else "+ Dummy teammate"


func _process(delta: float) -> void:
	# Up / down held repeats (MenuInput), unless something else has the
	# input: the sandbox / modifiers screens, or the keyboard player typing.
	if sandbox_editor or modifiers_menu or last_game_screen:
		menu_input.release_all()
	else:
		for press in menu_input.held_repeats(delta):
			var idx := _slot_of(press["device"])
			if press["device"] == Global.KEYBOARD and idx != -1 and slots[idx]["picking"] \
					and views[idx]["picker"].is_typing():
				continue
			_handle(press["device"], press["intent"])
	if _dummy_wait > 0.0:
		_dummy_wait -= delta
		if _dummy_wait <= 0.0:
			_refresh_dummy_button()


# --- UI ---------------------------------------------------------------------

## A stone tablet for a slot or squad card (its own copy, so its tint and
## rim can change). Each gets its own stone, moss and grass.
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
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	# The player's name (or P1..P4), then the class name and description,
	# then the art.
	var tag_label := _label(vbox, "", 44)
	# The class as a tab between the bumper icons, on the character's colour
	# (like the shop's tabs; one tab, as there's no room for them all).
	var class_row := HBoxContainer.new()
	class_row.alignment = BoxContainer.ALIGNMENT_CENTER
	class_row.add_theme_constant_override("separation", 12)
	# As tall as the bumper icons, shown or not (they're hidden once the
	# player's ready): the card doesn't shrink.
	class_row.custom_minimum_size.y = roundi(52 * ButtonPrompts.ICON_SCALE)
	vbox.add_child(class_row)
	var lb := ButtonPrompts.label("{LB}", TAB_MUTED, 52)
	class_row.add_child(lb)
	var class_style := StyleBoxFlat.new()
	class_style.set_corner_radius_all(10)
	class_style.content_margin_left = 28
	class_style.content_margin_right = 28
	class_style.content_margin_top = 4
	class_style.content_margin_bottom = 4
	var class_tab := PanelContainer.new()
	class_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	class_tab.add_theme_stylebox_override("panel", class_style)
	class_row.add_child(class_tab)
	var name_label := _label(class_tab, "", 56)
	var rb := ButtonPrompts.label("{RB}", TAB_MUTED, 52)
	class_row.add_child(rb)
	var blurb := _label(vbox, "", 32)
	blurb.modulate = Color(1, 1, 1, 0.7)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.y = 84  # room for two lines, so panels don't jump

	# The player art between the trigger icons (which change skin).
	var art_row := HBoxContainer.new()
	art_row.alignment = BoxContainer.ALIGNMENT_CENTER
	art_row.add_theme_constant_override("separation", 24)
	vbox.add_child(art_row)
	var lt := ButtonPrompts.label("{LT}", TAB_MUTED, 52)
	art_row.add_child(lt)
	var center := CenterContainer.new()
	art_row.add_child(center)
	var rt := ButtonPrompts.label("{RT}", TAB_MUTED, 52)
	art_row.add_child(rt)
	# The player art, palette-swapped to the character's colour.
	var square := TextureRect.new()
	square.custom_minimum_size = Vector2(200, 200)
	square.texture = PlayerSkins.cropped_texture(0)
	square.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	square.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	square.material = PlayerSprite.make_material(EMPTY_COLOR)
	# Pixel art: keep its pixels crisp (the screen otherwise filters smoothly).
	square.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(square)
	# Which skin is showing; Up / Down and LT / RT change it.
	var skin_label := _label(vbox, "", 30)
	skin_label.modulate = Color(1, 1, 1, 0.6)

	var tabs := _build_card_tabs()
	vbox.add_child(tabs["row"])
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	vbox.add_child(page)
	var progress := SiegeProgressCard.new(SLOT_WIDTH - CARD_MARGIN * 2.0)
	page.add_child(progress)
	if _is_siege():
		page.custom_minimum_size.y = CARD_PAGE_HEIGHT

	var gun_label := _label(page, "", 36)
	gun_label.modulate = Color(1.0, 0.85, 0.5)

	# Attribute rows: name, bar, value. Hidden (but still taking space, so
	# every panel is the same height) while the slot is empty.
	var stats := GridContainer.new()
	stats.columns = 3
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", SIEGE_STATS_GAP if _is_siege() else 10)
	page.add_child(stats)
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

	# The profile picker, for a controller that isn't signed in yet (or a
	# player switching), in place of the stats.
	var picker := ProfilePicker.new()
	picker.max_rows = 4
	picker.finished.connect(_on_picker_finished.bind(i))
	picker.hide()
	page.add_child(picker)

	var status := ButtonPrompts.label("", Color.WHITE, 56, 10)
	status.add_theme_font_override("normal_font", UiFonts.BOLD)
	status.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	# "{A} confirm" and "READY!" the same height: the card doesn't shrink.
	ButtonPrompts.keep_icon_height(status)
	vbox.add_child(status)
	# Clicks anywhere on the slot reach the panel (see _on_slot_mouse).
	_ignore_mouse(vbox)
 
	return {
		"style": style,
		"tag": tag_label, "picker": picker,
		"square": square, "skin": skin_label, "name": name_label, "class_tab": class_tab,
		"class_style": class_style, "lb": lb, "rb": rb, "lt": lt, "rt": rt, "blurb": blurb, "gun": gun_label, "status": status,
		"stats": stats, "bars": bars, "values": values,
		"tabs": tabs["row"], "tab_styles": tabs["styles"], "tab_labels": tabs["labels"], "progress": progress,
	}


## Siege: {X}  [STATS]  [PROGRESS], above the page of the card they change.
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


## Squad (team) `team`'s box: its name, a line per player in it (whichever
## screen they're on), and how ready it is.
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
	# One line per player (a squad has at most MAX_TEAM_PLAYERS), always there
	# so the boxes don't change height.
	var lines: Array[Label] = []
	for i in Squads.MAX_TEAM_PLAYERS:
		var line := _label(vbox, " ", 36)
		lines.append(line)
	var status := ButtonPrompts.label("", Color.WHITE, 36, 6)
	status.add_theme_font_override("normal_font", UiFonts.BOLD)
	status.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	ButtonPrompts.keep_icon_height(status)  # "{X} new squad" or "Open"
	vbox.add_child(status)
	_ignore_mouse(vbox)
	return {"panel": panel, "style": style, "lines": lines, "status": status}


## What this screen's players are, for the other screens' squad boxes:
## [name, character index, ready] each.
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
	Squads.set_local_status(_joined_count(), _ready_count(), _local_players())
	_check_squad_changed()
	var mine := Squads.my_team()
	var sharing := Squads.sharing_allowed()
	for team in squad_views.size():
		var v := squad_views[team]
		var color := Squads.team_color(team)
		var members := Squads.team_members(team)
		# Our own squad's box is tinted with its colour so it stands out.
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
				# A screen whose players haven't joined yet.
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
				# Ready: bright; still choosing: faded.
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


## Squads game: if the other screens in our squad changed (one came, went,
## or we moved), everyone here looks again: not ready.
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
		Squads.set_local_status(_joined_count(), _ready_count(), _local_players())


## X (player 1): this screen's players move to the next squad after ours that
## has room for them (round to a squad of our own, if we share one).
func _move_to_next_squad() -> void:
	var mine := Squads.my_team()
	for k in range(1, Squads.MAX_SQUADS + 1):
		var team := posmod(mine + k, Squads.MAX_SQUADS)
		if Squads.can_move_to(team):
			Squads.request_team(team)
			return


## A click on a squad box moves this screen's players there, if they can go.
func _on_squad_mouse(event: InputEvent, team: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Squads.can_move_to(team):
			Squads.request_team(team)
		accept_event()


func _is_siege() -> bool:
	return Global.current_mode() == Global.MODE_SIEGE


## Which of its tabs card `i` is on, and slot `i`'s rank as the class showing.
func _refresh_page(i: int) -> void:
	var s := slots[i]
	var v := views[i]
	var on_progress: bool = _is_siege() and s.get("progress", false) and not s["picking"]
	v["gun"].visible = not on_progress
	v["stats"].visible = not on_progress and not s["picking"]
	v["progress"].visible = on_progress
	v["tabs"].modulate.a = 0.0 if s["picking"] or s["bot"] else 1.0
	var character: Dictionary = Global.CHARACTERS[s["character"]]
	for tab in CARD_TABS.size():
		var open := on_progress == (tab == 1)
		v["tab_styles"][tab].bg_color = character["color"].darkened(0.45) if open else CARD_TAB_BG
		v["tab_labels"][tab].modulate = Color.WHITE if open else Color(1, 1, 1, 0.5)
	if on_progress:
		var profile := Global.profiles.profile_id(i)
		v["progress"].show_progress(character["class"], SiegeProgress.xp_of(profile, i, character["class"]),
			SiegeProgress.is_guest(profile))


func _mode_name() -> String:
	return Global.mode_name(Global.current_mode())


func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)  # bold reads better, like the shop
	# The theme's outline is sized for big menu text.
	if font_size < 48:
		label.add_theme_constant_override("outline_size", 6)
	parent.add_child(label)
	return label


## The name of the boss being tested, or "" if no boss test is set.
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
		var s := slots[i]
		var v := views[i]
		if s.is_empty():
			_tint_preview(v["square"], EMPTY_COLOR, 0.5)
			v["square"].texture = PlayerSkins.cropped_texture(0)
			v["skin"].text = " "
			v["tag"].text = " "
			v["picker"].hide()
			v["stats"].show()
			v["gun"].show()
			v["progress"].hide()
			v["tabs"].modulate.a = 0.0
			v["name"].text = " "
			v["class_style"].bg_color = Color.TRANSPARENT
			v["lb"].hide()
			v["rb"].hide()
			v["lt"].hide()
			v["rt"].hide()
			v["blurb"].text = " "
			v["gun"].text = " \n \n "
			v["stats"].modulate.a = 0.0
			ButtonPrompts.set_text(v["status"], "Press {A} to join")
			v["status"].modulate = Color(1, 1, 1, 0.5)
			v["style"].rim_color = Color.TRANSPARENT
			v["style"].tint = EMPTY_TINT
			continue

		var character: Dictionary = Global.CHARACTERS[s["character"]]
		var class_data := CharacterClasses.get_class_data(character["class"])
		# The sandbox character shows its hand-set loadout.
		var loadout := Global.loadout_for_character(s["character"])
		var attrs: Dictionary = loadout["attributes"]
		var locked := _is_locked(s["character"], i)
		v["style"].tint = Color.WHITE
		v["name"].text = class_data["name"]
		v["class_style"].bg_color = Color(character["color"].darkened(0.45), 0.5 if locked else 1.0)
		# The bumpers change class until the player's ready (or while they
		# choose a profile, or wait for their controller).
		var connected := _connected(i)
		var picking: bool = not s["ready"] and not s["picking"] and connected
		v["lb"].visible = picking
		v["rb"].visible = picking
		v["blurb"].text = class_data["description"]
		var gun := Guns.get_gun(loadout["gun"])
		var melee := Melee.get_weapon(loadout["melee"])
		var equipment := Equipment.find(loadout["equipment"])
		v["gun"].text = "Gun: %s\nMelee: %s\nEquipment: %s" % [
			Guns.display_name(gun, loadout["gun_level"]),
			Melee.display_name(melee, loadout.get("melee_level", 0)),
			equipment.get("name", "None")]
		v["stats"].modulate.a = 0.5 if locked else 1.0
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
			# Coloured by how it compares to an average character.
			var diff: int = value - CharacterClasses.default_value(attr["id"])
			value_label.modulate = POSITIVE_COLOR if diff > 0 \
				else (NEGATIVE_COLOR if diff < 0 else Color(1, 1, 1, 0.6))
		_refresh_name(i)
		_tint_preview(v["square"], character["color"], 0.4 if locked else 1.0)
		v["square"].texture = PlayerSkins.cropped_texture(s["skin"])
		v["skin"].text = PlayerSkins.get_skin(s["skin"])["name"]
		# The triggers change skin until the player's ready (or choosing).
		var skins: bool = picking and PlayerSkins.count() > 1
		v["lt"].visible = skins
		v["rt"].visible = skins
		if s["picking"]:
			v["status"].text = " "
			v["status"].modulate = Color.WHITE
			v["style"].rim_color = Color(character["color"], RIM_IDLE_ALPHA)
		elif not connected:
			ButtonPrompts.set_text(v["status"], "Reconnect, or {A} on a controller")
			v["status"].modulate = WARN_COLOR
			v["style"].rim_color = Color(WARN_COLOR, RIM_IDLE_ALPHA)
		elif s.get("bot", false):
			v["status"].text = "NPC READY"
			v["status"].modulate = character["color"]
			v["style"].rim_color = character["color"]
		elif s["ready"]:
			v["status"].text = "READY!"
			v["status"].modulate = character["color"]
			v["style"].rim_color = character["color"]
		else:
			ButtonPrompts.set_text(v["status"], "Taken" if locked
				else ("{A} edit loadout" if _is_sandbox(s["character"]) else "{A} confirm"))
			v["status"].modulate = Color(1, 0.4, 0.4) if locked else Color.WHITE
			v["style"].rim_color = Color(character["color"], RIM_IDLE_ALPHA)

	var hint := ""
	if _all_ready() and Squads.is_active():
		if not Squads.is_host():
			hint = "Ready! Waiting for the host to start     {Y} un-ready"
		elif Squads.all_squads_ready():
			hint = "All squads are ready! Press {A} or Start to %s" % _begin_word()
		else:
			hint = "Ready! Waiting for the other squads     {Y} un-ready"
	elif _all_ready():
		hint = "Everyone's ready! Press {A} or Start to %s" % _begin_word()
	elif _joined_count() == 0 and Squads.is_active():
		hint = "Press {A} to join     {B} leave squads game (player 1)"
	elif _joined_count() == 0:
		hint = "Press {A} to join     {B} back (player 1)"
	else:
		hint = "{LB}{RB} class     {LT}{RT} skin     {Y} profile / sign out     {A} confirm     {B} back (player 1)"
	if _picking_count() > 0 and not _all_ready():
		hint = "Choosing a profile:  {UP}{DOWN} choose     {A} pick     {B} back"
	if Squads.is_active():
		var move := "     {X} change squad" if Squads.sharing_allowed() and _can_move_anywhere() else ""
		hint = "%s mode     %s%s" % [_mode_name(), hint, move]
	if not Global.last_run.is_empty():
		hint += "     {VIEW} last game"
	_set_hint(hint)


## Shows `hint` under the cards, shrunk to fit if it's too long.
func _set_hint(hint: String) -> void:
	var font_size := HINT_FONT_SIZE
	while true:
		hint_label.add_theme_font_size_override("normal_font_size", font_size)
		ButtonPrompts.set_text(hint_label, hint)
		if font_size <= HINT_MIN_FONT_SIZE or hint_label.get_content_width() <= HINT_MAX_WIDTH:
			return
		font_size -= 8


## Squads game: true if this screen's players could move to some other squad.
func _can_move_anywhere() -> bool:
	for team in Squads.MAX_SQUADS:
		if Squads.can_move_to(team):
			return true
	return false


## "pick modifiers" when beginning opens the modifiers page, else "begin".
func _begin_word() -> String:
	return "pick modifiers" if _wants_modifiers() else "begin"


func _picking_count() -> int:
	var n := 0
	for s in slots:
		if not s.is_empty() and s["picking"]:
			n += 1
	return n


## Slot `i`'s name line (their profile's name), and its profile picker while
## they choose one.
func _refresh_name(i: int) -> void:
	var s := slots[i]
	var v := views[i]
	var character: Dictionary = Global.CHARACTERS[s["character"]]
	var picking: bool = s["picking"]
	v["picker"].visible = picking
	_refresh_page(i)
	var text := _slot_name(i)
	v["tag"].modulate = Color.WHITE if text != "" else Color(1, 1, 1, 0.55)
	v["tag"].add_theme_color_override("font_color", character["color"].lerp(Color.WHITE, 0.35))
	if picking and text == "":
		v["tag"].text = "P%d" % (i + 1)
	else:
		@warning_ignore("static_called_on_instance")
		v["tag"].text = Global.player_label(i, text)


## Recolours a slot's character preview; `brightness` below 1 dims all of it.
static func _tint_preview(preview: TextureRect, color: Color, brightness: float) -> void:
	var m := preview.material as ShaderMaterial
	m.set_shader_parameter("armor_color", color)
	m.set_shader_parameter("brightness", brightness)
