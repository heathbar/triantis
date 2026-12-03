extends CanvasLayer
## Squads game: "3, 2, 1" big in the middle of the screen once every squad is
## ready, so nobody's caught out when the wave (or Campaign chapter) starts
## for everyone at once (GameBase._squads_countdown). It runs while the game
## is paused, over the frozen world, and frees itself after `finished`.
## A tone (TONE) sounds as each number comes up.

signal finished

const SECONDS := 3
const NUMBER_SIZE := 360
const NUMBER_OUTLINE := 40
const NUMBER_COLOR := Color(1.0, 0.85, 0.3)
const TITLE := "ALL SQUADS READY"
const TITLE_SIZE := 72
const TITLE_OUTLINE := 14
## Each number pops in this big and settles to its size over POP seconds,
## then fades over the last FADE of its second.
const POP_SCALE := 1.6
const POP := 0.25
const FADE := 0.25
const TONE := preload("res://assets/misc/tone.ogg")
const TONE_VOLUME := 1.0

var _number: Label
var _left := float(SECONDS)
## The number on screen (a tone sounds each time it changes).
var _shown := 0


func _init() -> void:
	layer = 45  # Over the world and HUD (the campfire is gone by now), under menus.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(_label(TITLE, Color.WHITE, TITLE_SIZE, TITLE_OUTLINE))
	_number = _label(str(SECONDS), NUMBER_COLOR, NUMBER_SIZE, NUMBER_OUTLINE)
	box.add_child(_number)
	_show()


func _label(text: String, color: Color, size: int, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", outline)
	return label


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		finished.emit()
		queue_free()
		return
	_show()


func _show() -> void:
	var n := ceili(_left)
	if n != _shown:
		_shown = n
		Global.play_sfx(TONE, TONE_VOLUME, true)
	_number.text = str(n)
	var into := float(n) - _left  # 0 -> 1 through this number's second
	var pop := clampf(into / POP, 0.0, 1.0)
	_number.pivot_offset = _number.size / 2.0
	_number.scale = Vector2.ONE * lerpf(POP_SCALE, 1.0, 1.0 - pow(1.0 - pop, 3.0))
	_number.modulate.a = clampf((1.0 - into) / FADE, 0.0, 1.0)
