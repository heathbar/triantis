extends CanvasLayer
## Pause menu for the game scene, in three pages (four in Siege):
##   MENU  - where the game is (`location`, e.g. the act and chapter),
##           Resume, Master / Music / Effects volume (saved like the title
##           screen's settings), the title screen's Controls diagram
##           (game/ui/controls_menu.gd) and the way out.
##   STATS - every local player's stats (game/ui/player_stats.gd).
##   MODS  - every local player's Class Mods at the stage they've reached,
##           each with what it does now (as on the shop's MODS tab).
##   PROGRESS - Siege only (`siege`): every local player's rank with their
##           class and its defenses (game/siege/siege_progress_card.gd).
## The pages are padded to the same height and the tabs to the same width,
## so the tabs stay put when the page changes.
## Start (any controller) / Escape / P opens it on MENU; Select (two squares) /
## Tab opens it on STATS. Pressing the button for the page that's showing
## closes it; Start / Select on another page switches to theirs. LB / RB,
## the D-pad's left / right and Q / E step through the pages (round from
## the last to the first). While open the scene tree and the music are
## paused; this layer keeps running.
##
## In a squads game the other squads keep playing, so the menu doesn't pause
## anything: it's just a way to leave. The host's "End Game" sends every squad
## back to character select; anyone else's "Leave Game" quits to the title.
## Alone, "Quit Game" goes back to character select (the same line-up).
## "Reset Position" puts whoever pressed it back on the map, beside a teammate
## (GameBase.reset_player), if they're stuck.
## In the tutorial there's a "Skip Lesson" button too, and "Leave Tutorial"
## goes back to the title screen it was started from.
## Every way out asks for confirmation first.
##
## Styled by the menus' theme (game/ui/menu_theme.tres: wooden sign board and
## plank buttons), like the title screen and character select.

