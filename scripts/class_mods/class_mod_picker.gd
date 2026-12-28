extends CanvasLayer
## After a boss fight (arena or Campaign): every player picks one Class Mod from
## their cards (scripts/class_mods/class_mod.gd), each with their own
## controller (or the keyboard, or a click), side by side like the shop.
## Emits `all_ready` once everyone is ready, then removes itself.
##
## A / Enter (or a click) selects a card; the player can change it freely.
## READY UP under the cards (or Start) locks it in once a card is selected,
## and B / Escape un-readies. Picks are applied only when everyone is ready.
##
## A player whose class has no trees, or no Class Mods left to pick, has nothing
## to pick and counts as ready. So does one whose controller is unplugged
## (they get their first card).
##
## X (keyboard X) inspects the highlighted card: that player's column swaps to
## all three stages of the mod, stage 1 -> 2 -> 3, until B / Escape (or X
## again) goes back to the cards. Right-clicking a card inspects it too.
##
## Looks like the shop (scripts/ui/shop.gd, scripts/ui/chalk_style.gd): each
## column a slate board in a pine frame, rimmed in the player's colour, the
## cards written on it with a chalk rule under each, a chalk box round the one
## the cursor's on and a fainter one round the one that's selected.

signal all_ready

const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const MenuInput := preload("res://scripts/ui/menu_input.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
## For its READY UP button and colours, so the two screens look alike.
const Shop := preload("res://scripts/ui/shop.gd")
const ActFloor := preload("res://scripts/ui/act_floor.gd")
const ChalkStyle := preload("res://scripts/ui/chalk_style.gd")
const FitToScreen := preload("res://scripts/ui/fit_to_screen.gd")

## Every player's column is exactly this wide (all text wraps inside it), and
## every card is as tall as the tallest card on the screen, so all players'
## boxes are the same size whatever their mods say.
const COLUMN_WIDTH := 620.0
## Inside a card, round its text; and the text's width.
const CARD_MARGIN_X := 20.0
const CARD_MARGIN_Y := 16.0
const INNER_WIDTH := COLUMN_WIDTH - 2.0 * CARD_MARGIN_X
const CARD_MIN_HEIGHT := 200.0
const TEXT_COLOR := Color(0.88, 0.88, 0.9)
const MUTED := Color(0.6, 0.62, 0.6)
## The chalk box round the selected card, while the cursor's somewhere else:
## this much of the cursor's.
const SELECTED_RIM := 0.6
## The other cards, once a player's ready.
const PASSED_OVER := Color(0.45, 0.45, 0.45)
const STAGE_NAMES := ["STAGE 1", "STAGE 2", "STAGE 3"]

## [{"player", "cards", "cursor" (cards.size() = the READY UP button),
##   "selected" (-1 = none yet), "ready", "panels", "badges", "ready_button", "frame",
##   "status", "cards_box", "inspect_box", "inspecting"}]
var _seats: Array[Dictionary] = []
var _menu_input := MenuInput.new()
var _done := false


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


## Builds the screen for `players`; `rng_seed` makes the cards repeatable.
func open(players: Array[Node], rng_seed: int, title := "CLASS MODS") -> void:
	var bg := ActFloor.new()
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)  # sizes match the shop
	center.add_child(vbox)
	# The title on a plank sign.
	var sign_board := PanelContainer.new()
	sign_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign_board.add_theme_stylebox_override("panel", ChalkStyle.make(ChalkStyle.Piece.PLAQUE, 80, 18))
	var title_label := _label(title, Shop.TITLE_COLOR, 120, 20)
	title_label.add_theme_color_override("font_outline_color", Shop.TITLE_OUTLINE)
	sign_board.add_child(title_label)
	vbox.add_child(sign_board)
	vbox.add_child(_label("Pick one Class Mod each: it changes how that weapon works for the rest of the run.",
		Color(0.85, 0.85, 0.85), 44, 8))
	var columns := HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 40)
	vbox.add_child(columns)
	# Controller icons only (ButtonPrompts): no keyboard text.
	var hint := ButtonPrompts.label("{UP}{DOWN} choose      {A} select      {X} inspect      {B} back",
		Shop.MUTED, 44, 8)
	hint.add_theme_font_override("normal_font", UiFonts.BOLD)
	hint.add_theme_stylebox_override("normal", ChalkStyle.make(ChalkStyle.Piece.STRIP, 40, 14))
	hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(hint)

	var ordered := players.duplicate()
	ordered.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	for player in ordered:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed * 31 + player.player_index
		var seat := {"player": player, "cards": ClassMod.offer(player, rng), "cursor": 0,
			"selected": -1, "ready": false, "panels": [], "badges": [], "ready_button": null, "frame": null, "status": null,
			"cards_box": null, "inspect_box": null, "inspecting": false}
		_build_column(seat, columns)
		_seats.append(seat)
	for seat in _seats:
		if seat["cards"].is_empty():
			seat["ready"] = true  # nothing to pick
	_equalize_cards(center)
	_pick_for_unplugged()
	_refresh()
	_check_done.call_deferred()


