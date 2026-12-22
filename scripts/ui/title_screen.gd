extends Control
## The title screen. Each menu is a screen-sized page laid out on a strip of
## grass, side by side: opening a menu pans the "camera" (the strip slides
## left) to the next screen to the right; going back pans back to the left.
## The menus currently open run left to right from the main menu (_stack);
## the deepest is on screen.

@onready var strip: Control = %Strip
@onready var grass: TextureRect = %Grass
@onready var main_menu: Control = %MainMenu
@onready var settings_menu: Control = %SettingsMenu
@onready var join_menu: Control = %JoinMenu
@onready var new_local_game_button: Button = %NewLocalGameButton
@onready var new_squads_game_button: Button = %NewSquadsGameButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value: Label = %VolumeValue
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var back_button: Button = %BackButton
@onready var host_button: Button = %HostButton
@onready var join_status: Label = %JoinStatus
@onready var host_list: VBoxContainer = %HostList
@onready var join_back_button: Button = %JoinBackButton
@onready var address_edit: LineEdit = %AddressEdit
@onready var address_join_button: Button = %AddressJoinButton
@onready var tutorials_check: CheckButton = %TutorialsCheck
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var mode_menu: Control = %ModeMenu
@onready var standard_button: Button = %StandardButton
@onready var mode_back_button: Button = %ModeBackButton
@onready var custom_button: Button = %CustomButton
@onready var boss_rush_button: Button = %BossRushButton
## Campaign or Arena, after Local (or Squads > Host a Game).
@onready var play_menu: Control = %PlayMenu
@onready var play_heading: Label = %PlayHeading
@onready var campaign_button: Button = %CampaignButton
@onready var arena_button: Button = %ArenaButton
@onready var play_back_button: Button = %PlayBackButton
## Siege, made in code (_add_siege_button).
var siege_button: Button
var siege_info: Label

