extends "res://tests/test_case.gd"
## Player profiles and sign-in (game/profiles/): the profile service, the
## title screen's player bar (only player 1 drives the menus) and character
## select joining signed-in players. Each test works on its own profiles file
## and puts the real session back afterwards.

const ProfileService := preload("res://game/profiles/profile_service.gd")
const TEST_PATH := "user://test_profiles.cfg"
const TITLE_SCENE := preload("res://game/ui/title_screen.tscn")
const CHARACTER_SELECT_SCENE := preload("res://game/ui/character_select.tscn")
const ProfilePicker := preload("res://game/profiles/profile_picker.gd")
const ReconnectPrompt := preload("res://game/profiles/reconnect_prompt.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeProgressCard := preload("res://game/siege/siege_progress_card.gd")
const SiegeDefense := preload("res://game/siege/siege_defense.gd")


## Stands in for a Player in the reconnect prompt's test.
class FakePlayer extends Node:
	var bot: Node = null
	var player_index := 0
	var device := 0

func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)
	var profiles := Global.profiles
	for i in profiles.session.size():
		profiles.session[i] = {}


func _exit_tree() -> void:
	if release_test_profiles(TEST_PATH):
		Global.profiles.player_one_menus = false
		Global.profiles.menu_gate = Callable()


func test_local_profiles_keep_their_data() -> void:
	var profiles := Global.profiles
	check_eq(profiles.name_problem("   "), "Type a name first", "blank names refused")
	var sam := profiles.create_local_profile("  Sam  ")
	check(sam != "", "made Sam")
	check_eq(profiles.profile_name(sam), "Sam", "name tidied")
	check(profiles.create_local_profile("sam") == "", "same name (any case) refused")
	var long_id := profiles.create_local_profile("Bartholomew the Great")
	check(long_id != "", "long names made")
	check_eq(profiles.profile_name(long_id), "Bartholomew", "cut to the max length (and tidied)")
	profiles.set_value(sam, "last_class", "sniper")
	profiles.load_profiles()  # (from the file)
	check_eq(str(profiles.get_value(sam, "last_class", "")), "sniper", "kept in the file")
	check(profiles.rename_profile(sam, "Samwise"), "renamed")
	check_eq(profiles.profile_name(sam), "Samwise", "new name")
	check_eq(profiles.get_value("", "last_class", "none"), "none", "guests keep nothing")
	check(profiles.delete_profile(sam), "deleted")
	check(not profiles.has_profile(sam), "gone")


func test_sign_in_and_out() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	var kit := profiles.create_local_profile("Kit")
	check_eq(profiles.player_one(), -1, "nobody signed in yet")
	check(profiles.sign_in(1, 3, sam), "Sam on controller 3, slot 2")
	check_eq(profiles.player_one(), 1, "the lowest slot is player 1")
	check_eq(profiles.menu_device(), 3, "player 1's controller drives the menus")
	check(not profiles.sign_in(2, 4, sam), "a profile signs in once")
	check(not profiles.delete_profile(sam), "can't delete a signed-in profile")
	check(profiles.sign_in(0, Global.KEYBOARD, kit), "Kit on the keyboard, slot 1")
	check_eq(profiles.player_one(), 0, "Kit's player 1 now")
	check(profiles.sign_in_guest(2, 5), "a guest")
	check(profiles.sign_in_guest(3, 6), "another guest")
	check_eq(profiles.player_name(2), "Guest", "first guest's name")
	check_eq(profiles.player_name(3), "Guest 2", "second guest's name")
	check(profiles.sign_in_guest(3, 3), "controller 3 again, as a guest")
	check_eq(profiles.slot_of_profile(sam), -1, "one sign-in per controller: Sam's signed out")
	var moves := []
	var note_moves := func(m: Dictionary) -> void: moves.append(m)
	profiles.slots_moved.connect(note_moves)
	profiles.sign_out(0)
	profiles.slots_moved.disconnect(note_moves)
	check_eq(profiles.player_one(), 0, "player 1 left: everyone moved up")
	check_eq(profiles.player_name(0), "Guest", "the guest in slot 3 is player 1 now")
	check_eq(profiles.player_name(1), "Guest 2", "...and controller 3's guest player 2")
	check(not profiles.is_signed_in_slot(2) and not profiles.is_signed_in_slot(3), "slots 3 and 4 free")
	check_eq(moves, [{2: 0, 3: 1}], "who moved where")
	profiles.sign_out(1)
	check_eq(profiles.player_one(), 0, "player 2 leaving moves nobody")
	check(profiles.rename_profile(kit, "Kitty"), "rename while signed out")


