extends CanvasLayer
## The tutorial's own bit of HUD, over the usual one (scripts/ui/health_hud.gd):
## what to do now at the top centre, with a dot for each time each player has
## to do it, "GO" with an arrow at the right edge when it's time to walk on,
## and a word of praise when everyone's done it.

const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const TutorialGame := preload("res://scripts/tutorial/tutorial_game.gd")
const Lesson := preload("res://scripts/tutorial/lesson.gd")

## Fits between P1's and P2's panels.
const TEXT_WIDTH := 1040.0
const TOP := 36.0
const PANEL_BG := Color(0, 0, 0, 0.62)
const ACCENT := Color(1, 0.86, 0.5)
const DIM := Color(1, 1, 1, 0.65)
const DONE_COLOR := Color(0.45, 0.95, 0.45)
const DOWN_COLOR := Color(1.0, 0.6, 0.45)
const PRAISE := ["NICE!", "GOT IT!", "GREAT!", "WELL DONE!"]


## How far one player is: "P1" and a dot for each time they have to do it,
## filled in their colour; a tick once they're done.
class Tally extends HBoxContainer:
	const DOT := 13.0
	const GAP := 6.0
	var goal := 1
	var done := 0
	var color := Color.WHITE
	var _dots := Control.new()

	func _init(player: Node, times: int) -> void:
		goal = times
		color = player.color
		add_theme_constant_override("separation", 14)
		add_child(UiFonts.label("P%d" % (player.player_index + 1), color, 46, 8, UiFonts.BOLD))
		_dots.custom_minimum_size = Vector2(goal * (DOT * 2.0 + GAP) + 34.0, DOT * 2.0)
		_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dots.draw.connect(_draw_dots)
		add_child(_dots)

	func set_done(times: int) -> void:
		if times == done:
			return
		done = times
		_dots.queue_redraw()
		pivot_offset = size / 2.0
		var pop := create_tween()
		pop.tween_property(self, "scale", Vector2.ONE * 1.18, 0.07)
		pop.tween_property(self, "scale", Vector2.ONE, 0.16)

	func _draw_dots() -> void:
		for i in goal:
			var at := Vector2(DOT + i * (DOT * 2.0 + GAP), DOT)
			_dots.draw_circle(at, DOT, Color.BLACK)
			_dots.draw_circle(at, DOT - 4.0, color if i < done else Color(1, 1, 1, 0.22))
		if done >= goal:
			var x := goal * (DOT * 2.0 + GAP) + 2.0
			var tick := PackedVector2Array([Vector2(x, DOT), Vector2(x + 9.0, DOT + 10.0), Vector2(x + 28.0, DOT - 12.0)])
			_dots.draw_polyline(tick, Color.BLACK, 14.0)
			_dots.draw_polyline(tick, DONE_COLOR, 7.0)


var game: TutorialGame
var _lesson: Lesson
var _column: VBoxContainer
var _panel: PanelContainer
var _title: Label
var _task: RichTextLabel
var _keyboard: Label
var _tally_row: HBoxContainer
## Player -> their Tally.
var _tallies := {}
var _down: Label
var _hint: RichTextLabel
var _go: Control
var _clock := 0.0


func _ready() -> void:
	layer = 3  # over the Campaign's banners
	_column = VBoxContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override("separation", 16)
	add_child(_column)
	# (As wide as the screen: what's in it is only as wide as it has to be.)
	_column.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_column.offset_top = TOP

	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.set_corner_radius_all(16)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 14
	style.content_margin_bottom = 18
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.add_theme_stylebox_override("panel", style)
	_panel.hide()
	_column.add_child(_panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	_panel.add_child(lines)
	_title = UiFonts.label("", ACCENT, 40, 8, UiFonts.BOLD)
	lines.add_child(_title)
	_task = ButtonPrompts.label("", Color.WHITE, 50, 10)
	_task.add_theme_font_override("normal_font", UiFonts.BOLD)
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task.custom_minimum_size.x = TEXT_WIDTH
	lines.add_child(_task)
	_keyboard = UiFonts.label("", DIM, 38, 6, UiFonts.BOLD)
	lines.add_child(_keyboard)
	_tally_row = HBoxContainer.new()
	_tally_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tally_row.add_theme_constant_override("separation", 28)
	lines.add_child(_tally_row)

	_down = UiFonts.label("Knocked out! In here you get straight back up.", DOWN_COLOR, 46, 10, UiFonts.BOLD)
	_down.hide()
	_column.add_child(_down)

	_hint = ButtonPrompts.label("{MENU} Skip the lesson or leave", DIM, 40, 8)
	_hint.add_theme_font_override("normal_font", UiFonts.BOLD)
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_go = Control.new()
	_go.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_go.draw.connect(_draw_go)
	_go.hide()
	add_child(_go)
	_go.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)