## Makes every card on the screen as tall as the tallest one. Wrapped text
## only knows its height after a layout pass, so this waits a frame, with
## `content` invisible meanwhile so the uneven first layout never shows.
func _equalize_cards(content: Control) -> void:
	content.modulate.a = 0.0
	await (Engine.get_main_loop() as SceneTree).process_frame
	if not is_inside_tree():
		return
	var tallest := CARD_MIN_HEIGHT
	for seat in _seats:
		for panel: Control in seat["panels"]:
			panel.custom_minimum_size.y = 0.0
			tallest = maxf(tallest, panel.get_combined_minimum_size().y)
	for seat in _seats:
		for panel: Control in seat["panels"]:
			panel.custom_minimum_size.y = tallest
	FitToScreen.fit(content)
	content.modulate.a = 1.0


func _build_column(seat: Dictionary, parent: Control) -> void:
	var player: Node = seat["player"]
	var frame := ChalkStyle.make(ChalkStyle.Piece.PANEL, 56, 52)
	frame.content_margin_bottom = 64  # clear of the eraser on the tray
	frame.accent = Shop.chalk_tint(player.color)
	seat["frame"] = frame
	var framed := PanelContainer.new()
	framed.add_theme_stylebox_override("panel", frame)
	parent.add_child(framed)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	col.add_theme_constant_override("separation", 14)
	framed.add_child(col)
	var class_name_text: String = player.class_id.capitalize()
	col.add_child(_label("%s  %s" % [player.display_name(), class_name_text], player.color, 64, 10, true, COLUMN_WIDTH))
	if seat["cards"].is_empty():
		var why := "No Class Mods left to pick." if ClassMod.has_trees(player.class_id) \
			else "No Class Mods for the %s yet." % class_name_text
		col.add_child(_label(why, MUTED, 44, 6, true, COLUMN_WIDTH))
		return
	var cards_box := VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 20)
	col.add_child(cards_box)
	seat["cards_box"] = cards_box
	var inspect_box := VBoxContainer.new()
	inspect_box.add_theme_constant_override("separation", 4)
	inspect_box.visible = false
	col.add_child(inspect_box)
	seat["inspect_box"] = inspect_box
	for i in seat["cards"].size():
		var card: Dictionary = seat["cards"][i]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(COLUMN_WIDTH, CARD_MIN_HEIGHT)
		panel.add_theme_stylebox_override("panel", _card_style())
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		panel.add_child(inner)
		var gun: bool = card["slot"] == "gun"
		var weapon: Dictionary = player.gun if gun else player.melee
		var kind := "%s: %s" % ["GUN" if gun else "MELEE", str(weapon.get("name", "")).to_upper()]
		inner.add_child(_label(kind, ClassMod.GUN_COLOR if gun else ClassMod.MELEE_COLOR, 36, 6, false, INNER_WIDTH))
		inner.add_child(_label(ClassMod.card_title(card), Color.WHITE, 48, 8, false, INNER_WIDTH))
		var text := _label(ClassMod.card_text(card), TEXT_COLOR, 34, 0, false, INNER_WIDTH)
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL  # pushes the badge to the bottom
		inner.add_child(text)
		# Always laid out (hidden by alpha), so selecting doesn't change the card's height.
		var badge := _label("SELECTED", Shop.chalk_tint(player.color), 36, 6, false, INNER_WIDTH)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		inner.add_child(badge)
		seat["badges"].append(badge)
		panel.gui_input.connect(_on_card_mouse.bind(seat, i))
		cards_box.add_child(panel)
		seat["panels"].append(panel)
	var ready_parts := Shop.make_ready_row()
	var ready_button: PanelContainer = ready_parts[0]
	ready_button.gui_input.connect(_on_ready_mouse.bind(seat))
	cards_box.add_child(ready_button)
	seat["ready_button"] = ready_button
	# Shown only while inspecting (nothing under READY UP).
	var status := ButtonPrompts.label("{B} back to the cards", MUTED, 40, 6)
	status.add_theme_font_override("normal_font", UiFonts.BOLD)
	status.visible = false
	col.add_child(status)
	seat["status"] = status


