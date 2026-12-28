extends CanvasLayer
## The card that comes up, over the stopped game, at the start of each of the
## tutorial's lessons (scripts/tutorial/lesson.gd): what it's about, with a
## little moving picture (scripts/ui/tutorial_scene.gd), what to do now, and
## a chip for each player. It closes once every one of them has pressed A
## (or Start; Enter, Space or a click for whoever's on the keyboard).
##
## While it's up nothing under it hears those players (it can be over the
## shop). open_last() is the card at the end of the tutorial.

signal closed

const TutorialScene := preload("res://scripts/ui/tutorial_scene.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const MenuInput := preload("res://scripts/ui/menu_input.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const FitToScreen := preload("res://scripts/ui/fit_to_screen.gd")

## The picture is TutorialScene.SIZE world pixels, shown this many times over
## (whole pixels, like the game's view).
const STAGE_SCALE := 5
const WIDTH := float(TutorialScene.SIZE.x * STAGE_SCALE)
const TITLE_FONT := 104
const TEXT_FONT := 50
const TASK_FONT := 58
const ACCENT := Color(1, 0.86, 0.5)
const TEXT_COLOR := Color(1, 1, 1, 0.95)
const DIM := Color(1, 1, 1, 0.62)
const READY_COLOR := Color(0.45, 0.95, 0.45)
const CHIP_BG := Color(0.08, 0.11, 0.08, 0.95)
const CHIP_GAP := 28
## Nobody can press A in the first moments: a button they were still using to
## play mustn't close it unread.
const READ_TIME := 0.8
const FADE_TIME := 0.15
## Everyone's ready: seconds before it goes, so the last tick is seen.
const LINGER := 0.3

var _players: Array[Node] = []
## Player -> {"style": StyleBoxFlat, "prompt": RichTextLabel}.
var _chips := {}
var _ready_players := {}
var _menu_input := MenuInput.new()
var _age := 0.0
var _closing := false
var _root: Control
var _box: VBoxContainer


func _init() -> void:
	layer = 60  # Over the shop, under the pause menu and the reconnect prompt.
	process_mode = Node.PROCESS_MODE_ALWAYS


## `lesson`'s card, of `total`, for `players`.
func open(lesson: Node, total: int, players: Array[Node]) -> void:
	_build(players)
	_heading("LESSON %d / %d" % [lesson.number + 1, total], lesson.title)
	if lesson.picture != "":
		_picture(lesson.picture)
	_text(lesson.text)
	_task(lesson.task)
	if lesson.keyboard != "" and players.any(func(p: Node) -> bool: return p.device == Global.KEYBOARD):
		var keys := UiFonts.label("Keyboard: %s" % lesson.keyboard, DIM, 42, 0, UiFonts.BOLD)
		_box.add_child(keys)
	_add_chips(lesson.note_for)


## The last card: that was all of it.
func open_last(players: Array[Node]) -> void:
	_build(players)
	_heading("TUTORIAL COMPLETE", "You're Ready!")
	_picture("cheer")
	_text(["Pick your class with {LB}{RB} and your skin with {LT}{RT} on character select.",
		"Your class's gun and melee weapon stay with you all run: the shop upgrades them but never swaps them. Equipment and stats can change, so buy what covers your weak spots."])
	_add_chips(Callable())


# --- Building it ----------------------------------------------------------------------

func _build(players: Array[Node]) -> void:
	_players = players.duplicate()
	_players.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StonePanelStyle.floating(56))
	center.add_child(panel)
	panel.minimum_size_changed.connect(FitToScreen.fit.bind(center))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 24)
	panel.add_child(_box)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, FADE_TIME)


func _heading(small: String, title: String) -> void:
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -8)
	lines.add_child(UiFonts.label(small, DIM, 42, 0, UiFonts.BOLD))
	lines.add_child(UiFonts.label(title, ACCENT, TITLE_FONT, 0))
	_box.add_child(lines)


## The moving picture, in a dark frame.
func _picture(kind: String) -> void:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.05, 0.85)
	style.set_border_width_all(6)
	style.border_color = Color(0.1, 0.08, 0.05)
	style.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", style)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(frame)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = STAGE_SCALE
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.custom_minimum_size = Vector2(TutorialScene.SIZE * STAGE_SCALE)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.size = TutorialScene.SIZE
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.snap_2d_transforms_to_pixel = true
	viewport.snap_2d_vertices_to_pixel = true
	container.add_child(viewport)
	var scene := TutorialScene.new()
	scene.kind = kind
	scene.cast = _players.map(func(p: Node) -> Array: return [p.class_id, p.skin])
	viewport.add_child(scene)
	frame.add_child(container)