const PlayerStats := preload("res://game/ui/player_stats.gd")
const ClassMod := preload("res://game/class_mods/class_mod.gd")
const ControlsMenu := preload("res://game/ui/controls_menu.gd")
const ButtonPrompts := preload("res://game/ui/button_prompts.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeProgressCard := preload("res://game/siege/siege_progress_card.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Version := preload("res://game/core/version.gd")
const MENU_THEME := preload("res://game/ui/menu_theme.tres")
## The tabs are granite slabs like the buttons (sunlit + gold rim when open).
const SlabStyle := preload("res://game/ui/slab_style.gd")
## Heading colour on the sign boards (as title_screen.gd ACCENT).
const ACCENT := Color(1, 0.86, 0.5)
const MUTED := Color(0.75, 0.7, 0.6)
## In a squads game the world keeps running, so the stats cards are
## refreshed this often (seconds) while the menu is open.
const STATS_REFRESH := 0.25

## The tutorial's "Skip Lesson" was pressed (the menu has closed).
signal lesson_skipped
## `player` pressed "Reset Position" (the menu has closed).
signal reset_asked(player: Node)

enum Page { MENU, STATS, MODS, PROGRESS }
const PAGE_NAMES := ["MENU", "STATS", "MODS", "PROGRESS"]
## MODS and PROGRESS pages: the width every player's card gives its text (texts
## wrap in it), as wide as a card on the Class Mod picker.
const MODS_TEXT_WIDTH := 560.0
const MOD_TEXT_COLOR := Color(0.85, 0.85, 0.88)

## Set to false to block pausing (e.g. once the game is over).
var enabled := true
## Set before adding to the tree.
var squads_game := false
## Boss Test game (game/waves/boss_test.gd): quitting goes back to
## character select. Set before adding to the tree.
var boss_test := false
## The tutorial (game/tutorial/tutorial_game.gd). Set before adding to the
## tree.
var tutorial := false
## A Siege game: the only mode with ranks to show on a PROGRESS page. Set
## before adding to the tree.
var siege := false
## This game's players, for the stats cards. Set before adding to the tree.
var players: Array[Node] = []
## A line under the menu's title saying where the game is ("Act 2 - Chapter
## 3 / 5"); none when empty. Can change any time (shown on open).
var location := ""

var _root: Control
var _page := Page.MENU
var _tab_styles: Array[StyleBox] = []
var _menu_page: Control
var _stats_page: Control
var _mods_page: Control
var _progress_page: Control
## The MODS and PROGRESS pages' player cards go in here (_refresh_cards).
var _mods_row: HBoxContainer
var _progress_row: HBoxContainer
var _resume_button: Button
var _quit_button: Button
var _location_label: Label
var _tabs: Array[Control] = []
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _fullscreen_check: CheckButton
var _controls_button: Button
var _reset_button: Button
## Whose button press or click came last: a controller's device id, or
## Global.KEYBOARD.
var _pressed_on := Global.KEYBOARD
## The tabs and pages, hidden while the controls are shown.
var _column: Control
var _controls: ControlsMenu
## The "are you sure?" box for _quit_button, and what quitting does.
var _confirm: Control
var _confirm_stay: Button
var _quit_action: Callable
## [player, PlayerStats] pairs, in player order.
var _cards: Array = []
var _stats_timer := 0.0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()


## Leaving the scene with the menu open (quitting) mustn't leave the music
## paused.
func _exit_tree() -> void:
	if is_open():
		Global.set_music_paused(false)


func is_open() -> bool:
	return _root.visible


func open(page := Page.MENU) -> void:
	if not enabled or is_open():
		return
	if not squads_game:
		get_tree().paused = true
		Global.set_music_paused(true)
	_refresh_stats()
	_refresh_cards(_mods_row, _mods_card)
	if siege:
		_refresh_cards(_progress_row, _progress_card)
	_master_slider.set_value_no_signal(Global.master_volume * 100.0)
	_music_slider.set_value_no_signal(Global.music_volume * 100.0)
	_sfx_slider.set_value_no_signal(Global.sfx_volume * 100.0)
	_fullscreen_check.set_pressed_no_signal(Global.fullscreen)
	_location_label.text = location
	_location_label.visible = location != ""
	_hide_controls()
	_confirm.hide()
	_root.show()
	_match_sizes()
	_show_page(page)


func _pages() -> Array[Control]:
	var pages: Array[Control] = [_menu_page, _stats_page, _mods_page]
	if siege:
		pages.append(_progress_page)
	return pages


## Pads both pages to the taller one's height and both tabs to the wider
## one's width: the column stays the same height (so CenterContainer keeps
## the tabs in place) and the tabs don't change size when switching.
func _match_sizes() -> void:
	var pages := _pages()
	for group: Array[Control] in [pages, _tabs]:
		for c in group:
			c.custom_minimum_size = Vector2.ZERO
	var tallest := 0.0
	for c in pages:
		tallest = maxf(tallest, c.get_combined_minimum_size().y)
	for c in pages:
		c.custom_minimum_size.y = tallest
	var widest := 0.0
	for c in _tabs:
		widest = maxf(widest, c.get_combined_minimum_size().x)
	for c in _tabs:
		c.custom_minimum_size.x = widest


func close() -> void:
	if not is_open():
		return
	_hide_controls()
	_confirm.hide()
	_root.hide()
	if not squads_game:
		get_tree().paused = false
		Global.set_music_paused(false)


func _show_page(page: Page) -> void:
	_page = page
	_hide_controls()
	var pages := _pages()
	for i in pages.size():
		pages[i].visible = i == page
	for i in _tab_styles.size():
		(_tab_styles[i] as SlabStyle).look = SlabStyle.Look.HOVER if i == page else SlabStyle.Look.NORMAL
	if page == Page.MENU:
		_resume_button.grab_focus()
	else:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null:
			focus.release_focus()


func _process(delta: float) -> void:
	# In a squads game the world keeps running behind the menu.
	if not squads_game or not is_open():
		return
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = STATS_REFRESH
		_refresh_stats()


func _refresh_stats() -> void:
	for pair in _cards:
		if is_instance_valid(pair[0]):
			pair[1].show_stats(PlayerStats.snapshot(pair[0]))


## While open, everything is read here, before the buttons and sliders see it
## (so the D-pad switches pages instead of moving a slider, and Tab isn't
## focus navigation).
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action("ui_accept") or event is InputEventMouseButton:
		_pressed_on = event.device if event is InputEventJoypadButton else Global.KEYBOARD
	if _confirm.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") \
				or event.is_action_pressed("stats_menu"):
			_cancel_quit()
			get_viewport().set_input_as_handled()
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		# B / Escape backs out of the controls, else resumes.
		if _controls.visible:
			_close_controls()
		else:
			close()
	elif event.is_action_pressed("pause"):
		_press_page_button(Page.MENU)
	elif event.is_action_pressed("stats_menu"):
		_press_page_button(Page.STATS)
	elif _switch_direction(event) != 0:
		_show_page(posmod(_page + _switch_direction(event), _pages().size()) as Page)
	elif get_viewport().gui_get_focus_owner() == null and not _controls.visible \
			and _page == Page.MENU and (event.is_action_pressed("ui_accept")
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
		# Focus lost (e.g. mouse clicked the background): re-focus on nav input.
		_resume_button.grab_focus()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


## Opening the menu is left to _unhandled_input, so screens over the game
## (the shop, summaries) get Start first.
func _unhandled_input(event: InputEvent) -> void:
	# While disabled, leave input (e.g. Escape) for the game-over screen.
	if not enabled or is_open():
		return
	if event.is_action_pressed("pause"):
		open(Page.MENU)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("stats_menu") and (squads_game or not get_tree().paused):
		# Not over another paused screen (the shop has its own STATS tab).
		open(Page.STATS)
		get_viewport().set_input_as_handled()


## Start / Select while open: closes the menu if it's showing that page,
## otherwise switches to it.
func _press_page_button(page: Page) -> void:
	if _page == page and not _controls.visible:
		close()
	else:
		_show_page(page)


## -1 / 1 if `event` switches page (LB / RB, Q / E, the D-pad's left / right),
## else 0. The left stick and arrow keys still move sliders.
func _switch_direction(event: InputEvent) -> int:
	if event.is_action_pressed("menu_prev_tab"):
		return -1
	if event.is_action_pressed("menu_next_tab"):
		return 1
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_LEFT:
			return -1
		if event.button_index == JOY_BUTTON_DPAD_RIGHT:
			return 1
	return 0


func _build() -> void:
	_root = Control.new()
	_root.theme = MENU_THEME
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	# The game's version (game/core/version.gd) in the bottom-right corner.
	var version := Version.make_label()
	_root.add_child(version)
	Version.place_label(version)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 40)
	center.add_child(column)
	_column = column

	_menu_page = _build_menu_page()
	_stats_page = _build_stats_page()
	_mods_row = _cards_row()
	_mods_page = _build_cards_page(_mods_row)
	if siege:
		_progress_row = _cards_row()
		_progress_page = _build_cards_page(_progress_row)
	column.add_child(_build_tabs())
	for page in _pages():
		column.add_child(page)

	_controls = ControlsMenu.new()
	# The diagram is nearly screen-wide: the same sign board, slimmer margins.
	var controls_style: StyleBox = MENU_THEME.get_stylebox("panel", "PanelContainer").duplicate()
	controls_style.content_margin_left = 40
	controls_style.content_margin_right = 40
	controls_style.content_margin_top = 24
	controls_style.content_margin_bottom = 32
	_controls.build(controls_style, ACCENT)
	_controls.closed.connect(_close_controls)
	_root.add_child(_controls)

	_confirm = _build_confirm()
	_root.add_child(_confirm)


## LB  [MENU]  [STATS]  [MODS]  RB, and in Siege [PROGRESS] after MODS
func _build_tabs() -> Control:
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 24)
	bar.add_child(ButtonPrompts.label("{LB}", MUTED, 64))
	for i in _pages().size():
		# 21 + 72pt text + 21 = 140, the slab's full height.
		var style := SlabStyle.make(SlabStyle.Look.NORMAL, 48, 21)
		_tab_styles.append(style)
		var tab := PanelContainer.new()
		tab.add_theme_stylebox_override("panel", style)
		tab.mouse_filter = Control.MOUSE_FILTER_STOP
		tab.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed \
					and event.button_index == MOUSE_BUTTON_LEFT:
				_show_page(i as Page))
		var label := Label.new()
		label.text = PAGE_NAMES[i]
		label.add_theme_font_size_override("font_size", 72)
		SlabStyle.style_label(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_child(label)
		bar.add_child(tab)
		_tabs.append(tab)
	bar.add_child(ButtonPrompts.label("{RB}", MUTED, 64))
	return bar


func _build_menu_page() -> Control:
	# The theme's sign board.
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 32)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "MENU" if squads_game else "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(title, 128)
	title.add_theme_color_override("font_color", ACCENT)
	vbox.add_child(title)

	_location_label = Label.new()
	_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_location_label.add_theme_font_size_override("font_size", 64)
	_location_label.hide()
	vbox.add_child(_location_label)

	_resume_button = _button("Resume")
	_resume_button.pressed.connect(close)
	vbox.add_child(_resume_button)

	if tutorial:
		var skip := _button("Skip Lesson")
		skip.pressed.connect(func() -> void:
			close()
			lesson_skipped.emit())
		vbox.add_child(skip)

	if squads_game:
		var note := Label.new()
		note.text = "The game keeps running while this menu is open"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 48)
		note.modulate = Color(1, 1, 1, 0.7)
		vbox.add_child(note)

	_master_slider = _volume_row(vbox, "Master", func(v: float) -> void: Global.master_volume = v)
	_music_slider = _volume_row(vbox, "Music", func(v: float) -> void: Global.music_volume = v)
	_sfx_slider = _volume_row(vbox, "Effects", func(v: float) -> void: Global.sfx_volume = v)

	_fullscreen_check = _fullscreen_row(vbox)

	_controls_button = _button("Controls")
	_controls_button.pressed.connect(_open_controls)
	vbox.add_child(_controls_button)

	_reset_button = _button("Reset Position")
	_reset_button.pressed.connect(_ask_reset)
	vbox.add_child(_reset_button)

	var quit_text: String
	if boss_test:
		quit_text = "Back to Character Select"
		_quit_action = Global.go_to_character_select
	elif tutorial:
		quit_text = "Leave Tutorial"
		_quit_action = Global.go_to_title
	elif not squads_game:
		quit_text = "Quit Game"
		_quit_action = Global.go_to_character_select
	elif Squads.is_host():
		quit_text = "End Game for All Squads"
		_quit_action = Squads.return_to_lobby
	else:
		quit_text = "Leave Game"
		_quit_action = Global.go_to_title
	_quit_button = _button(quit_text)
	_quit_button.pressed.connect(_ask_quit)
	vbox.add_child(_quit_button)
	return panel