func _input(event: InputEvent) -> void:
	if _done:
		return
	var press := _menu_input.read(event)
	if press.is_empty():
		return
	for seat in _seats:
		if seat["player"].device == press["device"]:
			get_viewport().set_input_as_handled()
			_handle(seat, press["intent"])
			return


## Up / down held: the cursor keeps moving (MenuInput).
func _process(delta: float) -> void:
	if _done:
		return
	for press in _menu_input.held_repeats(delta):
		for seat in _seats:
			if seat["player"].device == press["device"]:
				_handle(seat, press["intent"])
				break


func _handle(seat: Dictionary, intent: String) -> void:
	if seat["cards"].is_empty():
		return  # Nothing to pick.
	if seat["ready"]:
		if intent == "back":
			seat["ready"] = false
			_refresh()
		return
	if seat["inspecting"]:
		if intent in ["back", "bank"]:
			_set_inspecting(seat, false)
		return
	var n: int = seat["cards"].size() + 1  # the cards, then READY UP
	match intent:
		"up", "left":
			seat["cursor"] = posmod(seat["cursor"] - 1, n)
		"down", "right":
			seat["cursor"] = posmod(seat["cursor"] + 1, n)
		"accept":
			if _on_ready_button(seat):
				_ready_up(seat)
			else:
				_select(seat, seat["cursor"])
		"start":
			_ready_up(seat)
		"bank":
			if not _on_ready_button(seat):
				_set_inspecting(seat, true)
	_refresh()


func _on_ready_button(seat: Dictionary) -> bool:
	return seat["cursor"] >= seat["cards"].size()


## Selects card `i` (replacing any earlier choice). The cursor stays on
## the card: the player moves down to READY UP themselves.
func _select(seat: Dictionary, i: int) -> void:
	seat["selected"] = i
	seat["cursor"] = i


## Locks in the selected card, if there is one.
func _ready_up(seat: Dictionary) -> void:
	if seat["selected"] < 0:
		return
	seat["ready"] = true
	# Deferred: ready-ups made while opening (unplugged controllers) mustn't
	# finish the screen before anyone's waiting for all_ready.
	_check_done.call_deferred()


## Swaps `seat`'s column between its cards and all stages of the highlighted card's mod.
func _set_inspecting(seat: Dictionary, on: bool) -> void:
	seat["inspecting"] = on
	seat["cards_box"].visible = not on
	seat["inspect_box"].visible = on
	if on:
		_build_inspect(seat)
	_refresh()


