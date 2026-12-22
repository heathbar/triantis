extends Control
## The Challenges page (the title screen's "Challenges" hint, a page on its
## menu strip that the camera pans to; it frees this page): every
## challenge (scripts/challenges/challenge_list.gd), by section, and which a
## signed-in player has earned (Global.challenges). Player 1 drives it, like
## the other title menus.
##
##   Up / Down    - scroll (held repeats)
##   LB / RB      - whose challenges: each signed-in player in turn
##   B            - close
## The mouse wheel scrolls and right-click closes.
##
## A row: the challenge's name and what earns it, and on the right the date
## it was earned, how far along a counter is ("23 / 50"), or nothing yet.
## A secret challenge shows "???" until it's earned. A guest's challenges
## last only the session, which the page says.

signal closed

const MenuInput := preload("res://scripts/ui/menu_input.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const StoneInsetStyle := preload("res://scripts/ui/stone_inset_style.gd")
const ProfileService := preload("res://scripts/profiles/profile_service.gd")
const ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
const ChallengeService := preload("res://scripts/challenges/challenge_service.gd")
const MENU_THEME := preload("res://data/ui/menu_theme.tres")

const ACCENT := Color(1, 0.86, 0.5)
const MUTED := Color(1, 1, 1, 0.6)
const EARNED_COLOR := Color(0.55, 1.0, 0.6)
const LOCKED_NAME := Color(0.78, 0.76, 0.72)
const MAX_ROWS := 8
const ROW_SIZE := Vector2(1900, 116)
## Rows are shallow cuts in the stone (StoneInsetStyle): the bottom of the cut
## darker, an earned one's moss green, with a faint green line round it.
const ROW_FILL := Color(0, 0, 0, 0.3)
const EARNED_FILL := Color(0.16, 0.32, 0.1, 0.42)
const EARNED_RIM := Color(0.55, 1.0, 0.6, 0.35)
## The progress bar under a big counter's count ("bar" in ChallengeList).
const BAR_SIZE := Vector2(360, 22)
const BAR_BACK := Color(0, 0, 0, 0.55)
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var menu_input := MenuInput.new()
## Signed-in slots (Global.profiles), in order, and which one is shown.
var _slots: Array = []
var _shown := 0
## Rows to show: {"section": name} headers and {"entry": challenge}.
var _lines: Array[Dictionary] = []
## Index in _lines of the first row on screen.
var _first := 0
var _heading: Label
var _tabs: HBoxContainer
var _sub: Label
var _rows: Array[Dictionary] = []
var _hint: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = MENU_THEME
	# No dim over the menu behind: the slab covers it and sits in the
	# meadow's grass like the other boards.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StonePanelStyle.make(60))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	_heading = _label(box, 120, ACCENT, true)
	_heading.text = "Challenges"
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 60)
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_tabs)
	_sub = _label(box, 40, MUTED, false)
	for i in MAX_ROWS:
		_rows.append(_make_row(box))
	_hint = ButtonPrompts.label("", MUTED, 40)
	_hint.add_theme_font_override("normal_font", UiFonts.BOLD)
	box.add_child(_hint)

	var section := ""
	for entry: Dictionary in ChallengeList.all():
		if entry["section"] != section:
			section = entry["section"]
			_lines.append({"section": section})
		_lines.append({"entry": entry})
	_slots = _signed_in_slots()
	_shown = 0
	_refresh()


func _signed_in_slots() -> Array:
	var out := []
	for slot in Global.profiles.session.size():
		if Global.profiles.is_signed_in_slot(slot):
			out.append(slot)
	return out


func _process(delta: float) -> void:
	for press in menu_input.held_repeats(delta):
		if press["device"] == Global.profiles.menu_device():
			_press(press["intent"])


func _input(event: InputEvent) -> void:
	var device := ProfileService.device_of(event)
	if device == ProfileService.MOUSE:
		if event is InputEventMouseButton and event.pressed:
			match event.button_index:
				MOUSE_BUTTON_RIGHT:
					get_viewport().set_input_as_handled()
					_press("back")
				MOUSE_BUTTON_WHEEL_UP:
					get_viewport().set_input_as_handled()
					_scroll(-1)
				MOUSE_BUTTON_WHEEL_DOWN:
					get_viewport().set_input_as_handled()
					_scroll(1)
		return
	if device == ProfileService.NO_DEVICE:
		get_viewport().set_input_as_handled()  # (no focus wandering behind)
		return
	if device != Global.profiles.menu_device():
		return
	get_viewport().set_input_as_handled()
	var press := menu_input.read(event)
	if not press.is_empty():
		_press(press["intent"])


func _press(intent: String) -> void:
	match intent:
		"up":
			_scroll(-1)
		"down":
			_scroll(1)
		"prev_tab", "left":
			_switch(-1)
		"next_tab", "right":
			_switch(1)
		"back":
			# The title screen pans back off this page, then frees it: no
			# more input meanwhile.
			set_process(false)
			set_process_input(false)
			closed.emit()


func _scroll(by: int) -> void:
	var last := maxi(_lines.size() - MAX_ROWS, 0)
	_first = clampi(_first + by, 0, last)
	_refresh()


