extends CanvasLayer
## The local high score table (scripts/high_scores.gd) for one game mode,
## shown after the end-of-run scoreboard (wave_summary.gd show_final). One row
## per entry: rank, the player's skin in their character's colour, name,
## class and points. Entries from the run just played are highlighted.
##
## Emits `continued` when a player presses A / Enter / Space / Start or
## B / Escape (only B / Escape if `back_only`), after INPUT_DELAY, then
## removes itself. Clicking the prompt also continues. Runs while paused.
##
## With `can_go_back` (from the end-of-run screen), B / Escape goes back to
## it instead: "{B} back" shows after the prompt (clickable too), and
## `continued` comes with `went_back` set. Only A / Enter / Space / Start
## go on then, and with no prompt (the screen seen again from character
## select) nothing does.

signal continued

const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const PlayerSkins := preload("res://scripts/player/player_skins.gd")
const PlayerSprite := preload("res://scripts/player/player_sprite.gd")

const INPUT_DELAY := 1.0
const TITLE_COLOR := Color(1, 0.85, 0.3)
const POINTS_COLOR := Color(1, 0.85, 0.3)
const HEADING_COLOR := Color(0.7, 0.7, 0.7)
const TEXT_COLOR := Color(0.85, 0.85, 0.85)
const NEW_COLOR := Color(0.45, 0.95, 0.45)
const ROW_FONT := 72
## Skin preview size (the art is ~25px tall, scaled up with crisp pixels).
const SKIN_SIZE := Vector2(84, 84)
const COLUMNS := ["#", "", "Player", "Class", "Points", ""]
## Fixed widths so the table doesn't change shape with its contents. The
## Player column fits a full-length name (ProfileService.MAX_NAME_LENGTH).
const COLUMN_WIDTHS := [110, 84, 600, 340, 280, 160]

## Room between the prompt and "{B} back".
const PROMPT_GAP := 96

## True: only B / Escape continues. Set before show_table().
var back_only := false
## True: B / Escape goes back (see the top). Set before show_table().
var can_go_back := false
## Set when B left the screen (can_go_back): read it on `continued`.
var went_back := false

var _prompt: HBoxContainer
var _accepting := false
## Whether A / Enter / Space / Start go on (see back_only, can_go_back).
var _accept_continues := true


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


## Shows `table` (HighScores entries, best first) under `subtitle` (the
## mode's name). Entries whose id is in `new_ids` are this run's.
func show_table(subtitle: String, table: Array, new_ids: Array, prompt: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The whole screen sits in a dark stone box (the menus' board).
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", StonePanelStyle.floating(56))
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	box.add_child(vbox)
	vbox.add_child(_label("HIGH SCORES", TITLE_COLOR, 160, 24))
	vbox.add_child(_label(subtitle, TEXT_COLOR, 64, 12))

	var grid := GridContainer.new()
	grid.columns = COLUMNS.size()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid)
	for i in COLUMNS.size():
		var heading := _label(COLUMNS[i], HEADING_COLOR, 52, 10)
		heading.custom_minimum_size.x = COLUMN_WIDTHS[i]
		if i == 2:
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(heading)

	var placed := false
	for rank in table.size():
		var entry: Dictionary = table[rank]
		var is_new: bool = entry.get("id", "") in new_ids
		placed = placed or is_new
		_add_row(grid, rank, entry, is_new)
	if table.is_empty():
		vbox.add_child(_label("No scores yet", TEXT_COLOR, 56, 10))
	elif not new_ids.is_empty() and not placed:
		vbox.add_child(_label("No new high scores this run", TEXT_COLOR, 56, 10))

	_accept_continues = prompt != "" if can_go_back else not back_only
	_prompt = HBoxContainer.new()
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("separation", PROMPT_GAP)
	_prompt.modulate.a = 0.0
	if prompt != "":
		_prompt.add_child(_clickable(ButtonPrompts.label(prompt, TEXT_COLOR, 64, 12), _continue))
	if can_go_back:
		_prompt.add_child(_clickable(ButtonPrompts.label("{B} back", TEXT_COLOR, 64, 12), _go_back))
	vbox.add_child(_prompt)

	await get_tree().create_timer(INPUT_DELAY, true).timeout
	if not is_inside_tree():
		return
	_accepting = true
	create_tween().tween_property(_prompt, "modulate:a", 1.0, 0.3)


func _add_row(grid: GridContainer, rank: int, entry: Dictionary, is_new: bool) -> void:
	var color: Color = entry.get("color", Color.WHITE)
	var rank_label := _label("%d" % (rank + 1), NEW_COLOR if is_new else TEXT_COLOR, ROW_FONT, 14)
	grid.add_child(rank_label)

	# The skin, palette-swapped to the character's colour (as in game).
	var skin_index := int(entry.get("skin", 0))
	var skin := TextureRect.new()
	skin.custom_minimum_size = SKIN_SIZE
	skin.texture = PlayerSkins.cropped_texture(skin_index)
	skin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skin.material = PlayerSprite.make_material(color)
	skin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grid.add_child(skin)

	var name_label := _label(str(entry.get("name", "?")), color, ROW_FONT, 14)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(name_label)
	var class_name_text := CharacterClasses.class_name_of(str(entry.get("class", "")))
	grid.add_child(_label(class_name_text, Color.WHITE, ROW_FONT, 14))
	grid.add_child(_label(str(int(entry.get("points", 0))), POINTS_COLOR, ROW_FONT, 14))

	var tag := _label("NEW!" if is_new else "", NEW_COLOR, 52, 10)
	grid.add_child(tag)
	if is_new:
		var pulse := tag.create_tween().set_loops()
		pulse.tween_property(tag, "modulate:a", 0.35, 0.5)
		pulse.tween_property(tag, "modulate:a", 1.0, 0.5)


func _input(event: InputEvent) -> void:
	if not _accepting:
		return
	if event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		if can_go_back:
			_go_back()
		else:
			_continue()
	elif _accept_continues and (event.is_action_pressed("ui_accept")
			or event.is_action_pressed("menu_start")):
		get_viewport().set_input_as_handled()
		_continue()


func _continue() -> void:
	if not _accepting:
		return
	_accepting = false
	continued.emit()
	queue_free()


func _go_back() -> void:
	if not _accepting:
		return
	went_back = true
	_continue()


## `label` (a prompt) calls `on_click` when left-clicked.
func _clickable(label: RichTextLabel, on_click: Callable) -> RichTextLabel:
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT:
			label.accept_event()
			on_click.call())
	return label


func _label(text: String, color: Color, font_size: int, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", outline)
	return label