func _build_stats_page() -> Control:
	# The theme's stone board, like the menu page.
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 32)
	# Centred in the height it's padded to (_match_sizes).
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	vbox.add_child(row)
	for player in _ordered_players():
		var card := PlayerStats.new()
		card.font = UiFonts.BOLD  # as on the shop's STATS page
		row.add_child(card)
		_cards.append([player, card])
	vbox.add_child(ButtonPrompts.label("{B} Resume", MUTED, 56, 10))
	return panel


## This game's players in player order (P1 first).
func _ordered_players() -> Array[Node]:
	var ordered := players.duplicate()
	ordered.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	return ordered


func _cards_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	return row


## A page of a card per player in `row`, side by side like the STATS page's,
## filled in each time the menu opens (_refresh_cards: picks come after boss
## fights, ranks after waves).
func _build_cards_page(row: HBoxContainer) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 32)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	vbox.add_child(row)
	vbox.add_child(ButtonPrompts.label("{B} Resume", MUTED, 56, 10))
	return panel


## `fill` (player, a box): puts what the page says about them in their card.
func _refresh_cards(row: HBoxContainer, fill: Callable) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for player in _ordered_players():
		if is_instance_valid(player):
			var box := VBoxContainer.new()
			row.add_child(_framed(player, box))
			fill.call(player, box)


