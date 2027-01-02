extends "res://tests/kit_case.gd"

const KitList := preload("res://game/ui/kit_list.gd")
const Step := CharacterSelect.Step

var _was_lineup: Array[Dictionary]


func test_everyone_goes_at_their_own_pace() -> void:
	var select := await _select([["mage", {}], ["tank", {}]])
	_press(1, JOY_BUTTON_A)
	check_eq(select.slots[1]["step"], Step.KIT, "one goes on to the kits")
	check_eq(select.slots[0]["step"], Step.CLASS, "while the other's still choosing a class")
	check(select.views[1]["kits"].is_visible_in_tree() and select.views[0]["stats"].is_visible_in_tree(),
		"each card shows its own step")
	_press(1, JOY_BUTTON_A)
	check_eq(select.slots[1]["step"], Step.SKIN, "then the skins")
	_press(1, JOY_BUTTON_A)
	check(select.slots[1]["ready"] and not select.slots[0]["ready"], "then ready")
	for back: Array in [[Step.SKIN, "un-readied"], [Step.KIT, "back to the kits"], [Step.CLASS, "back to the class"],
			[Step.CLASS, "and nowhere after that"]]:
		_press(1, JOY_BUTTON_B)
		check(not select.slots[1]["ready"], back[1])
		check_eq(select.slots[1]["step"], back[0], back[1])
	_close(select)


func test_bumpers_and_left_right_do_the_same() -> void:
	var select := await _select([["mage", {"mage": ["cap", "kit1", "kit2"]}]])
	for buttons: Array in [[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER],
			[JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]]:
		_press(0, buttons[1])
		check(select._class_of(0) != "mage", "the next class")
		_press(0, buttons[0])
		check_eq(select._class_of(0), "mage", "and back")
		_press(0, JOY_BUTTON_A)
		_press(0, buttons[1])
		check_eq(select._kit_of(0), "fireball", "the next kit")
		_press(0, buttons[0])
		check_eq(select._kit_of(0), "", "and back")
		_press(0, JOY_BUTTON_A)
		_press(0, buttons[1])
		check_eq(select.slots[0]["skin"], 1, "the next skin")
		_press(0, buttons[0])
		check_eq(select.slots[0]["skin"], 0, "and back")
		_press(0, JOY_BUTTON_A)
		_press(0, buttons[1])
		check_eq(select.slots[0]["skin"], 0, "nothing once ready")
		for i in 3:
			_press(0, JOY_BUTTON_B)
	_close(select)


