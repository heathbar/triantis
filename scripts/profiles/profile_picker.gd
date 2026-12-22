extends VBoxContainer
## One player choosing who they play as, in their own spot on screen (the
## title screen's player bar, a character select card):
##   Sign in with Xbox  - once Xbox sign-in is set up (Global.profiles.xbox)
##   <local profiles>   - this computer's, most recently used first (not ones
##                        signed in by someone else)
##   + New profile      - type a name on the on-screen keyboard
##   Play as guest      - nothing kept
##   Sign out           - only when switching (already signed in)
## Its owner passes it that player's presses (press(), MenuInput intents) and,
## for the keyboard player typing a new name, their keys (type_key()).
## Up / down choose, A takes the choice, B goes back (closing the picker,
## `finished` false). Signing in, out or switching ends it with `finished`
## true.

signal finished(changed: bool)

const NameKeyboard := preload("res://scripts/ui/name_keyboard.gd")
const StoneInsetStyle := preload("res://scripts/ui/stone_inset_style.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const ProfileService := preload("res://scripts/profiles/profile_service.gd")
const XboxProfiles := preload("res://scripts/profiles/xbox_profiles.gd")

## Rows shown at once; the list scrolls past that.
const MAX_ROWS := 6
const ROW_SIZE := Vector2(500, 66)
## Rows are shallow cuts in the stone, as on the challenges page
## (StoneInsetStyle): the cut's floor darkened by ROW_FILL.
const ROW_FILL := Color(0, 0, 0, 0.3)
const MUTED := Color(1, 1, 1, 0.6)
const NOTE_COLOR := Color(1, 0.45, 0.4)

## The player's slot (Global.profiles.session) and device.
var slot := -1
var device := Global.KEYBOARD
## The highlighted row's colour.
var accent := Color(1, 0.86, 0.5)
## Rows shown at once (at most MAX_ROWS).
var max_rows := MAX_ROWS

var _switching := false
## Waiting on Xbox sign-in.
var _busy := false
## {"text", "action": "xbox" / "profile" / "new" / "guest" / "sign_out", "id"}
var _choices: Array[Dictionary] = []
var _cursor := 0
var _first := 0
var _title: Label
var _more_up: Label
var _rows: Array[Dictionary] = []
var _more_down: Label
var _note: Label
var _keyboard: NameKeyboard
var _hint: RichTextLabel


func _init() -> void:
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_title = _label(40, Color.WHITE)
	_more_up = _label(28, MUTED)
	for i in MAX_ROWS:
		var style := StoneInsetStyle.make(0, 0) as StoneInsetStyle
		style.fill = ROW_FILL
		var panel := PanelContainer.new()
		panel.custom_minimum_size = ROW_SIZE
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		panel.add_theme_stylebox_override("panel", style)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UiFonts.apply(label, 38)
		label.add_theme_font_override("font", UiFonts.BOLD)
		label.add_theme_constant_override("outline_size", 6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
		_rows.append({"panel": panel, "style": style, "label": label})
	_more_down = _label(28, MUTED)
	_keyboard = NameKeyboard.new()
	_keyboard.max_length = ProfileService.MAX_NAME_LENGTH
	_keyboard.finished.connect(_on_keyboard_finished)
	_keyboard.hide()
	add_child(_keyboard)
	_note = _label(30, NOTE_COLOR)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = ROW_SIZE.x
	_hint = ButtonPrompts.label("", MUTED, 30)
	add_child(_hint)


## Opens for the player on `device` in `slot`. `switching`: they're signed in
## already (adds Sign out).
func open(slot_: int, device_: int, switching := false) -> void:
	slot = slot_
	device = device_
	_switching = switching
	_busy = false
	_keyboard.accent = accent
	_keyboard.hide()
	_note.text = ""
	_build_choices()
	_refresh()


## True while typing a new profile's name (the keyboard player's keys go to
## type_key then).
func is_typing() -> bool:
	return _keyboard.visible


## A MenuInput intent from this picker's player.
func press(intent: String) -> void:
	if _busy:
		return
	if _keyboard.visible:
		_keyboard.press(intent)
		return
	match intent:
		"up", "down":
			_cursor = posmod(_cursor + (-1 if intent == "up" else 1), _choices.size())
			_refresh()
		"accept", "start":
			_choose(_choices[_cursor])
		"back":
			finished.emit(false)


## A real key from the keyboard player, while typing a name.
func type_key(event: InputEventKey) -> void:
	if _keyboard.visible and not _busy:
		_keyboard.type_key(event)


## A left click at `point` (global): picks the row or key there. False if it
## missed everything.
func click(point: Vector2) -> bool:
	if _busy:
		return false
	if _keyboard.visible:
		return _keyboard.click(point)
	for i in _rows.size():
		var panel: PanelContainer = _rows[i]["panel"]
		if panel.visible and panel.get_global_rect().has_point(point):
			_cursor = _first + i
			_choose(_choices[_cursor])
			return true
	return false


func _build_choices() -> void:
	var profiles := Global.profiles
	_choices.clear()
	if profiles.xbox.is_available():
		_choices.append({"text": XboxProfiles.SIGN_IN_TEXT, "action": "xbox"})
	var first_profile := _choices.size()
	for id: String in profiles.profile_ids(ProfileService.KIND_LOCAL):
		if not profiles.is_signed_in(id):
			_choices.append({"text": profiles.profile_name(id), "action": "profile", "id": id})
	var has_profiles := _choices.size() > first_profile
	_choices.append({"text": "+ New profile", "action": "new"})
	if not (_switching and profiles.is_guest(slot)):
		_choices.append({"text": "Play as guest", "action": "guest"})
	if _switching:
		_choices.append({"text": "Sign out", "action": "sign_out"})
	# Start on Xbox when it's offered, else on the most recent profile, else
	# on New profile.
	_cursor = 0 if profiles.xbox.is_available() or has_profiles else first_profile
	_first = 0


func _choose(choice: Dictionary) -> void:
	var profiles := Global.profiles
	_note.text = ""
	match choice["action"]:
		"xbox":
			_sign_in_xbox()
		"profile":
			if profiles.sign_in(slot, device, choice["id"]):
				finished.emit(true)
			else:
				_note.text = "That profile's signed in already"
				_build_choices()
				_refresh()
		"new":
			_keyboard.open()
			_keyboard.show()
			_refresh()
		"guest":
			profiles.sign_in_guest(slot, device)
			finished.emit(true)
		"sign_out":
			profiles.sign_out(slot)
			finished.emit(true)


func _sign_in_xbox() -> void:
	_busy = true
	_note.text = "Signing in..."
	_refresh()
	var account: Dictionary = await Global.profiles.xbox.add_user(device)
	_busy = false
	_note.text = ""
	if not is_inside_tree():
		return
	if account.has("error"):
		_note.text = str(account["error"])
	elif not account.is_empty():
		if Global.profiles.sign_in_xbox(slot, device, account):
			finished.emit(true)
			return
		_note.text = "%s is signed in already" % account.get("name", "That account")
	_refresh()


func _on_keyboard_finished(confirmed: bool) -> void:
	if not confirmed:
		_keyboard.hide()
		_refresh()
		return
	var problem := Global.profiles.name_problem(_keyboard.text)
	if problem != "":
		_keyboard.set_note(problem)
		return
	var id := Global.profiles.create_local_profile(_keyboard.text)
	if id != "" and Global.profiles.sign_in(slot, device, id):
		finished.emit(true)


func _refresh() -> void:
	var typing := _keyboard.visible
	_title.text = "New profile" if typing \
		else ("Switch profile" if _switching else "Choose a profile")
	# Keep the cursor's row on screen.
	if _cursor < _first:
		_first = _cursor
	elif _cursor >= _first + max_rows:
		_first = _cursor - max_rows + 1
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var index := _first + i
		var shown := not typing and i < max_rows and index < _choices.size()
		row["panel"].visible = shown
		if not shown:
			continue
		var selected := index == _cursor
		row["label"].text = _choices[index]["text"]
		row["style"].fill = Color(accent.darkened(0.35), 0.6) if selected else ROW_FILL
		row["style"].rim_color = Color.WHITE if selected else Color(1, 1, 1, 0)
		row["panel"].modulate.a = 0.5 if _busy and not selected else 1.0
	_more_up.visible = not typing and _first > 0
	_more_up.text = "more"
	_more_down.visible = not typing and _first + max_rows < _choices.size()
	_more_down.text = "more"
	_note.visible = _note.text != ""
	var hint := "{A} choose     {B} back"
	if typing:
		hint = "{A} type   {X} delete   {Y} done   {B} back" if device != Global.KEYBOARD \
			else "Type a name     Enter done     Esc back"
	elif _busy:
		hint = " "
	ButtonPrompts.set_text(_hint, hint)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