## `box` in a card in `player`'s colour like their STATS card, under their name.
func _framed(player: Node, box: VBoxContainer) -> Control:
	var style := StyleBoxFlat.new()
	style.bg_color = PlayerStats.CARD_BG
	style.set_border_width_all(6)
	style.border_color = (player.color as Color).darkened(0.3)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(28)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", style)
	card.add_child(box)
	var header := _mods_label(player.display_name(), player.color, 64, 10)
	header.custom_minimum_size.x = MODS_TEXT_WIDTH
	box.add_child(header)
	return card


## `player`'s rank with the class they're playing.
func _progress_card(player: Node, box: VBoxContainer) -> void:
	box.add_child(_mods_label(CharacterClasses.get_class_data(player.class_id)["name"], Color.WHITE, 48, 8))
	var card := SiegeProgressCard.new(MODS_TEXT_WIDTH)
	card.show_progress(player.class_id, SiegeProgress.xp_of(player.profile_id, player.player_index, player.class_id),
		player.bot == null and SiegeProgress.is_guest(player.profile_id))
	box.add_child(card)


## `player`'s Class Mods: for each, its weapon, its name and stage ("Rail II")
## and what it does now.
func _mods_card(player: Node, vbox: VBoxContainer) -> void:
	vbox.add_theme_constant_override("separation", 28)
	var mods := ClassMod.actives(player)
	if mods.is_empty():
		var why := "No Class Mods yet. They're picked after boss fights." \
			if ClassMod.has_trees(player.class_id) \
			else "No Class Mods for the %s yet." % str(player.class_id).capitalize()
		vbox.add_child(_mods_label(why, PlayerStats.MUTED, 34, 0, true))
	for a in mods:
		var mod := {"branch": a["branch"], "level": a["level"]}
		var gun: bool = a["slot"] == "gun"
		var weapon: Dictionary = player.gun if gun else player.melee
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 4)
		vbox.add_child(entry)
		entry.add_child(_mods_label("%s: %s" % ["GUN" if gun else "MELEE", str(weapon.get("name", "")).to_upper()],
			ClassMod.GUN_COLOR if gun else ClassMod.MELEE_COLOR, 30, 5))
		entry.add_child(_mods_label(ClassMod.card_title(mod), Color.WHITE, 48, 8))
		entry.add_child(_mods_label(ClassMod.card_text(mod), MOD_TEXT_COLOR, 34, 0, true))