const STANDARD_RUN := "res://data/waves/standard_run.tres"
## Seconds the camera takes to pan from one menu to the next.
const PAN_TIME := 0.55
## How many screens of grass run right of the main menu: more than the
## deepest menu (Squads > Play > Arena > Custom is 4 screens in).
const GRASS_SCREENS := 8
## Heading colour on the sign boards (the .tscn headings match it).
const ACCENT := Color(1, 0.86, 0.5)
const CustomGameMenu := preload("res://scripts/ui/custom_game_menu.gd")
const MenuDecals := preload("res://scripts/ui/menu_decals.gd")
const BossTestMenu := preload("res://scripts/ui/boss_test_menu.gd")
## Custom game setup (number of waves, enemies, objectives), built in code.
var custom_menu: CustomGameMenu
const TutorialMenu := preload("res://scripts/ui/tutorial_menu.gd")
const Version := preload("res://scripts/version.gd")
const PlayerBar := preload("res://scripts/profiles/player_bar.gd")
const ProfileManager := preload("res://scripts/profiles/profile_manager.gd")
const ChallengesMenu := preload("res://scripts/ui/challenges_menu.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const SlabStyle := preload("res://scripts/ui/slab_style.gd")
## Who's signed in, across the top (scripts/profiles/player_bar.gd). Only
## player 1 drives these menus; the bar takes everyone else's input.
var player_bar: PlayerBar
## "Press A to start", in place of the main menu's buttons while nobody's
## signed in.
var start_prompt: RichTextLabel
## The main menu's buttons, and whether each is shown once someone's signed
## in (some never are: Exit on the web...).
var _menu_buttons := {}
## Settings > Profiles: rename and delete local profiles.
var profiles_button: Button
## The how-to-play slide show, built in code; its main menu button is a copy
## of Settings (_add_tutorial_button).
var tutorial_menu: TutorialMenu
var tutorial_button: Button
## Under the main menu's buttons: "{MENU} Settings  {VIEW} Challenges" (the
## controller's Menu / View buttons open them; Esc or P / Tab on the
## keyboard; each half can be clicked). See _add_menu_hints().
var menu_hints: HBoxContainer

## Session id of the host we're connecting to, or "" while just browsing.
## ADDRESS_JOIN while connecting to (or looking up) a typed address.
var _connecting_to := ""
## Bumped whenever the join menu opens or closes, so a hostname lookup that
## finishes after the player left the menu is ignored.
var _join_attempt := 0
## Why we're back on the join menu (a game ended, hosting failed...): shown
## in place of "Searching the LAN..." until the player does something else.
var _join_notice := ""
## The Challenges page while it's open (made fresh each time, freed once the
## camera has panned away from it).
var challenges_page: ChallengesMenu

const ADDRESS_JOIN := "<address>"

## Every menu page on the strip.
var _pages: Array[Control] = []
## The menus open, main menu first; page i sits i screens right of the main
## menu, and the last one is on screen. Pages not in it are hidden (once the
## camera has panned away from them).
var _stack: Array[Control] = []
var _pan_tween: Tween
## How far right the camera is, in UI units (0 = the main menu).
var _camera_x := 0.0

## What the play / arena menus are choosing for: a local game, or a squads
## game we're about to host.
enum ModeFor { LOCAL, HOST }
var _mode_for := ModeFor.LOCAL


func _ready() -> void:
	# Stone panels sit in the meadow here (grass round their feet).
	add_to_group(StonePanelStyle.MEADOW_MENUS)
	MenuDecals.attach(grass, 0)  # flowers, rocks... over the grass strip
	new_local_game_button.pressed.connect(_on_new_local_game_pressed)
	new_squads_game_button.pressed.connect(_open_join_menu)
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(func(): get_tree().quit())
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_close_settings)
	host_button.pressed.connect(_host_from_join_menu)
	join_back_button.pressed.connect(_close_join_menu)
	address_join_button.pressed.connect(_join_by_address)
	address_edit.text_submitted.connect(func(_text): _join_by_address())
	tutorials_check.toggled.connect(func(pressed: bool) -> void:
		Global.show_objective_tutorials = pressed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	standard_button.pressed.connect(_choose_mode.bind(Global.MODE_STANDARD))
	boss_rush_button.pressed.connect(_choose_mode.bind(Global.MODE_BOSS_RUSH))
	custom_button.pressed.connect(_open_custom_menu)
	mode_back_button.pressed.connect(_close_mode_menu)
	campaign_button.pressed.connect(_choose_mode.bind(Global.MODE_BRAID))
	arena_button.pressed.connect(_open_mode_menu)
	play_back_button.pressed.connect(_close_play_menu)
	_add_siege_button()
	_add_profiles_button()
	_add_version_label()

	custom_menu = CustomGameMenu.new()
	custom_menu.name = "CustomMenu"
	var standard_run: WaveSet = load(STANDARD_RUN)
	custom_menu.build(mode_menu.get_node("Panel").get_theme_stylebox("panel"), standard_run.wave_count())
	custom_menu.confirmed.connect(_on_custom_confirmed)
	custom_menu.cancelled.connect(_close_custom_menu)
	custom_menu.boss_test_requested.connect(_open_boss_test_menu)
	strip.add_child(custom_menu)

	_add_tutorial_button()
	_add_menu_hints()
	tutorial_menu = TutorialMenu.new()
	tutorial_menu.name = "TutorialMenu"
	tutorial_menu.build(mode_menu.get_node("Panel").get_theme_stylebox("panel"), ACCENT)
	tutorial_menu.closed.connect(_close_tutorial)
	strip.add_child(tutorial_menu)

	_pages = [main_menu, settings_menu, join_menu, play_menu,
		mode_menu, custom_menu, tutorial_menu]
	for page in _pages:
		# Placed by _layout(), not stretched over the screen.
		page.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		page.hide()
		# Each slab button its own weathering; the main menu's stand in the
		# grass.
		var buttons := page.find_children("*", "Button", true, false).filter(
			func(b: Node) -> bool: return b.get_class() == "Button")
		SlabStyle.vary(buttons, page == main_menu)
	resized.connect(_layout)

	for control in find_children("*", "BaseButton", true, false) \
			+ find_children("*", "Range", true, false):
		_focus_on_hover(control)

	Squads.hosts_changed.connect(_rebuild_host_list)
	Squads.joined.connect(_on_joined)
	Squads.session_ended.connect(_on_session_ended)

	# Quit isn't meaningful in a web export, and Squads needs ENet (UDP),
	# which browsers don't allow (see Squads.is_supported()).
	quit_button.visible = not OS.has_feature("web")
	new_squads_game_button.visible = Squads.is_supported()
	_add_player_bar()

	# Back from a squads game that ended (host left, etc.): say why.
	if not Squads.notice.is_empty() and not player_bar.waiting_to_start():
		var notice := Squads.notice
		Squads.notice = ""
		_return_to_join_menu(notice)
	elif Global.return_to_menu and not _menus_locked():
		_return_from_character_select()
	else:
		Squads.notice = ""
		_reset_to([main_menu])
		_apply_start_prompt()
	Global.return_to_menu = false


func _exit_tree() -> void:
	Global.profiles.player_one_menus = false
	Global.profiles.menu_gate = Callable()


func _unhandled_input(event: InputEvent) -> void:
	# Escape / B (controller) backs out of whichever sub-menu is open.
	if event.is_action_pressed("escape") and _current() != main_menu:
		var current := _current()
		if current == settings_menu:
			_close_settings()
		elif current == tutorial_menu:
			_close_tutorial()
		elif current == custom_menu:
			_close_custom_menu()
		elif current == mode_menu:
			_close_mode_menu()
		elif current == play_menu:
			_close_play_menu()
		elif current == join_menu:
			_close_join_menu()
		else:
			return
		get_viewport().set_input_as_handled()
		return

	# Menu (Start) opens Settings from the main menu, and closes it again;
	# View (Back / Select) opens Challenges. Esc or P / Tab on the keyboard.
	if event.is_action_pressed("pause") and not event.is_echo():
		if _current() == settings_menu:
			_close_settings()
			get_viewport().set_input_as_handled()
		elif _on_main_menu():
			_open_settings()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("stats_menu") and not event.is_echo():
		if _on_main_menu():
			_open_challenges()
			get_viewport().set_input_as_handled()
		return

	# If focus was lost (e.g. mouse clicked the background), let a controller or
	# keyboard press re-focus the menu so A / Enter keeps working.
	if get_viewport().gui_get_focus_owner() == null and _default_focus() != null:
		for action in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if event.is_action_pressed(action):
				_default_focus().grab_focus()
				get_viewport().set_input_as_handled()
				return


## The main menu is on screen, someone's signed in to drive it, and no page
## (profiles, Boss Test) is open over it.
func _on_main_menu() -> bool:
	if _menus_locked() or _current() != main_menu or _stack.size() > 1:
		return false
	for child in get_children():
		if child.get_script() in [BossTestMenu, ProfileManager]:
			return false
	return true


## Hovering a button / slider moves the keyboard-controller focus to it, so
## only one thing ever looks selected.
func _focus_on_hover(control: Control) -> void:
	control.mouse_entered.connect(func() -> void:
		if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE \
				and not (control is BaseButton and control.disabled):
			control.grab_focus())


func _default_focus() -> Control:
	var current := _current()
	if _menus_locked():
		return null
	if current == settings_menu:
		return volume_slider
	if current == tutorial_menu:
		return tutorial_menu.next_button
	if current == custom_menu:
		return custom_menu.continue_button
	if current == mode_menu:
		match Global.game_mode:
			Global.MODE_CUSTOM:
				return custom_button
			Global.MODE_BOSS_RUSH:
				return boss_rush_button
		return standard_button
	if current == play_menu:
		return campaign_button
	if current == join_menu:
		for child in host_list.get_children():
			if not child.disabled:
				return child
		return host_button if not host_button.disabled else join_back_button
	return new_local_game_button


# --- Menu pages and the camera ------------------------------------------------

## The menu on screen (or being panned to).
func _current() -> Control:
	return _stack.back() if not _stack.is_empty() else main_menu


## Open `page` one screen right of the current menu and pan over to it.
func _push(page: Control) -> void:
	_stack.append(page)
	# A menu still sliding away after going back may sit in that spot.
	_hide_offstage()
	page.show()
	_layout_page(page, _stack.size() - 1)
	_pan()


## Pan back to the menu left of the current one.
func _pop() -> void:
	if _stack.size() > 1:
		_stack.pop_back()
		_pan()


## Jump straight (no pan) to `pages` open, the last one on screen.
func _reset_to(pages: Array) -> void:
	_stack.assign(pages)
	_hide_offstage()
	_layout()
	_pan(true)


## Move the camera to the current menu, and let only that menu take focus
## and clicks (so arrow keys can't reach a menu off-screen).
func _pan(instant := false) -> void:
	var current := _current()
	for page in _pages:
		var active := page == current
		page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if active \
			else Control.FOCUS_BEHAVIOR_DISABLED
		page.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if active \
			else Control.MOUSE_BEHAVIOR_DISABLED
		if page in _stack:
			page.show()
	if _pan_tween:
		_pan_tween.kill()
	var target := (_stack.size() - 1) * size.x
	if instant:
		_set_camera_x(target)
		_hide_offstage()
		return
	# Starts from wherever the camera is, so a quick Back mid-pan turns round.
	_pan_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_method(_set_camera_x, _camera_x, target, PAN_TIME)
	_pan_tween.tween_callback(_hide_offstage)


func _set_camera_x(x: float) -> void:
	_camera_x = x
	# Land on whole screen pixels so the grass's pixels don't shimmer.
	var pixels_per_unit := get_viewport().get_final_transform().x.x
	if pixels_per_unit > 0.0:
		x = roundf(x * pixels_per_unit) / pixels_per_unit
	strip.position.x = -x


func _hide_offstage() -> void:
	for page in _pages.duplicate():
		if page not in _stack:
			page.hide()
			# Pages made fresh each time they open (Challenges) go once
			# they're off screen.
			if page == challenges_page:
				_pages.erase(page)
				page.queue_free()
				challenges_page = null


## Size the pages and grass to the screen (which, in UI units, is wider on
## wide windows) and put the camera back on the current menu.
func _layout() -> void:
	for i in _stack.size():
		_layout_page(_stack[i], i)
	# Same size as the grass in game (see Global.MENU_GRASS_SCALE).
	var texel := Global.MENU_GRASS_SCALE
	grass.scale = Vector2(texel, texel)
	grass.position = Vector2(-size.x, 0)
	grass.size = Vector2(size.x * (GRASS_SCREENS + 1), size.y) / texel
	_pan(true)


func _layout_page(page: Control, column: int) -> void:
	page.position = Vector2(column * size.x, 0)
	page.size = size


func _on_new_local_game_pressed() -> void:
	_open_play_menu(ModeFor.LOCAL)


# --- Game mode ----------------------------------------------------------------

## Campaign or Arena: for a local game, or (Squads > Host) a hosted one.
func _open_play_menu(mode_for: ModeFor) -> void:
	_mode_for = mode_for
	play_heading.text = "Host a Game" if mode_for == ModeFor.HOST else "Local Game"
	siege_button.visible = mode_for == ModeFor.LOCAL
	siege_info.visible = mode_for == ModeFor.LOCAL
	_push(play_menu)
	_default_focus().grab_focus()


## Siege (scripts/siege/), under Arena on the play menu: a copy of the
## Arena button and its line, made here so the scene file stays as it is.
## Local games only for now (hidden when hosting).
func _add_siege_button() -> void:
	var arena_info := arena_button.get_parent().get_node("ArenaInfo") as Label
	siege_button = arena_button.duplicate(Node.DUPLICATE_GROUPS) as Button
	siege_button.unique_name_in_owner = false
	siege_button.name = "SiegeButton"
	siege_button.text = "Siege"
	siege_info = arena_info.duplicate(Node.DUPLICATE_GROUPS) as Label
	siege_info.unique_name_in_owner = false
	siege_info.name = "SiegeInfo"
	siege_info.text = "Build defenses down the lanes and keep the crystal standing."
	var box := arena_info.get_parent()
	box.add_child(siege_button)
	box.move_child(siege_button, arena_info.get_index() + 1)
	box.add_child(siege_info)
	box.move_child(siege_info, siege_button.get_index() + 1)
	siege_button.pressed.connect(_choose_mode.bind(Global.MODE_SIEGE))


func _close_play_menu() -> void:
	_pop()
	if _mode_for == ModeFor.HOST:
		_start_join_browsing()
		host_button.grab_focus()
	else:
		new_local_game_button.grab_focus()


## The Arena menu: Standard, Custom, Boss Rush.
func _open_mode_menu() -> void:
	_push(mode_menu)
	_default_focus().grab_focus()


func _close_mode_menu() -> void:
	_pop()
	arena_button.grab_focus()


func _choose_mode(mode: String) -> void:
	Global.game_mode = mode
	if _mode_for == ModeFor.HOST:
		_start_hosting()
	else:
		_to_character_select()


## Off to character select, remembering which menu to come back to if player
## 1 backs out of it (Squads games come back to the join menu).
func _to_character_select() -> void:
	var pages: Array[String] = []
	for page in ([main_menu, join_menu] if Squads.is_active() else _stack):
		pages.append(page.name)
	Global.title_back_pages = pages
	Global.go_to_character_select()


## Character select's Back: open the menus it was opened from again.
func _return_from_character_select() -> void:
	var pages: Array = [main_menu]
	for page_name in Global.title_back_pages:
		for page in _pages:
			if page.name == page_name and page != main_menu:
				pages.append(page)
	_mode_for = ModeFor.LOCAL  # (Squads games come back to the join menu)
	play_heading.text = "Local Game"
	siege_button.visible = true
	siege_info.visible = true
	_reset_to(pages)
	if custom_menu in pages:
		custom_menu.open(false)
	if join_menu in pages:
		_start_join_browsing()
	_apply_start_prompt()
	var focus := _default_focus()
	if focus:
		focus.grab_focus()


# --- Custom game ----------------------------------------------------------------

func _open_custom_menu() -> void:
	_push(custom_menu)
	custom_menu.open(_mode_for == ModeFor.HOST)


func _close_custom_menu() -> void:
	_pop()
	custom_button.grab_focus()


func _on_custom_confirmed() -> void:
	_choose_mode(Global.MODE_CUSTOM)


## The Boss Test setup, over the custom game screen. Start goes to character
## select with the test armed (the mode doesn't matter: the run is just the
## boss); Cancel comes back here.
func _open_boss_test_menu() -> void:
	var menu := BossTestMenu.new()
	menu.finished.connect(func(confirmed: bool) -> void:
		if confirmed:
			Global.game_mode = Global.MODE_STANDARD
			_to_character_select()
		else:
			custom_menu.boss_test_button.grab_focus())
	_add_page(menu)


# --- Squads -----------------------------------------------------------------

## "New Squads Game": straight to the list of games on the LAN to join, with
## a "Host a Game" button for starting one instead.
func _open_join_menu() -> void:
	_join_notice = ""
	address_edit.text = Global.squads_last_address
	_push(join_menu)
	_start_join_browsing()
	_default_focus().grab_focus()


## Back to the join menu (from wherever past it), saying why.
func _return_to_join_menu(message: String) -> void:
	var at := _stack.find(join_menu)
	if at == -1:
		_reset_to([main_menu, join_menu])
	else:
		_stack.resize(at + 1)
		_pan()
	_join_notice = message
	_start_join_browsing()
	host_button.grab_focus()


## Look for games on the LAN and list them (the join menu is on screen, or
## being panned back to).
func _start_join_browsing() -> void:
	_join_attempt += 1
	_connecting_to = ""
	_set_address_row_enabled(true)
	Squads.start_browsing()
	_rebuild_host_list()


## Host a Game: Campaign or Arena next (_choose_mode then hosts). No more
## looking for other games meanwhile; Back there starts again.
func _host_from_join_menu() -> void:
	if not _connecting_to.is_empty():
		return
	_join_attempt += 1
	_join_notice = ""
	Squads.stop_browsing()
	_open_play_menu(ModeFor.HOST)


## Host straight away. Joiners see the game as "{player 1's profile}'s Game".
func _start_hosting() -> void:
	var custom := Global.custom_settings if Global.game_mode == Global.MODE_CUSTOM else {}
	var err := Squads.host(Global.game_mode, custom)
	if err != OK:
		_return_to_join_menu("Couldn't host a game (%s). Is another game already hosting on this computer?" % error_string(err))
		return
	_to_character_select()


func _close_join_menu() -> void:
	_join_attempt += 1
	Squads.leave()
	_connecting_to = ""
	_join_notice = ""
	_pop()
	new_squads_game_button.grab_focus()


func _rebuild_host_list() -> void:
	if _current() != join_menu or not _connecting_to.is_empty():
		return
	# Keep focus on the same host across rebuilds so the list doesn't jump.
	var focused := get_viewport().gui_get_focus_owner()
	var focused_id: String = focused.get_meta("host_id", "") if focused and focused.get_parent() == host_list else ""
	for child in host_list.get_children():
		host_list.remove_child(child)
		child.queue_free()

	var ids := Squads.hosts.keys()
	ids.sort_custom(func(a, b): return Squads.hosts[a]["name"] < Squads.hosts[b]["name"])
	for id in ids:
		var info: Dictionary = Squads.hosts[id]
		var button := Button.new()
		# Rebuilt as hosts come and go: each host's slab keeps its stone.
		StonePanelStyle.same_stone(button, ["host", id])
		button.custom_minimum_size = Vector2(1300, 140)
		button.add_theme_font_size_override("font_size", 56)
		var state := "%d/%d squads" % [info["squads"], Squads.MAX_SQUADS] if info["open"] else "Full / in progress"
		var mode := Global.mode_name(str(info.get("mode", "")))
		button.text = "%s   (%s, %s)" % [info["name"], mode, state]
		button.disabled = not info["open"]
		button.set_meta("host_id", id)
		button.pressed.connect(_on_host_chosen.bind(id))
		_focus_on_hover(button)
		host_list.add_child(button)
		if id == focused_id:
			button.grab_focus()

	_set_address_row_enabled(true)
	if not _join_notice.is_empty():
		join_status.text = _join_notice
	else:
		join_status.text = "Searching the LAN..." if ids.is_empty() else "Choose a game to join"
	if get_viewport().gui_get_focus_owner() == null:
		_default_focus().grab_focus()


func _on_host_chosen(id: String) -> void:
	var info: Dictionary = Squads.hosts.get(id, {})
	if info.is_empty():
		return
	var err := Squads.join(info["ip"], info["port"])
	if err != OK:
		join_status.text = "Couldn't connect (%s)" % error_string(err)
		Squads.start_browsing()
		return
	_connecting_to = id
	_join_notice = ""
	join_status.text = "Joining %s..." % info["name"]
	for child in host_list.get_children():
		child.disabled = true
	_set_address_row_enabled(false)
	join_back_button.grab_focus()


func _join_by_address() -> void:
	if not _connecting_to.is_empty():
		return
	var target := Squads.parse_address(address_edit.text)
	if target.has("error"):
		join_status.text = target["error"]
		address_edit.grab_focus()
		return
	Global.squads_last_address = address_edit.text.strip_edges()
	Global.save_settings()
	_join_notice = ""
	# Hosts_changed won't rebuild the list while _connecting_to is set.
	_connecting_to = ADDRESS_JOIN
	for child in host_list.get_children():
		child.disabled = true
	_set_address_row_enabled(false)
	join_back_button.grab_focus()
	var host: String = target["host"]
	var attempt := _join_attempt
	if not host.is_valid_ip_address():
		join_status.text = "Looking up %s..." % host
	var ip: String = await Squads.resolve_host(host)
	if attempt != _join_attempt:
		return  # The player left the join menu meanwhile.
	if ip.is_empty():
		_connecting_to = ""
		_rebuild_host_list()
		join_status.text = "Couldn't find \"%s\"." % host
		address_edit.grab_focus()
		return
	# join() stops browsing.
	var err := Squads.join(ip, target["port"])
	if err != OK:
		_connecting_to = ""
		Squads.start_browsing()
		_rebuild_host_list()
		join_status.text = "Couldn't connect (%s)" % error_string(err)
		return
	join_status.text = "Connecting to %s..." % Global.squads_last_address


func _set_address_row_enabled(enabled: bool) -> void:
	address_edit.editable = enabled
	address_join_button.disabled = not enabled
	host_button.disabled = not enabled


func _on_joined() -> void:
	_to_character_select()


func _on_session_ended(reason: String) -> void:
	Squads.notice = ""
	if _current() == join_menu:
		# Failed to join: show why and keep browsing.
		var by_address := _connecting_to == ADDRESS_JOIN
		_connecting_to = ""
		_join_notice = reason
		if by_address and reason == Squads.CONNECT_FAILED:
			_join_notice += " Check the address, and that the host has forwarded UDP port %d." % Squads.GAME_PORT
		Squads.start_browsing()
		_rebuild_host_list()
	else:
		_return_to_join_menu(reason)


# --- Players and profiles -----------------------------------------------------

## The player bar over the menus (it stays put while they pan), taking every
## input event first so only player 1 drives the menus.
func _add_player_bar() -> void:
	player_bar = PlayerBar.new()
	player_bar.name = "PlayerBar"
	add_child(player_bar)
	player_bar.player_one_changed.connect(_on_player_one_changed)
	Global.profiles.player_one_menus = true
	Global.profiles.menu_gate = player_bar.gate
	# "Press A to start", where the buttons go.
	var box := new_local_game_button.get_parent()
	for child in box.get_children():
		if child is Button:
			_menu_buttons[child] = child.visible
	start_prompt = ButtonPrompts.label("Press {A} to start", Color(1, 0.94, 0.8), 72, 10)
	start_prompt.add_theme_font_override("normal_font", UiFonts.BOLD)
	StonePanelStyle.back_hint(start_prompt, 60, 24)
	ButtonPrompts.keep_icon_height(start_prompt)  # or "Choose a profile"
	box.add_child(start_prompt)
	box.move_child(start_prompt, new_local_game_button.get_index())


## True until player 1 has signed in: no menus to drive yet.
func _menus_locked() -> bool:
	return player_bar.waiting_to_start() or Global.profiles.player_one() == -1


## Nobody's signed in: the main menu just asks someone to press A (and the
## player bar waits for it; then for them to choose a profile). Otherwise its
## buttons are back, focused.
func _apply_start_prompt() -> void:
	var waiting := _menus_locked()
	start_prompt.visible = waiting
	ButtonPrompts.set_text(start_prompt, "Press {A} to start" if player_bar.waiting_to_start()
		else "Choose a profile")
	for button: Button in _menu_buttons:
		button.visible = _menu_buttons[button] and not waiting
	if menu_hints:
		menu_hints.visible = not waiting
	if waiting:
		var focus := get_viewport().gui_get_focus_owner()
		if focus:
			focus.release_focus()
	elif get_viewport().gui_get_focus_owner() == null:
		_default_focus().grab_focus()


func _on_player_one_changed() -> void:
	if _menus_locked():
		# Everyone signed out: back to the start.
		if join_menu in _stack:
			_join_attempt += 1
			Squads.leave()
			_connecting_to = ""
		if tutorial_menu in _stack:
			tutorial_menu.close()
		for child in get_children():
			if child.get_script() in [BossTestMenu, ProfileManager]:
				child.queue_free()
		if _stack.size() > 1:
			_reset_to([main_menu])
	_apply_start_prompt()


## "Profiles" on the settings page, above Back: a copy of the Back button,
## made here so the scene file stays as it is.
func _add_profiles_button() -> void:
	profiles_button = back_button.duplicate(Node.DUPLICATE_GROUPS) as Button
	profiles_button.unique_name_in_owner = false
	profiles_button.name = "ProfilesButton"
	profiles_button.text = "Profiles"
	var box := back_button.get_parent()
	box.add_child(profiles_button)
	box.move_child(profiles_button, back_button.get_index())
	profiles_button.pressed.connect(_open_profile_manager)


## Rename and delete local profiles, over the settings page.
func _open_profile_manager() -> void:
	var manager := ProfileManager.new()
	manager.closed.connect(func() -> void:
		if is_instance_valid(profiles_button):
			profiles_button.grab_focus())
	_add_page(manager)


# --- Tutorial ---------------------------------------------------------------

## The game's version (scripts/version.gd) in the bottom-right corner, over
## the strip so it stays put while the menus pan.
func _add_version_label() -> void:
	var label := Version.make_label()
	add_child(label)
	Version.place_label(label)


## "Tutorial" on the main menu, just above Settings: a copy of the Settings
## button, made here so the scene file stays as it is.
func _add_tutorial_button() -> void:
	tutorial_button = settings_button.duplicate(Node.DUPLICATE_GROUPS) as Button
	tutorial_button.unique_name_in_owner = false
	tutorial_button.name = "TutorialButton"
	tutorial_button.text = "Tutorial"
	var box := settings_button.get_parent()
	box.add_child(tutorial_button)
	box.move_child(tutorial_button, settings_button.get_index())
	tutorial_button.pressed.connect(_open_tutorial)


## The Settings button's place on the main menu goes to a hint row under
## the buttons, "{MENU} Settings     {VIEW} Challenges": those controller
## buttons open them (_unhandled_input), and each half can be clicked. The
## Settings button stays in the scene file, hidden.
func _add_menu_hints() -> void:
	settings_button.hide()
	settings_button.focus_mode = Control.FOCUS_NONE
	menu_hints = HBoxContainer.new()
	menu_hints.name = "MenuHints"
	menu_hints.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_hints.add_theme_constant_override("separation", 24)
	menu_hints.add_child(_menu_hint("{MENU} Settings", _open_settings))
	menu_hints.add_child(_menu_hint("{VIEW} Challenges", _open_challenges))
	settings_button.get_parent().add_child(menu_hints)


## One clickable half of the hint row: `text` on a dark stone tablet.
func _menu_hint(text: String, action: Callable) -> RichTextLabel:
	var hint := ButtonPrompts.label(text, Color(1, 0.94, 0.8), 56, 8)
	hint.add_theme_font_override("normal_font", UiFonts.BOLD)
	StonePanelStyle.back_hint(hint, 32, 12)
	hint.mouse_filter = Control.MOUSE_FILTER_STOP
	hint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hint.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT and _on_main_menu():
			accept_event()
			action.call())
	return hint


