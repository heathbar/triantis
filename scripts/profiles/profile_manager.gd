extends Control
## Settings > Profiles on the title screen: rename or delete this computer's
## local profiles (Global.profiles). Opened over the settings page; player 1
## drives it (the title screen's player bar keeps everyone else out).
##
##   The list      - every local profile, most recently used first. A opens
##                   the chosen one's actions, B closes the page.
##   Its actions   - Rename (the on-screen keyboard, or just type on the
##                   keyboard), Delete (asks first; not while it's signed
##                   in), Back.
## Xbox profiles aren't listed: their names come from Xbox. The mouse works
## too: click a row to choose it, right-click to go back.

signal closed

const MenuInput := preload("res://scripts/ui/menu_input.gd")
const NameKeyboard := preload("res://scripts/ui/name_keyboard.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const StoneInsetStyle := preload("res://scripts/ui/stone_inset_style.gd")
const ProfileService := preload("res://scripts/profiles/profile_service.gd")
const MENU_THEME := preload("res://data/ui/menu_theme.tres")

const ACCENT := Color(1, 0.86, 0.5)
const MAX_ROWS := 8
const ROW_SIZE := Vector2(1000, 84)
## Rows are shallow cuts in the stone (StoneInsetStyle); the cursor's is
## filled with the accent and ringed in white.
const ROW_FILL := Color(0, 0, 0, 0.3)
const MUTED := Color(1, 1, 1, 0.6)
const NOTE_COLOR := Color(1, 0.45, 0.4)

enum Mode { LIST, ACTIONS, CONFIRM_DELETE, RENAME }

var menu_input := MenuInput.new()
var _mode := Mode.LIST
## The profile chosen from the list (its actions, renaming, deleting).
var _id := ""
## {"text", "action", "id"} rows for the current mode.
var _choices: Array[Dictionary] = []
var _cursor := 0
var _first := 0
## The list's cursor, for coming back to it.
var _list_cursor := 0
var _heading: Label
var _sub: Label
var _rows: Array[Dictionary] = []
var _note: Label
var _keyboard: NameKeyboard
var _hint: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = MENU_THEME
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	# Floats over the dimmed settings page (which shows round it).
	panel.add_theme_stylebox_override("panel", StonePanelStyle.floating(70))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size.x = ROW_SIZE.x + 80
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	_heading = _label(box, 120, ACCENT)
	_sub = _label(box, 40, MUTED)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in MAX_ROWS:
		var style := StoneInsetStyle.make(0, 0) as StoneInsetStyle
		style.fill = ROW_FILL
		var row := PanelContainer.new()
		row.custom_minimum_size = ROW_SIZE
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_theme_stylebox_override("panel", style)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.gui_input.connect(_on_row_mouse.bind(i))
		box.add_child(row)
		var label := _label(row, 48, Color.WHITE)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_rows.append({"panel": row, "style": style, "label": label})
	_keyboard = NameKeyboard.new()
	_keyboard.max_length = ProfileService.MAX_NAME_LENGTH
	_keyboard.accent = ACCENT
	_keyboard.finished.connect(_on_keyboard_finished)
	_keyboard.hide()
	box.add_child(_keyboard)
	_note = _label(box, 40, NOTE_COLOR)
	_hint = ButtonPrompts.label("", MUTED, 40)
	box.add_child(_hint)
	_show_list()


func _process(delta: float) -> void:
	for press in menu_input.held_repeats(delta):
		if press["device"] == Global.profiles.menu_device():
			_press(press["intent"])


func _input(event: InputEvent) -> void:
	var device := ProfileService.device_of(event)
	if device == ProfileService.MOUSE:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			_press("back")
		elif event is InputEventMouseButton and event.pressed and _mode == Mode.RENAME \
				and event.button_index == MOUSE_BUTTON_LEFT:
			if _keyboard.click(get_global_mouse_position()):
				get_viewport().set_input_as_handled()
		return
	if device == ProfileService.NO_DEVICE:
		get_viewport().set_input_as_handled()  # (no focus wandering behind)
		return
	if device != Global.profiles.menu_device():
		return
	get_viewport().set_input_as_handled()
	if _mode == Mode.RENAME and event is InputEventKey:
		_keyboard.type_key(event)
		return
	var press := menu_input.read(event)
	if not press.is_empty():
		_press(press["intent"])


func _press(intent: String) -> void:
	if _mode == Mode.RENAME:
		_keyboard.press(intent)
		return
	match intent:
		"up", "down":
			if not _choices.is_empty():
				_cursor = posmod(_cursor + (-1 if intent == "up" else 1), _choices.size())
				_refresh()
		"accept", "start":
			if not _choices.is_empty():
				_choose(_choices[_cursor])
		"back":
			_back()


func _back() -> void:
	match _mode:
		Mode.LIST:
			closed.emit()
			queue_free()
		Mode.ACTIONS:
			_show_list()
		Mode.CONFIRM_DELETE:
			_show_actions(_id)


func _choose(choice: Dictionary) -> void:
	var profiles := Global.profiles
	_note.text = ""
	match choice["action"]:
		"profile":
			_list_cursor = _cursor
			_show_actions(choice["id"])
		"rename":
			_mode = Mode.RENAME
			_keyboard.open(profiles.profile_name(_id))
			_refresh()
		"delete":
			if profiles.is_signed_in(_id):
				_note.text = "%s is signed in: sign them out first (Y on their card)." \
					% profiles.profile_name(_id)
				_refresh()
			else:
				_show_confirm()
		"confirm_delete":
			profiles.delete_profile(_id)
			_list_cursor = maxi(_list_cursor - 1, 0)
			_show_list()
		"back":
			_back()


func _on_keyboard_finished(confirmed: bool) -> void:
	if confirmed:
		var problem := Global.profiles.name_problem(_keyboard.text, _id)
		if problem != "":
			_keyboard.set_note(problem)
			return
		Global.profiles.rename_profile(_id, _keyboard.text)
	_show_actions(_id)


func _show_list() -> void:
	_mode = Mode.LIST
	_id = ""
	_choices.clear()
	var profiles := Global.profiles
	for id: String in profiles.profile_ids(ProfileService.KIND_LOCAL):
		var text := profiles.profile_name(id)
		if profiles.is_signed_in(id):
			text += "   (signed in)"
		_choices.append({"text": text, "action": "profile", "id": id})
	_cursor = clampi(_list_cursor, 0, maxi(_choices.size() - 1, 0))
	_first = 0
	_refresh()


func _show_actions(id: String) -> void:
	_mode = Mode.ACTIONS
	_id = id
	_choices = [
		{"text": "Rename", "action": "rename"},
		{"text": "Delete", "action": "delete"},
		{"text": "Back", "action": "back"},
	]
	_cursor = 0
	_first = 0
	_refresh()


func _show_confirm() -> void:
	_mode = Mode.CONFIRM_DELETE
	_choices = [
		{"text": "Keep it", "action": "back"},
		{"text": "Delete %s" % Global.profiles.profile_name(_id), "action": "confirm_delete"},
	]
	_cursor = 0
	_first = 0
	_refresh()


func _refresh() -> void:
	var profiles := Global.profiles
	var renaming := _mode == Mode.RENAME
	match _mode:
		Mode.LIST:
			_heading.text = "Profiles"
			_sub.text = "This computer's local profiles. Make one when you sign in (press A on the title screen)." \
				if _choices.is_empty() else "This computer's local profiles"
		Mode.ACTIONS:
			_heading.text = profiles.profile_name(_id)
			_sub.text = "Local profile"
		Mode.CONFIRM_DELETE:
			_heading.text = "Delete %s?" % profiles.profile_name(_id)
			_sub.text = "Everything kept for this profile goes with it. This can't be undone."
		Mode.RENAME:
			_heading.text = "Rename %s" % profiles.profile_name(_id)
			_sub.text = " "
	if _cursor < _first:
		_first = _cursor
	elif _cursor >= _first + MAX_ROWS:
		_first = _cursor - MAX_ROWS + 1
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var index := _first + i
		var shown := not renaming and index < _choices.size()
		row["panel"].visible = shown
		if not shown:
			continue
		var selected := index == _cursor
		row["label"].text = _choices[index]["text"]
		row["style"].fill = Color(ACCENT.darkened(0.35), 0.6) if selected else ROW_FILL
		row["style"].rim_color = Color.WHITE if selected else Color(1, 1, 1, 0)
	_keyboard.visible = renaming
	_note.visible = _note.text != ""
	var hint := "{A} choose     {B} back"
	if renaming:
		hint = "Type a name     Enter done     Esc back" if profiles.menu_device() == Global.KEYBOARD \
			else "{A} type     {X} delete     {Y} done     {B} back"
	elif _mode == Mode.LIST and _choices.is_empty():
		hint = "{B} back"
	ButtonPrompts.set_text(_hint, hint)


func _on_row_mouse(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and _first + i < _choices.size():
		accept_event()
		_cursor = _first + i
		_choose(_choices[_cursor])


func _label(parent: Node, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