## A bold, left-aligned label for the MODS and PROGRESS pages; `wrap` ones wrap at
## MODS_TEXT_WIDTH.
func _mods_label(text: String, color: Color, font_size: int, outline: int, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", outline)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MODS_TEXT_WIDTH
		# A wrapped label's height comes from its width, which one on a
		# hidden page never gets from its container (and the pages are
		# measured hidden: _match_sizes), so it gets it now.
		label.size.x = MODS_TEXT_WIDTH
	return label


## "Quit the game?" with Keep Playing (focused, so a stray A press is safe)
## and the quit button's own action.
func _build_confirm() -> Control:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 32)
	panel.add_child(vbox)

	var heading := Label.new()
	heading.text = _confirm_question()
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(heading, 96)
	heading.add_theme_color_override("font_color", ACCENT)
	vbox.add_child(heading)

	var note := Label.new()
	note.text = _confirm_note()
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 52)
	note.modulate = Color(1, 1, 1, 0.8)
	vbox.add_child(note)

	_confirm_stay = _button("Keep Playing")
	_confirm_stay.pressed.connect(_cancel_quit)
	vbox.add_child(_confirm_stay)
	var go := _button(_quit_button.text)
	go.pressed.connect(func() -> void: _quit_action.call())
	vbox.add_child(go)
	# Focus stays on these two: left to itself, navigation would reach the
	# menu's buttons behind the box.
	for pair in [[_confirm_stay, go], [go, _confirm_stay]]:
		var b: Button = pair[0]
		var other: NodePath = b.get_path_to(pair[1])
		var me: NodePath = b.get_path_to(b)
		b.focus_neighbor_top = other
		b.focus_neighbor_bottom = other
		b.focus_previous = other
		b.focus_next = other
		b.focus_neighbor_left = me
		b.focus_neighbor_right = me
	return overlay


