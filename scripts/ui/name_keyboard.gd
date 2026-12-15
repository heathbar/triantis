extends VBoxContainer
## An on-screen keyboard for typing a name with a controller (the local
## profile creator and rename; it used to be character select's name entry).
## The name being typed sits above the keys, with a line for notes ("There's
## already a Sam") under it.
##
## Its owner passes it the player's presses (MenuInput intents) with press():
##   D-pad / stick - move, A - type the key, X - delete, B - delete (B with
##   nothing typed cancels), Y / Start - done.
## The keyboard player can just type (type_key(): Backspace deletes, Enter is
## done, Escape cancels) or click the keys (click()).
## `finished` says how it ended; on done the owner checks `text` and either
## takes it or calls set_note() and leaves the keyboard open.

signal finished(confirmed: bool)

## The keys, KEY_COLUMNS a row. Single characters type themselves; the rest
## are the special keys in KEY_TEXT.
const KEYS := [
	"A", "B", "C", "D", "E", "F", "G", "H",
	"I", "J", "K", "L", "M", "N", "O", "P",
	"Q", "R", "S", "T", "U", "V", "W", "X",
	"Y", "Z", "0", "1", "2", "3", "4", "5",
	"6", "7", "8", "9", "space", "case", "del", "done",
]
const KEY_COLUMNS := 8
const KEY_TEXT := {"space": "Spc", "case": "abc", "del": "Del", "done": "OK"}
const KEY_COLOR := Color(0.2, 0.21, 0.21)
const BORDER_IDLE := Color(0.08, 0.09, 0.09)
const KEY_SIZE := Vector2(62, 54)
const NOTE_COLOR := Color(1, 0.45, 0.4)
## Besides letters and digits, what the keyboard player may type.
const EXTRA_CHARS := " -_.'!"

var text := ""
var max_length := 12
## The highlighted key's colour, and the name line's.
var accent := Color(1, 0.86, 0.5)

var _key := 0
var _upper := true
var _line: Label
var _note: Label
var _keys: Array[Dictionary] = []


func _init() -> void:
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_line = _label(44)
	_note = _label(30)
	_note.add_theme_color_override("font_color", NOTE_COLOR)
	var grid := GridContainer.new()
	grid.columns = KEY_COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
	for key: String in KEYS:
		var style := StyleBoxFlat.new()
		style.bg_color = KEY_COLOR
		style.set_border_width_all(4)
		style.set_corner_radius_all(8)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = KEY_SIZE
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", style)
		grid.add_child(panel)
		var label := Label.new()
		label.text = KEY_TEXT.get(key, key)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UiFonts.apply(label, 30)
		label.add_theme_font_override("font", UiFonts.BOLD)
		label.add_theme_constant_override("outline_size", 6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
		_keys.append({"panel": panel, "style": style, "label": label})


## Starts typing, from `start`.
func open(start := "") -> void:
	text = start.left(max_length)
	_key = 0
	_upper = _wants_capital(text)
	_note.text = ""
	_refresh()


## Shows `note` under the name (until the next key).
func set_note(note: String) -> void:
	_note.text = note


## A MenuInput intent from the player typing.
func press(intent: String) -> void:
	var rows := ceili(float(KEYS.size()) / KEY_COLUMNS)
	var col := _key % KEY_COLUMNS
	var row := floori(float(_key) / KEY_COLUMNS)
	match intent:
		"left", "right":
			col = posmod(col + (-1 if intent == "left" else 1), KEY_COLUMNS)
		"up", "down":
			row = posmod(row + (-1 if intent == "up" else 1), rows)
		"accept":
			_press_key(KEYS[_key])
			return
		"back":
			if text == "":
				finished.emit(false)
				return
			_press_key("del")
			return
		"bank":
			_press_key("del")
			return
		"reroll", "start":
			_press_key("done")
			return
		_:
			return
	_key = row * KEY_COLUMNS + col
	_refresh()


## A key on the real keyboard (the keyboard player typing).
func type_key(event: InputEventKey) -> void:
	if not event.pressed:
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				_press_key("done")
			return
		KEY_ESCAPE:
			if not event.echo:
				finished.emit(false)
			return
		KEY_BACKSPACE:
			_press_key("del")
			return
	var c := char(event.unicode) if event.unicode > 0 else ""
	if c == "" or not (c.is_valid_identifier() or c.is_valid_int() or c in EXTRA_CHARS):
		return
	_type(c)


## A click at `point` (global): types the key there. False if it missed.
func click(point: Vector2) -> bool:
	for k in _keys.size():
		if _keys[k]["panel"].get_global_rect().has_point(point):
			_key = k
			_press_key(KEYS[k])
			return true
	return false


func _press_key(key: String) -> void:
	match key:
		"done":
			finished.emit(true)
			return
		"case":
			_upper = not _upper
		"del":
			text = text.left(-1)
			_upper = _wants_capital(text)
		"space":
			_type(" ")
			return
		_:
			_type(key if _upper else key.to_lower())
			return
	_note.text = ""
	_refresh()


func _type(c: String) -> void:
	if text.length() < max_length and not (c == " " and _wants_capital(text)):
		text += c
		_upper = _wants_capital(text)
	_note.text = ""
	_refresh()


## Capitals for the first letter of each word; lower case after.
static func _wants_capital(typed: String) -> bool:
	return typed == "" or typed.ends_with(" ")


func _refresh() -> void:
	var cursor := "_" if text.length() < max_length else ""
	_line.text = "%s%s  (%d/%d)" % [text, cursor, text.length(), max_length]
	_line.add_theme_color_override("font_color", accent)
	for k in KEYS.size():
		var key: String = KEYS[k]
		var view: Dictionary = _keys[k]
		var selected := k == _key
		view["style"].bg_color = KEY_COLOR.lerp(accent, 0.55) if selected else KEY_COLOR
		view["style"].border_color = Color.WHITE if selected else BORDER_IDLE
		if key.length() == 1 and key.is_valid_identifier():
			view["label"].text = key if _upper else key.to_lower()
		elif key == "case":
			view["label"].text = "abc" if _upper else "ABC"


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
