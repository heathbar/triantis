extends "res://tests/test_case.gd"
## The pause menu's pages: stepping through MENU / STATS / MODS, and the MODS
## page showing each player's Class Mods as they are when it opens. And whose
## Reset Position it is. In Siege there's a PROGRESS page too.

const PauseMenu := preload("res://game/ui/pause_menu.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")


## Just what the STATS and MODS pages read off a player.
class StubPlayer extends Node2D:
	var player_index := 0
	var device := 0
	var color := Color.WHITE
	var class_id := "mage"
	var class_mod_picks := {}
	var gun := {"name": "Arcane Staff", "tier": 0}
	var melee := {"name": "Staff", "tier": 0}
	var equipment := {}
	var profile_id := ""
	var bot: Node = null
	var health := 6
	var max_health := 6

	func get_attribute(_id: String) -> int:
		return 0

	func display_name() -> String:
		return "P%d" % (player_index + 1)

	func gun_name() -> String:
		return gun["name"]

	func melee_name() -> String:
		return melee["name"]


func _menu(players: Array[Node], siege := false) -> PauseMenu:
	for p in players:
		add_child(p)
	var menu := PauseMenu.new()
	menu.players = players
	menu.siege = siege
	add_child(menu)
	return menu


## Every label's text under `node`.
func _texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in node.find_children("*", "Label", true, false):
		out.append((child as Label).text)
	return out


func _tab(menu: PauseMenu, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	menu._input(event)


func test_bumpers_step_through_all_three_pages() -> void:
	var menu := _menu([StubPlayer.new()] as Array[Node])
	menu.open()
	check_eq(menu._page, PauseMenu.Page.MENU, "opens on MENU")
	_tab(menu, "menu_next_tab")
	check_eq(menu._page, PauseMenu.Page.STATS, "RB: STATS")
	_tab(menu, "menu_next_tab")
	check_eq(menu._page, PauseMenu.Page.MODS, "RB again: MODS")
	check(menu._mods_page.visible and not menu._stats_page.visible, "only the MODS page shows")
	_tab(menu, "menu_next_tab")
	check_eq(menu._page, PauseMenu.Page.MENU, "RB on the last page goes round to MENU")
	_tab(menu, "menu_prev_tab")
	check_eq(menu._page, PauseMenu.Page.MODS, "LB on MENU goes round to MODS")
	menu.close()


func test_mods_page_shows_each_players_mods_when_it_opens() -> void:
	var mage := StubPlayer.new()
	mage.class_mod_picks = {"storm": 2}
	var other := StubPlayer.new()
	other.player_index = 1
	var menu := _menu([other, mage] as Array[Node])
	menu.open(PauseMenu.Page.MODS)
	var cards := menu._mods_row.get_children()
	check_eq(cards.size(), 2, "a card per player")
	var first := _texts(cards[0])
	var second := _texts(cards[1])
	check(first.has("P1") and first.has("Storm II"), "P1's card first, with its mod at its stage")
	check(first.has("GUN: ARCANE STAFF"), "and the weapon it mods")
	check(second.has("P2") and not second.has("Storm II"), "P2's card has none")
	menu.close()
	# A pick after a boss shows the next time the menu opens.
	other.class_mod_picks = {"frost": 1}
	mage.class_mod_picks = {"storm": 3}
	menu.open(PauseMenu.Page.MODS)
	cards = menu._mods_row.get_children()
	check_eq(cards.size(), 2, "the old cards are gone")
	check(_texts(cards[0]).has("Storm III"), "P1's mod at its new stage")
	check(_texts(cards[1]).has("Frost"), "P2's new mod")
	menu.close()


func test_siege_has_a_progress_page() -> void:
	SiegeProgress.reset_guests()
	var mage := StubPlayer.new()
	var tank := StubPlayer.new()
	tank.player_index = 1
	tank.class_id = "tank"
	var menu := _menu([tank, mage] as Array[Node], true)
	SiegeProgress.add_xp("", 1, "tank", SiegeProgress.xp_for_rank(2) + 10)
	menu.open()
	_tab(menu, "menu_prev_tab")
	check_eq(menu._page, PauseMenu.Page.PROGRESS, "LB on MENU goes round to PROGRESS")
	check(menu._progress_page.visible and not menu._menu_page.visible, "and only it shows")
	var cards := menu._progress_row.get_children()
	check_eq(cards.size(), 2, "a card per player")
	var first := _texts(cards[0])
	var second := _texts(cards[1])
	check(first.has("P1") and first.has("Mage") and first.has("Rank 1"), "P1's rank with their class")
	check(second.has("P2") and second.has("Tank") and second.has("10 / 80 XP to rank 3"), "P2's, and what the next takes")
	for item: Dictionary in SiegeProgress.order("tank"):
		check(second.has(item["name"]) and second.has(item["blurb"]), "%s is there" % item["name"])
	check(second.has("Rank 3") and second.has("Rank 4"), "with when the locked ones come")
	menu.close()
	SiegeProgress.add_xp("", 1, "tank", 9999)
	menu.open(PauseMenu.Page.PROGRESS)
	check(_texts(menu._progress_row.get_child(1)).has("Everything unlocked"), "up to date each time it opens")
	_tab(menu, "menu_next_tab")
	check_eq(menu._page, PauseMenu.Page.MENU, "RB goes round to MENU")
	menu.close()
	SiegeProgress.reset_guests()


## Presses Reset Position with `event`, and returns who it asked for.
func _press_reset(menu: PauseMenu, event: InputEvent) -> Array:
	var asked := []
	var note := func(player: Node) -> void: asked.append(player)
	menu.reset_asked.connect(note)
	menu.open()
	menu._input(event)
	menu._reset_button.pressed.emit()
	menu.reset_asked.disconnect(note)
	return asked


func test_reset_position_is_for_whoever_pressed_it() -> void:
	var pad := StubPlayer.new()
	pad.device = 3
	var keys := StubPlayer.new()
	keys.player_index = 1
	keys.device = Global.KEYBOARD
	var menu := _menu([pad, keys] as Array[Node])
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	a.device = 3
	check_eq(_press_reset(menu, a), [pad], "their controller's A: only them")
	check(not menu.is_open(), "and the menu closes")
	check(not get_tree().paused, "back to the game")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	check_eq(_press_reset(menu, enter), [keys], "Enter: the keyboard's player")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	check_eq(_press_reset(menu, click), [keys], "so is a click")
	# Nobody plays on it: it can only mean everyone.
	keys.device = 4
	check_eq(_press_reset(menu, click), [pad, keys], "a click with no keyboard player: everyone")
	a.device = 7
	check_eq(_press_reset(menu, a), [pad, keys], "so is a spare controller")