## Every challenge, and which each signed-in player has earned: a page on
## the strip like the other menus (the camera pans over to it), made fresh
## each time and freed once it's panned away from (_hide_offstage).
func _open_challenges() -> void:
	if challenges_page:
		return
	challenges_page = ChallengesMenu.new()
	challenges_page.name = "ChallengesMenu"
	strip.add_child(challenges_page)
	challenges_page.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_pages.append(challenges_page)
	challenges_page.closed.connect(_close_challenges)
	_push(challenges_page)


func _close_challenges() -> void:
	_pop()
	if _default_focus():
		_default_focus().grab_focus()


## Adds a page over the menus, under the player bar (so a player's sign-in
## menu drops down in front of it).
func _add_page(page: Control) -> void:
	add_child(page)
	if player_bar:
		move_child(player_bar, -1)


func _open_tutorial() -> void:
	_push(tutorial_menu)
	tutorial_menu.open()


func _close_tutorial() -> void:
	tutorial_menu.close()
	_pop()
	tutorial_button.grab_focus()


# --- Settings ---------------------------------------------------------------

func _open_settings() -> void:
	volume_slider.set_value_no_signal(Global.master_volume * 100.0)
	volume_value.text = "%d%%" % int(volume_slider.value)
	fullscreen_check.set_pressed_no_signal(Global.fullscreen)
	tutorials_check.set_pressed_no_signal(Global.show_objective_tutorials)
	music_slider.set_value_no_signal(Global.music_volume * 100.0)
	music_value.text = "%d%%" % int(music_slider.value)
	sfx_slider.set_value_no_signal(Global.sfx_volume * 100.0)
	sfx_value.text = "%d%%" % int(sfx_slider.value)
	if not Global.fullscreen_supported():
		fullscreen_check.disabled = true
		fullscreen_check.text = "Fullscreen (not in editor Game tab)"
		fullscreen_check.tooltip_text = "Fullscreen can't be used while the game is embedded in the editor's Game tab. Run it in a separate window or export it."
	_push(settings_menu)
	volume_slider.grab_focus()


func _close_settings() -> void:
	Global.save_settings()
	_pop()
	if _default_focus():
		_default_focus().grab_focus()


func _on_volume_changed(value: float) -> void:
	Global.master_volume = value / 100.0
	volume_value.text = "%d%%" % int(value)
	Global.apply_settings()


func _on_music_volume_changed(value: float) -> void:
	Global.music_volume = value / 100.0
	music_value.text = "%d%%" % int(value)
	Global.apply_settings()


func _on_sfx_volume_changed(value: float) -> void:
	Global.sfx_volume = value / 100.0
	sfx_value.text = "%d%%" % int(value)
	Global.apply_settings()


func _on_fullscreen_toggled(pressed: bool) -> void:
	Global.fullscreen = pressed
	Global.apply_settings()