func test_only_your_own_kits() -> void:
	var select := await _select([["tank", {"mage": ["cap", "kit1"]}], ["mage", {}]])
	_press(1, JOY_BUTTON_A)
	_press(1, JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(select._kit_of(1), "", "someone else's kit isn't theirs to pick")
	check(not select.views[1]["arrows"][Step.KIT][0].visible, "so there's nothing to change")
	var row: Dictionary = select.views[1]["kits"]._rows[1]
	check(row["how_row"].visible and row["how"].text == Unlocks.how_to("mage", "kit1"), "it says how to get it")
	check(Unlocks.CAP in select._shared_unlocks()["mage"], "but a raised cap is for everyone")
	_close(select)


func test_kits_go_round_the_unlocked_ones() -> void:
	var select := await _select([["mage", {"mage": ["cap", "kit1", "kit3"]}]])
	_press(0, JOY_BUTTON_A)
	var seen := []
	for i in 3:
		_press(0, JOY_BUTTON_DPAD_DOWN)
		seen.append(select._kit_of(0))
	var kits := Kits.of_class("mage")
	check_eq(seen, [kits[0]["id"], kits[2]["id"], ""], "past the locked one, and round")
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(select.views[0]["kit"].text, "Fireball kit", "named by the skins")
	_press(0, JOY_BUTTON_B)
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	_press(0, JOY_BUTTON_LEFT_SHOULDER)
	check_eq(select._kit_of(0), "fireball", "remembered for the class")
	_close(select)


func test_a_class_is_taken_once_picked() -> void:
	var select := await _select([["mage", {}], ["mage", {}]])
	select.slots[1]["character"] = Global.character_of_class("mage")
	_press(0, JOY_BUTTON_A)
	check_eq(select.views[1]["status"].get_parsed_text(), "Taken", "the other player's told")
	_press(1, JOY_BUTTON_A)
	check_eq(select.slots[1]["step"], Step.CLASS, "and can't have it too")
	_press(1, JOY_BUTTON_RIGHT_SHOULDER)
	_press(1, JOY_BUTTON_LEFT_SHOULDER)
	check(select._class_of(1) != "mage", "nor come back to it")
	_press(0, JOY_BUTTON_B)
	_press(1, JOY_BUTTON_RIGHT_SHOULDER)
	while select._class_of(1) != "mage":
		_press(1, JOY_BUTTON_RIGHT_SHOULDER)
	_press(1, JOY_BUTTON_A)
	check_eq(select.slots[1]["step"], Step.KIT, "until the first one goes back")
	_close(select)


func test_siege_has_kits_too() -> void:
	var select := await _select([["mage", {"mage": ["cap", "kit1"]}]], Global.MODE_SIEGE)
	_press(0, JOY_BUTTON_A)
	check_eq(select.slots[0]["step"], Step.KIT, "after the class")
	check(select.views[0]["kits"].is_visible_in_tree() and select.views[0]["dots"][Step.KIT].is_visible_in_tree(),
		"with a dot of its own")
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(select._kit_of(0), "fireball", "an unlocked one can be picked")
	_press(0, JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(select._kit_of(0), "", "and no others")
	_press(0, JOY_BUTTON_X)
	check_eq(select.slots[0].get("progress", 0), 0, "{X} only turns the card on the class step")
	_close(select)


# Cards would change size as players move about otherwise.
func test_every_step_fits_the_card() -> void:
	var width := CharacterSelect.SLOT_WIDTH - CharacterSelect.CARD_MARGIN * 2.0
	for class_id: String in Kits.KITS:
		for owned: Array in [[], ["cap", "kit1"], ["cap", "kit1", "kit3"], ["cap", "kit1", "kit2", "kit3"]]:
			var list := KitList.new(width)
			add_child(list)
			list.show_kits(class_id, owned, "", Color.WHITE)
			await get_tree().process_frame
			var size := list.get_combined_minimum_size()
			check(size.x <= width, "%s %s: %d wide" % [class_id, owned, size.x])
			# Its heading's 63.
			check(size.y > 400.0 and size.y <= CharacterSelect.STEP_HEIGHT - 63.0, "%s %s: %d high" % [class_id, owned, size.y])
			list.free()
	for mode: String in [Global.MODE_BRAID, Global.MODE_SIEGE]:
		var select := await _select([["mage", {}]], mode)
		var room := CharacterSelect.SIEGE_STEP_HEIGHT if mode == Global.MODE_SIEGE else CharacterSelect.STEP_HEIGHT
		for class_id: String in Kits.KITS:
			select.slots[0]["character"] = Global.character_of_class(class_id)
			for step: Step in select._steps_of(0):
				select.slots[0]["step"] = step
				select._refresh()
				await get_tree().process_frame
				var size: Vector2 = select.views[0]["pages"][step].get_combined_minimum_size()
				check(size.x <= width and size.y <= room, "%s %s, %s: %s" % [mode, class_id, Step.find_key(step), size])
		_close(select)


func test_nobody_stands_in_the_middle_of_their_card() -> void:
	for mode: String in [Global.MODE_BRAID, Global.MODE_SIEGE]:
		var select := await _select([["mage", {}]], mode)
		await get_tree().process_frame
		for i in select.views.size():
			var nobody: Control = select.views[i]["nobody"]
			check_eq(nobody.visible, i > 0, "%s: only on the cards nobody's joined" % mode)
			var off: Vector2 = nobody.get_global_rect().get_center() - nobody.get_parent().get_global_rect().get_center()
			check(i == 0 or off.length() < 2.0, "%s card %d: %s off" % [mode, i + 1, off])
		_close(select)


func test_kit_text_matches_the_stats() -> void:
	var select := await _select([["mage", {}]])
	var view: Dictionary = select.views[0]
	var hearts: Label = view["stats"].get_child(0)
	check_eq(hearts.text, "Hearts", "the one to match")
	var labels: Array[Label] = [view["loadout"]._primary, view["loadout"]._secondary, view["loadout"]._equipment]
	for row: Dictionary in view["kits"]._rows:
		labels.append_array([row["text"], row["how"]])
	for label in labels:
		check(label.get_theme_font("font") == hearts.get_theme_font("font")
			and label.get_theme_font_size("font_size") == hearts.get_theme_font_size("font_size")
			and label.get_theme_constant("outline_size") == hearts.get_theme_constant("outline_size"), label.text)
	_close(select)


func test_locked_kits_say_how_and_all_have_a_picture() -> void:
	for class_id: String in Kits.KITS:
		for step: String in Unlocks.KIT_STEPS:
			check(Unlocks.how_to(class_id, step).length() > 10, "%s %s: how to get it" % [class_id, step])
		for kit: Dictionary in Kits.of_class(class_id):
			check(KitList.picture(class_id, kit["id"]) != null, "%s: a picture" % kit["id"])
			check(kit.has("gun") or kit.has("melee") or ResourceLoader.exists(KitList.PICTURE % kit["id"]),
				"%s: of its own" % kit["id"])


func _select(players: Array, mode := Global.MODE_BRAID) -> Node:
	Global.game_mode = mode
	_was_lineup = Global.last_lineup
	Global.last_lineup = []
	var profiles := Global.profiles
	for i in profiles.session.size():
		profiles.session[i] = {}
	for i in players.size():
		var profile := profiles.create_local_profile("Player %d" % profiles.profile_ids().size())
		profiles.set_value(profile, "last_class", players[i][0])
		profiles.set_value(profile, "unlocks", players[i][1])
		profiles.sign_in(i, i, profile)
	# The last test's screen goes.
	await get_tree().process_frame
	var select := CHARACTER_SELECT_SCENE.instantiate()
	add_child(select)
	return select


func _close(select: Node) -> void:
	select.queue_free()
	ResourceLoader.load_threaded_get(Global.game_scene())
	Global.last_lineup = _was_lineup


func _press(device: int, button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event)