func _text(lines: Array) -> void:
	var paragraphs := lines.map(func(line: String) -> String:
		return ButtonPrompts.bbcode(line, TEXT_FONT, TEXT_COLOR))
	_box.add_child(_rich("\n".join(paragraphs), TEXT_FONT, TEXT_COLOR))


func _task(task: String) -> void:
	_box.add_child(_rich(ButtonPrompts.bbcode("Now you: " + task, TASK_FONT, ACCENT), TASK_FONT, ACCENT))


## Centred, wrapped text as wide as the picture.
func _rich(bbcode: String, font_size: int, color: Color) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.scroll_active = false
	rich.fit_content = true
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.custom_minimum_size.x = WIDTH
	rich.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rich.add_theme_font_size_override("normal_font_size", font_size)
	rich.add_theme_font_override("normal_font", UiFonts.BOLD)
	rich.add_theme_color_override("default_color", color)
	rich.add_theme_constant_override("line_separation", 6)
	rich.text = bbcode
	return rich


## A chip each, in their colour: who they are, `note` (called with the player)
## if there's anything to tell them, and whether they're ready.
func _add_chips(note: Callable) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", CHIP_GAP)
	_box.add_child(row)
	var width := minf((WIDTH - CHIP_GAP * (_players.size() - 1)) / _players.size(), 860.0)
	for player in _players:
		var style := StyleBoxFlat.new()
		style.bg_color = CHIP_BG
		style.set_border_width_all(6)
		style.border_color = (player.color as Color).darkened(0.35)
		style.set_corner_radius_all(20)
		style.content_margin_left = 24
		style.content_margin_right = 24
		style.content_margin_top = 14
		style.content_margin_bottom = 14
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", style)
		chip.custom_minimum_size.x = width
		row.add_child(chip)
		var lines := VBoxContainer.new()
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.add_theme_constant_override("separation", 4)
		chip.add_child(lines)
		var called := UiFonts.label(player.display_name(), player.color, 52, 8, UiFonts.BOLD)
		called.clip_text = true
		called.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lines.add_child(called)
		var words: String = note.call(player) if note.is_valid() else ""
		if words != "":
			var label := UiFonts.label(words, TEXT_COLOR, 38, 0, UiFonts.BOLD)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = width - 48.0
			lines.add_child(label)
		var prompt := ButtonPrompts.label("Ready?  (Enter)" if player.device == Global.KEYBOARD
			else "{A} Ready?", TEXT_COLOR, 46, 6)
		prompt.add_theme_font_override("normal_font", UiFonts.BOLD)
		ButtonPrompts.keep_icon_height(prompt)
		prompt.modulate.a = 0.0  # (not until READ_TIME is up)
		lines.add_child(prompt)
		_chips[player] = {"style": style, "prompt": prompt}


# --- Reading it -----------------------------------------------------------------------

func _process(delta: float) -> void:
	var waiting := _age < READ_TIME
	_age += delta
	if waiting and _age >= READ_TIME:
		for player: Node in _chips:
			_chips[player]["prompt"].modulate.a = 1.0
	# (A stand-in with no controller, when testing with NPCs, is always ready.)
	if _age >= READ_TIME and not _closing:
		for player in _players:
			if not is_instance_valid(player) or player.bot != null:
				_set_ready(player)


## A press from one of its players is theirs alone; the rest of the input
## carries on (another controller taking over a lost one's player:
## reconnect_prompt.gd).
func _input(event: InputEvent) -> void:
	var device := -3
	if event is InputEventKey or event is InputEventMouseButton:
		device = Global.KEYBOARD
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		device = event.device
	var who: Node = null
	for player in _players:
		if is_instance_valid(player) and player.bot == null and player.device == device:
			who = player
	if who == null:
		return
	get_viewport().set_input_as_handled()
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT
	if (clicked or _menu_input.read(event).get("intent", "") in ["accept", "start"]) and _age >= READ_TIME:
		_set_ready(who)


func _set_ready(player: Variant) -> void:
	if _closing or _ready_players.has(player):
		return
	_ready_players[player] = true
	if _chips.has(player):
		var chip: Dictionary = _chips[player]
		ButtonPrompts.set_text(chip["prompt"], "Ready!")
		chip["prompt"].add_theme_color_override("default_color", READY_COLOR)
		chip["style"].border_color = player.color
	if _ready_players.size() < _players.size():
		return
	_closing = true
	var out := create_tween()
	out.tween_interval(LINGER)
	out.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	out.tween_callback(func() -> void:
		closed.emit()
		queue_free())