func test_disconnected_controller_waits_and_can_be_taken_over() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	profiles.sign_in(0, 2, sam)
	profiles._on_joy_connection_changed(2, false)
	check(profiles.is_signed_in(sam), "still signed in")
	check_eq(profiles.waiting_slot(), 0, "waiting for a controller")
	profiles._on_joy_connection_changed(2, true)
	check_eq(profiles.waiting_slot(), -1, "back")
	profiles._on_joy_connection_changed(2, false)
	profiles.reassign(0, 7)
	check_eq(profiles.session[0]["device"], 7, "taken over by controller 7")
	check(profiles.session[0]["connected"], "connected again")


func test_campaign_unlock_goes_to_the_first_profile() -> void:
	var profiles := Global.profiles
	profiles.adopt_legacy("campaign_cleared", true)
	var first := profiles.create_local_profile("First")
	var second := profiles.create_local_profile("Second")
	check(profiles.get_value(first, "campaign_cleared", false), "first profile inherits it")
	check(not profiles.get_value(second, "campaign_cleared", false), "only the first")
	profiles.adopt_legacy("campaign_cleared", true)
	var third := profiles.create_local_profile("Third")
	check(not profiles.get_value(third, "campaign_cleared", false), "given once")
	profiles.sign_in(0, 0, second)
	check(not profiles.anyone_has("campaign_cleared"), "Second hasn't cleared it")
	profiles.sign_in(1, 1, first)
	check(profiles.anyone_has("campaign_cleared"), "First has")
	Global.players = [{"slot": 0, "profile": second}, {"slot": 1, "profile": ""}]
	Global.mark_campaign_cleared()
	check(profiles.get_value(second, "campaign_cleared", false), "winning the Campaign unlocks it")
	Global.players = []


func test_new_profile_typed_on_the_picker() -> void:
	var profiles := Global.profiles
	var picker := ProfilePicker.new()
	add_child(picker)
	picker.open(0, 4)
	picker.press("accept")  # + New profile (the first row, with none made yet)
	check(picker.is_typing(), "the keyboard's up")
	picker.press("accept")  # A
	picker.press("right")
	picker.press("accept")  # b (lower case after the first letter)
	picker.press("reroll")  # Y: done
	check_eq(profiles.player_name(0), "Ab", "made Ab and signed in")
	check_eq(profiles.session[0]["kind"], ProfileService.KIND_LOCAL, "a local profile")
	# The same name again is refused, and the keyboard stays up.
	picker.open(1, 5)
	picker.press("accept")
	for key in ["accept", "right", "accept", "reroll"]:
		picker.press(key)
	check(picker.is_typing(), "still typing")
	check(not profiles.is_signed_in_slot(1), "not signed in")
	picker.press("back")  # deletes the b
	picker.press("back")  # deletes the A
	picker.press("back")  # nothing left: back to the list
	check(not picker.is_typing(), "back to the list")
	picker.queue_free()