func _process(delta: float) -> void:
	_clock += delta
	if _go.visible:
		_go.queue_redraw()
	# (The Campaign's bar runs along there with the tide.)
	_hint.visible = not game.tide_on


## "GO" and an arrow, on or off.
func show_go(on: bool) -> void:
	_go.visible = on


func _draw_go() -> void:
	var nudge := absf(sin(_clock * 4.0)) * 26.0
	var tip := Vector2(-70.0 + nudge, 0.0)
	var arrow := PackedVector2Array([tip, tip + Vector2(-84, -78), tip + Vector2(-84, -30),
		tip + Vector2(-170, -30), tip + Vector2(-170, 30), tip + Vector2(-84, 30), tip + Vector2(-84, 78)])
	var border := arrow.duplicate()
	border.append(arrow[0])
	_go.draw_colored_polygon(arrow, ACCENT)
	_go.draw_polyline(border, Color.BLACK, 12.0)
	var at := tip + Vector2(-400.0, 52.0)
	_go.draw_string_outline(UiFonts.BOLD, at, "GO", HORIZONTAL_ALIGNMENT_RIGHT, 210.0, 150, 28, Color.BLACK)
	_go.draw_string(UiFonts.BOLD, at, "GO", HORIZONTAL_ALIGNMENT_RIGHT, 210.0, 150, ACCENT)


## `lesson`'s task, with nobody having done any of it yet.
func show_task(lesson: Lesson) -> void:
	_lesson = lesson
	_title.text = lesson.title.to_upper()
	ButtonPrompts.set_text(_task, lesson.task)
	_keyboard.visible = lesson.keyboard != "" \
		and game.all_players.any(func(p: Node) -> bool: return p.device == Global.KEYBOARD)
	_keyboard.text = "Keyboard: %s" % lesson.keyboard
	for tally: Tally in _tallies.values():
		tally.free()  # (at once: the new ones take their room)
	_tallies.clear()
	if lesson.goal > 0:
		for player in game.all_players:
			_tallies[player] = Tally.new(player, lesson.goal)
			_tally_row.add_child(_tallies[player])
	_tally_row.visible = lesson.goal > 0
	_panel.show()


## Someone's done it once more.
func show_tally() -> void:
	for player: Node in _tallies:
		_tallies[player].set_done(_lesson.done(player))


func hide_task() -> void:
	_panel.hide()


## Everyone's done it: a word that pops up and fades.
func praise() -> void:
	var word := UiFonts.label(PRAISE[game.lesson.number % PRAISE.size()], DONE_COLOR, 200, 36)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(word)
	word.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	word.offset_top -= 460.0
	word.offset_bottom -= 460.0
	word.pivot_offset = word.size / 2.0
	word.scale = Vector2.ONE * 0.4
	var pop := word.create_tween()
	pop.tween_property(word, "scale", Vector2.ONE * 1.12, 0.12)
	pop.tween_property(word, "scale", Vector2.ONE, 0.1)
	pop.tween_interval(0.7)
	pop.tween_property(word, "modulate:a", 0.0, 0.3)
	pop.tween_callback(word.queue_free)


## Someone's knocked out (or nobody is any more).
func show_down(on: bool) -> void:
	if _down.visible != on:
		_down.visible = on