func _switch(by: int) -> void:
	if _slots.size() > 1:
		_shown = posmod(_shown + by, _slots.size())
		_refresh()


## Who's shown: a ChallengeService "who" for their slot.
func _who() -> Dictionary:
	if _slots.is_empty():
		return {"profile": "", "key": "", "name": "", "color": Color.WHITE}
	return Global.challenges.who_for_slot(int(_slots[_shown]))


func _refresh() -> void:
	var who := _who()
	var profile := str(who["profile"])
	var guest := profile == "" or not Global.profiles.has_profile(profile)
	# Whose page it is: every signed-in player's name, the shown one bright.
	for child in _tabs.get_children():
		child.queue_free()
	for i in _slots.size():
		var tab_who: Dictionary = Global.challenges.who_for_slot(int(_slots[i]))
		var tab := _label(_tabs, 60 if i == _shown else 44, tab_who["color"], i == _shown)
		tab.text = str(tab_who["name"])
		tab.modulate.a = 1.0 if i == _shown else 0.55
	var total := 0
	var have := 0
	for entry: Dictionary in ChallengeList.all():
		total += 1
		if Global.challenges.has_earned(who, entry["id"]):
			have += 1
	_sub.text = "%d of %d earned" % [have, total]
	if guest:
		_sub.text += "   (a guest's last until the game closes: sign in with a profile to keep them)"
	var earned_dates := Global.challenges.earned_by(profile)
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var index := _first + i
		row["panel"].visible = index < _lines.size()
		if index >= _lines.size():
			continue
		var line: Dictionary = _lines[index]
		if line.has("section"):
			_show_section(row, line["section"])
		else:
			_show_entry(row, line["entry"], who, earned_dates)
	var hint := "{UP}{DOWN} scroll     {B} back"
	if _slots.size() > 1:
		hint = "{UP}{DOWN} scroll     {LB}{RB} player     {B} back"
	ButtonPrompts.set_text(_hint, hint)


func _show_section(row: Dictionary, section: String) -> void:
	var style: StoneInsetStyle = row["style"]
	style.carved = false
	row["name"].text = section.to_upper()
	row["name"].add_theme_color_override("font_color", ACCENT)
	row["text"].text = ""
	row["text"].visible = false
	row["status"].text = ""
	row["bar"].visible = false


func _show_entry(row: Dictionary, entry: Dictionary, who: Dictionary, dates: Dictionary) -> void:
	var id: String = entry["id"]
	var earned := Global.challenges.has_earned(who, id)
	var secret := bool(entry.get("secret", false)) and not earned
	var style: StoneInsetStyle = row["style"]
	style.carved = true
	style.fill = EARNED_FILL if earned else ROW_FILL
	style.rim_color = EARNED_RIM if earned else Color(1, 1, 1, 0)
	var name_color := LOCKED_NAME
	if earned:
		name_color = ChallengeService.class_color(entry["class"]).lightened(0.2) \
			if entry.has("class") else Color.WHITE
	row["name"].text = "???" if secret else str(entry["name"])
	row["name"].add_theme_color_override("font_color", name_color)
	row["text"].visible = true
	row["text"].text = "A secret challenge. Keep playing!" if secret else str(entry["text"])
	var status := ""
	var bar: ProgressBar = row["bar"]
	bar.visible = false
	if earned:
		status = _date_text(int(dates.get(id, 0))) if dates.has(id) else "Earned"
		row["status"].add_theme_color_override("font_color", EARNED_COLOR)
	elif entry.has("goal"):
		var per := maxi(int(entry.get("per", 1)), 1)
		var got := Global.challenges.progress(who, id)
		@warning_ignore("integer_division")
		status = "%s / %s" % [_thousands(got / per), _thousands(int(entry["goal"]) / per)]
		row["status"].add_theme_color_override("font_color", MUTED)
		if entry.get("bar", false):
			bar.visible = true
			bar.max_value = float(entry["goal"])
			bar.value = float(got)
	row["status"].text = status


## 12345 -> "12,345".
static func _thousands(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out


## "17 Dec 2026" for unix time `unix`.
static func _date_text(unix: int) -> String:
	if unix <= 0:
		return "Earned"
	var d := Time.get_date_dict_from_unix_time(unix)
	return "%d %s %d" % [int(d["day"]), MONTHS[int(d["month"]) - 1], int(d["year"])]


func _make_row(parent: Node) -> Dictionary:
	var style := StoneInsetStyle.make(30, 0) as StoneInsetStyle
	style.fill = ROW_FILL
	var panel := PanelContainer.new()
	panel.custom_minimum_size = ROW_SIZE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 30)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hbox)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	var name_label := _label(texts, 52, Color.WHITE, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var text_label := _label(texts, 36, MUTED, false)
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_label.custom_minimum_size.x = ROW_SIZE.x - 520
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right)
	var status := _label(right, 44, MUTED, true)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.custom_minimum_size.x = 400
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = BAR_SIZE
	bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StoneInsetStyle.make(0, 0) as StoneInsetStyle
	back.fill = BAR_BACK
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	right.add_child(bar)
	return {"panel": panel, "style": style, "name": name_label, "text": text_label,
		"status": status, "bar": bar}


func _label(parent: Node, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	if bold:
		label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