func test_only_player_one_drives_the_title_menus() -> void:
	var profiles := Global.profiles
	# (A frame for the earlier tests' nodes to go, and the profile gate to
	# move in front of this one.)
	await get_tree().process_frame
	var title := TITLE_SCENE.instantiate()
	add_child(title)
	await get_tree().process_frame
	check(title.player_bar.waiting_to_start(), "nobody signed in: press A to start")
	check(not title.new_local_game_button.visible, "no menu buttons yet")
	check(title.start_prompt.visible, "start prompt shown")
	# Controller 0 presses A: its profile picker opens.
	_press(0, JOY_BUTTON_A)
	check(not title.player_bar.waiting_to_start(), "choosing a profile")
	check(not title.new_local_game_button.visible, "still no menu buttons while choosing")
	# Down to "Play as guest" (after "+ New profile"), A.
	_press(0, JOY_BUTTON_DPAD_DOWN)
	_press(0, JOY_BUTTON_A)
	check_eq(profiles.menu_device(), 0, "controller 0 is player 1")
	check_eq(profiles.player_name(0), "Guest", "as a guest")
	check(title.new_local_game_button.visible, "menu buttons back")
	# (Containers lay the shown buttons out over the next frames; focus can't
	# move between them till then.)
	for i in 3:
		await get_tree().process_frame
	var focus := get_viewport().gui_get_focus_owner()
	check(focus == title.new_local_game_button, "first button focused")
	# Controller 1 can't move the menu...
	_press(1, JOY_BUTTON_DPAD_DOWN)
	check(get_viewport().gui_get_focus_owner() == focus, "player 2's D-pad doesn't move the menu")
	# ...but player 1 can.
	_press(0, JOY_BUTTON_DPAD_DOWN)
	check(get_viewport().gui_get_focus_owner() != focus, "player 1's D-pad does")
	# Controller 1 joins with A: a picker in the next card; B backs out.
	_press(1, JOY_BUTTON_A)
	check(title.player_bar._picking_slot(1) == 1, "controller 1 choosing in card 2")
	_press(1, JOY_BUTTON_B)
	check_eq(title.player_bar._picking_slot(1), -1, "backed out")
	check(not profiles.is_signed_in_slot(1), "not signed in")
	# Player 1 signs out (Y, then up from "+ New profile" wraps round to the
	# last row, Sign out): back to "press A".
	_press(0, JOY_BUTTON_Y)
	_press(0, JOY_BUTTON_DPAD_UP)
	_press(0, JOY_BUTTON_A)
	check_eq(profiles.player_one(), -1, "signed out")
	check(title.player_bar.waiting_to_start(), "press A to start again")
	title.queue_free()


func test_character_select_joins_signed_in_players() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	profiles.set_value(sam, "last_class", "sniper")
	profiles.set_value(sam, "last_skin", 1)
	profiles.sign_in(1, 0, sam)
	await get_tree().process_frame  # (the earlier tests' nodes go)
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	check(select.slots[0].is_empty(), "nobody in slot 1")
	check(not select.slots[1].is_empty(), "Sam joined in slot 2")
	check_eq(Global.CHARACTERS[select.slots[1]["character"]]["class"], "sniper", "as the class Sam last played")
	check_eq(select.slots[1]["skin"], 1, "and skin")
	check_eq(select._slot_name(1), "Sam", "with Sam's name")
	# Controller 2 isn't signed in: A opens the picker in a free card.
	_press(2, JOY_BUTTON_A)
	check(select.slots[0].get("picking", false), "choosing a profile in card 1")
	check_eq(profiles.free_slot(), 0, "not signed in yet")
	_press(2, JOY_BUTTON_DPAD_DOWN)  # + New profile -> Play as guest
	_press(2, JOY_BUTTON_A)
	check(not select.slots[0]["picking"], "chosen")
	check(profiles.is_guest(0), "signed in as a guest")
	# Sam's controller disconnects: the card waits instead of emptying.
	select._on_joy_connection_changed(0, false)
	profiles._on_joy_connection_changed(0, false)
	check(not select.slots[1].is_empty(), "Sam's card stays")
	check(not select._connected(1), "waiting for the controller")
	# Controller 3 takes Sam over.
	_press(3, JOY_BUTTON_A)
	check_eq(select.slots[1]["device"], 3, "controller 3 is Sam now")
	check(select._connected(1), "connected")
	select.queue_free()
	# Finish loading the game scene it started in the background, so quitting
	# mid-load doesn't spill errors.
	ResourceLoader.load_threaded_get(Global.game_scene())


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func test_x_turns_a_card_to_its_siege_progress() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	profiles.set_value(sam, "last_class", "mage")
	SiegeProgress.add_xp(sam, 0, "mage", SiegeProgress.xp_for_rank(3))
	profiles.sign_in(0, 0, sam)
	profiles.sign_in_guest(1, 1)
	var mode := Global.game_mode
	Global.game_mode = Global.MODE_SIEGE
	await get_tree().process_frame  # (the earlier tests' nodes go)
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	var view: Dictionary = select.views[0]
	check(view["stats"].visible and not view["progress"].visible, "opens on STATS")
	_press(0, JOY_BUTTON_X)
	check(view["progress"].visible and not view["stats"].visible and not view["gun"].visible, "X: PROGRESS")
	check("Rank 3" in _texts(view["progress"]), "Sam's rank as a Mage")
	check(select.views[1]["stats"].visible, "the other card stays as it was")
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	var class_id: String = Global.CHARACTERS[select.slots[0]["character"]]["class"]
	check(class_id != "mage" and "Rank 1" in _texts(view["progress"]), "RB: the next class's")
	check(SiegeProgress.order(class_id)[0]["name"] in _texts(view["progress"]), "with its own defenses")
	_press(0, JOY_BUTTON_A)
	_press(0, JOY_BUTTON_X)
	check(view["stats"].visible and select.slots[0]["ready"], "X back to STATS, still ready")
	_press(1, JOY_BUTTON_X)
	check("Sign in with a profile to keep your rank" in _texts(select.views[1]["progress"]), "a guest's told it won't last")
	_press(1, JOY_BUTTON_Y)
	check(not select.views[1]["progress"].visible, "choosing a profile hides it")
	select.queue_free()
	ResourceLoader.load_threaded_get(Global.game_scene())
	Global.game_mode = Global.MODE_STANDARD
	await get_tree().process_frame
	select = CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	check(not select.views[0]["tabs"].visible, "no tabs in the other modes")
	_press(0, JOY_BUTTON_X)
	check(select.views[0]["stats"].visible, "and X does nothing")
	select.queue_free()
	ResourceLoader.load_threaded_get(Global.game_scene())
	Global.game_mode = mode