## Fills the inspect view: the mod's three stages, top to bottom, joined by
## arrows. The stage this card offers has a chalk box round it; earlier ones
## are owned.
func _build_inspect(seat: Dictionary) -> void:
	var box: VBoxContainer = seat["inspect_box"]
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var card: Dictionary = seat["cards"][seat["cursor"]]
	var branch: Dictionary = card["branch"]
	var offered := int(card["level"])
	var gun: bool = card["slot"] == "gun"
	var accent: Color = ClassMod.GUN_COLOR if gun else ClassMod.MELEE_COLOR
	box.add_child(_label("%s  %s" % ["GUN" if gun else "MELEE", str(branch["name"]).to_upper()], accent, 44, 8, true, COLUMN_WIDTH))
	var stages: Array = branch["stages"]
	for i in stages.size():
		if i > 0:
			box.add_child(_label("▼", accent, 52, 6))
		var level := i + 1
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
		var style := _card_style()
		if level == offered:
			style.rim_color = Shop.chalk_tint(seat["player"].color)
		panel.add_theme_stylebox_override("panel", style)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 4)
		panel.add_child(inner)
		var tag := ""
		if level < offered:
			tag = "  (owned)"
		elif level == offered:
			tag = "  (this pick)"
		var head := _label("%s: %s%s" % [STAGE_NAMES[mini(i, 2)],
			ClassMod.card_title({"branch": branch, "level": level}), tag],
			Color.WHITE if level >= offered else MUTED, 44, 8, false, INNER_WIDTH)
		inner.add_child(head)
		var text := _label(str(stages[i]["text"]), TEXT_COLOR if level >= offered else MUTED, 34, 0, false,
			INNER_WIDTH)
		inner.add_child(text)
		box.add_child(panel)


func _on_card_mouse(event: InputEvent, seat: Dictionary, i: int) -> void:
	if _done or seat["ready"] or seat["inspecting"]:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_select(seat, i)
		_refresh()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		seat["cursor"] = i
		_set_inspecting(seat, true)


## Clicking READY UP readies up, or un-readies if already ready.
func _on_ready_mouse(event: InputEvent, seat: Dictionary) -> void:
	if _done or seat["inspecting"]:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		seat["cursor"] = seat["cards"].size()
		if seat["ready"]:
			seat["ready"] = false
		else:
			_ready_up(seat)
		_refresh()


## A player whose controller is unplugged can't pick: they get their first card.
func _pick_for_unplugged() -> void:
	var connected := Input.get_connected_joypads()
	for seat in _seats:
		var device: int = seat["player"].device
		if not seat["ready"] and device != Global.KEYBOARD and device not in connected:
			_select(seat, 0)
			_ready_up(seat)


func _refresh() -> void:
	for seat in _seats:
		var panels: Array = seat["panels"]
		var color: Color = seat["player"].color
		var is_ready: bool = seat["ready"]
		seat["frame"].rim_color = color if is_ready else Shop.BORDER_IDLE.lerp(color, 0.4)
		for i in panels.size():
			var chosen: bool = seat["selected"] == i
			var chalk: Color = Shop.chalk_tint(color)
			if is_ready or seat["cursor"] != i:
				chalk.a = SELECTED_RIM if chosen else 0.0
			panels[i].get_theme_stylebox("panel").rim_color = chalk
			panels[i].modulate = PASSED_OVER if is_ready and not chosen else Color.WHITE
			seat["badges"][i].modulate.a = 1.0 if chosen else 0.0
		var button: PanelContainer = seat["ready_button"]
		if button:
			Shop.style_ready_row(button, button.get_child(0) as Label,
				not is_ready and _on_ready_button(seat), is_ready, color)
		var status: Control = seat["status"]
		if status:
			status.visible = seat["inspecting"]


func _check_done() -> void:
	if _done:
		return
	for seat in _seats:
		if not seat["ready"]:
			return
	_done = true
	for seat in _seats:
		if seat["selected"] >= 0:
			ClassMod.pick(seat["player"], seat["cards"][seat["selected"]])
	all_ready.emit()
	queue_free()


## A card's style: a chalk rule under it, and (once it's given a rim_color) a
## chalk box round it.
func _card_style() -> StyleBox:
	return ChalkStyle.make(ChalkStyle.Piece.ROW, CARD_MARGIN_X, CARD_MARGIN_Y)


## `width` > 0: the label is exactly that wide and wraps its text.
func _label(text: String, color: Color, font_size: int, outline: int, center := true, width := 0.0) -> Label:
	# Bold reads better, like the shop. outline 0 keeps the theme's.
	var label := UiFonts.label(text, color, font_size, outline if outline > 0 else -1, UiFonts.BOLD)
	if not center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if width > 0.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(width, 0)
	return label