func _confirm_question() -> String:
	if boss_test:
		return "Leave the Boss Test?"
	if tutorial:
		return "Leave the tutorial?"
	if squads_game and Squads.is_host():
		return "End the game for everyone?"
	if squads_game:
		return "Leave the game?"
	return "Quit the game?"


func _confirm_note() -> String:
	if squads_game and Squads.is_host():
		return "Every squad goes back to character select."
	if tutorial:
		return "Back to the title screen."
	if not squads_game:
		return "This run's progress will be lost. Back to character select."
	return "This run's progress will be lost."


func _ask_quit() -> void:
	_confirm.show()
	_confirm_stay.grab_focus()


func _cancel_quit() -> void:
	_confirm.hide()
	_quit_button.grab_focus()


## Adds a labelled 0-100% volume slider to `parent`; `set_volume` gets the
## new volume (0-1), then the setting is applied and saved.
func _volume_row(parent: Control, label_text: String, set_volume: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(800, 0)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 32)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(0, 80)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_entered.connect(func() -> void:
		if slider.is_visible_in_tree():
			slider.grab_focus())
	slider.value_changed.connect(func(value: float) -> void:
		set_volume.call(value / 100.0)
		Global.apply_settings()
		Global.save_settings())
	row.add_child(slider)
	return slider


## The Fullscreen on/off switch (same setting as the title's Settings page);
## saved as soon as it's flipped. Greyed out in the editor's Game tab.
func _fullscreen_row(parent: Control) -> CheckButton:
	var check := CheckButton.new()
	check.text = "Fullscreen"
	check.custom_minimum_size = Vector2(800, 80)
	check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	check.set_pressed_no_signal(Global.fullscreen)
	if not Global.fullscreen_supported():
		check.disabled = true
		check.text = "Fullscreen (not in editor Game tab)"
	check.mouse_entered.connect(func() -> void:
		if check.is_visible_in_tree() and not check.disabled:
			check.grab_focus())
	check.toggled.connect(func(pressed: bool) -> void:
		Global.fullscreen = pressed
		Global.apply_settings()
		Global.save_settings())
	parent.add_child(check)
	return check


## For the player who pressed it (all of them, if it was a mouse click or
## controller that's nobody's).
func _ask_reset() -> void:
	close()
	var who := players.filter(func(p: Node) -> bool: return p.device == _pressed_on)
	for player: Node in (who if not who.is_empty() else players):
		reset_asked.emit(player)


func _open_controls() -> void:
	_column.hide()
	_controls.open()


func _close_controls() -> void:
	_hide_controls()
	_controls_button.grab_focus()


func _hide_controls() -> void:
	_controls.hide()
	_column.show()


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(800, 140)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Hovering moves the focus highlight, so only one button looks selected.
	b.mouse_entered.connect(func() -> void:
		if b.is_visible_in_tree():
			b.grab_focus())
	return b