## Cards would resize as players change class otherwise.
func test_every_class_fits_on_its_progress_page() -> void:
	for item: Dictionary in SiegeProgressCard.SiegeProgress.SiegeDefenses.LIST:
		# Not through the importer: headless, textures have no pixels.
		var art := Image.load_from_file(ProjectSettings.globalize_path(
			SiegeDefense.ART % str(item.get("art", item["id"])).replace("_", "-")))
		var frames := int(item.get("frames", 1))
		@warning_ignore("integer_division")
		var cell := Vector2i(art.get_width() / frames, art.get_height() / 2)
		@warning_ignore("integer_division")
		var frame := frames / 8 if item.has("tip") else 0
		var cut := AtlasTexture.new()
		cut.atlas = PlaceholderTexture2D.new()
		cut.region = Rect2(art.get_region(Rect2i(Vector2i(frame * cell.x, 0), cell)).get_used_rect())
		check(cut.region.size.x * SiegeProgressCard.ICON_SCALE <= SiegeProgressCard.ICON_WIDTH + 1.0,
			"%s's picture fits its column" % item["id"])
		SiegeProgressCard._icons[item["id"]] = cut
	var select_script := preload("res://game/ui/character_select.gd")
	for class_id: String in SiegeProgress.ORDER:
		var card := SiegeProgressCard.new(select_script.SLOT_WIDTH - select_script.CARD_MARGIN * 2.0)
		add_child(card)
		card.show_progress(class_id, 0, true)
		await get_tree().process_frame
		var height := card.get_combined_minimum_size().y
		check(height > 500.0 and height <= select_script.CARD_PAGE_HEIGHT, "%s: %d high" % [class_id, height])
		card.queue_free()
	SiegeProgressCard._icons.clear()


func test_character_select_b_and_signing_out() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	var kit := profiles.create_local_profile("Kit")
	profiles.sign_in(0, 0, sam)
	profiles.sign_in(1, 1, kit)
	await get_tree().process_frame  # (the earlier tests' nodes go)
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	var kit_character: int = select.slots[1]["character"]
	# Player 2's B does nothing, even when ready.
	_press(1, JOY_BUTTON_A)
	check(select.slots[1]["ready"], "Kit ready")
	_press(1, JOY_BUTTON_B)
	check(select.slots[1]["ready"], "Kit's B: still ready")
	check(not select.is_queued_for_deletion() and Global.return_to_menu == false, "not going back")
	# Y un-readies and opens Kit's picker; B closes it again.
	_press(1, JOY_BUTTON_Y)
	check(select.slots[1]["picking"] and not select.slots[1]["ready"], "Kit's picker, not ready")
	_press(1, JOY_BUTTON_B)
	check(not select.slots[1]["picking"], "picker closed")
	check(profiles.is_signed_in_slot(1), "still signed in")
	# A new controller sitting in card 3 choosing a profile.
	_press(2, JOY_BUTTON_A)
	check(select.slots[2].get("picking", false), "controller 2 choosing in card 3")
	# Sam (player 1) signs out: Y, up to Sign out, A. Kit moves up to card 1;
	# the card being chosen in stays put.
	_press(0, JOY_BUTTON_Y)
	_press(0, JOY_BUTTON_DPAD_UP)
	_press(0, JOY_BUTTON_A)
	check_eq(profiles.slot_of_profile(sam), -1, "Sam signed out")
	check_eq(profiles.slot_of_profile(kit), 0, "Kit's player 1")
	check_eq(select.slots[0].get("device"), 1, "Kit's card moved to card 1")
	check_eq(select.slots[0].get("character"), kit_character, "with Kit's class")
	check(not select.slots[0]["picking"], "Kit isn't choosing anything")
	check(select.slots[1].is_empty(), "card 2 free")
	check(select.slots[2].get("picking", false), "controller 2 still choosing in card 3")
	check_eq(profiles.menu_device(), 1, "Kit's controller drives the menus")
	# Sam's controller isn't signed in now: A opens a picker.
	_press(0, JOY_BUTTON_A)
	check(select.slots[1].get("picking", false), "Sam's old controller choosing in card 2")
	# Kit's B goes back a screen (to the title, on the menu it came from):
	# readied, the first B only un-readies, and Kit stays signed in.
	Global.title_back_pages.assign(["MainMenu", "PlayMenu"])
	_press(1, JOY_BUTTON_A)
	check(select.slots[0]["ready"], "Kit ready as player 1")
	_press(1, JOY_BUTTON_B)
	check(not select.slots[0]["ready"], "player 1's first B un-readies")
	check(not Global.return_to_menu, "...and stays here")
	_press(1, JOY_BUTTON_B)
	check(profiles.is_signed_in_slot(0) and profiles.slot_of_profile(kit) == 0, "Kit still signed in")
	check(Global.return_to_menu, "player 1's B goes back to the menu")
	select.queue_free()
	ResourceLoader.load_threaded_get(Global.game_scene())
	await get_tree().process_frame
	await get_tree().process_frame
	var title := get_tree().current_scene
	check(title != null and title.has_method("_return_from_character_select"), "on the title screen")
	if title and title.has_method("_current"):
		check(title._current() == title.play_menu, "on the menu character select came from")
	check(not Global.return_to_menu, "used up")
	if title:
		title.queue_free()
	Global.title_back_pages.clear()
	Global.play_music("")  # (the title's music: silence)


func test_game_stops_for_a_disconnected_controller() -> void:
	var profiles := Global.profiles
	var sam := profiles.create_local_profile("Sam")
	profiles.sign_in(0, 3, sam)
	var player := FakePlayer.new()
	player.player_index = 0
	player.device = 3
	add_child(player)
	var prompt := ReconnectPrompt.new()
	prompt.players = [player]
	add_child(prompt)
	check(not prompt._root.visible, "nothing to say yet")
	profiles._on_joy_connection_changed(3, false)
	check(prompt._root.visible, "asks for the controller")
	check(get_tree().paused, "game paused")
	_press(3, JOY_BUTTON_A)  # (not connected: ignored)
	_press(6, JOY_BUTTON_A)  # another controller takes over
	check_eq(player.device, 6, "the player's on controller 6 now")
	check_eq(profiles.session[0]["device"], 6, "and so is the sign-in")
	check(not prompt._root.visible, "gone")
	check(not get_tree().paused, "game going again")
	get_tree().paused = false
	prompt.queue_free()
	player.queue_free()


func _press(device: int, button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event)
