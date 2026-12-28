extends CanvasLayer
## The "challenge complete" popup (scripts/challenges/challenge_service.gd
## owns it, so it shows over menus and games alike, and keeps going while the
## game is paused). A small stone tablet, one line of text, at the bottom
## centre of the screen, clear of the players' corner panels, rimmed in the
## player's class colour: "Sam earned Shish Kebab". It's gone again in a
## couple of seconds, so it doesn't hide the fight; several in a row queue up
## and come one after another. What each was for is on the summary after the
## wave or chapter (scripts/ui/wave_summary.gd's CHALLENGES tab).

const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")

const RISE_TIME := 0.2
const SHOW_TIME := 1.8
const FADE_TIME := 0.25
## How far above the bottom edge it sits, and how far below it starts.
const BOTTOM := 28.0
const RISE_FROM := 110.0
const FONT_SIZE := 40
const MARGIN := 18.0
const MARGIN_X := 34.0
const ACCENT := Color(1, 0.86, 0.5)
const MUTED := Color(1, 1, 1, 0.8)
## Two rising notes (the countdown's tone, pitched up).
const DING := preload("res://assets/misc/tone.wav")
const DING_PITCHES := [1.5, 2.0]
const DING_GAP := 0.11
const DING_VOLUME := 0.5

## Popups waiting their turn: [name, color, the challenge's name].
var _queue: Array = []
var _showing := false
var _panel: PanelContainer
var _style: StyleBox
var _who: Label
var _earned: Label
var _title: Label
var _tween: Tween


func _init() -> void:
	layer = 120  # Over the HUD, the pause menu and every screen.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var anchor := Control.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(anchor)
	_panel = PanelContainer.new()
	# A notice sliding in over anything: never sits in the grass.
	_style = StonePanelStyle.floating(MARGIN)
	_style.content_margin_left = MARGIN_X
	_style.content_margin_right = MARGIN_X
	_panel.add_theme_stylebox_override("panel", _style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.hide()
	anchor.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	_who = _label(row, Color.WHITE)
	_earned = _label(row, MUTED)
	_title = _label(row, ACCENT)


## Shows `entry` (a ChallengeList entry) as earned by `who_name` in
## `color`; queued behind any already showing.
func show_challenge(who_name: String, color: Color, entry: Dictionary) -> void:
	_queue.append([who_name, color, str(entry.get("name", ""))])
	if not _showing:
		_next()


## True while a popup is up or waiting.
func is_busy() -> bool:
	return _showing or not _queue.is_empty()


func _next() -> void:
	if _queue.is_empty():
		_showing = false
		_panel.hide()
		return
	_showing = true
	var item: Array = _queue.pop_front()
	var color: Color = item[1]
	_who.text = item[0]
	_who.visible = _who.text != ""
	_who.add_theme_color_override("font_color", color.lightened(0.15))
	_earned.text = "earned" if _who.visible else "Challenge earned:"
	_title.text = item[2]
	_style.set("rim_color", color)
	_panel.show()
	_panel.reset_size()
	_panel.modulate.a = 1.0
	_place(RISE_FROM)
	_ding()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_place, RISE_FROM, -BOTTOM, RISE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(SHOW_TIME)
	_tween.tween_property(_panel, "modulate:a", 0.0, FADE_TIME)
	_tween.tween_callback(_next)


## Puts the panel's bottom edge `y` UI units below the screen's bottom edge
## (negative: above it).
func _place(y: float) -> void:
	_panel.offset_bottom = y
	_panel.offset_top = y - _panel.get_combined_minimum_size().y
	_panel.offset_left = -_panel.get_combined_minimum_size().x / 2.0
	_panel.offset_right = _panel.get_combined_minimum_size().x / 2.0


func _ding() -> void:
	for i in DING_PITCHES.size():
		var player := AudioStreamPlayer.new()
		player.stream = DING
		player.bus = Global.SFX_BUS
		player.volume_linear = DING_VOLUME
		player.pitch_scale = DING_PITCHES[i]
		player.finished.connect(player.queue_free)
		add_child(player)
		if i == 0:
			player.play()
		else:
			get_tree().create_timer(DING_GAP * i, true, false, true).timeout.connect(player.play)


func _label(parent: Node, color: Color) -> Label:
	var label := UiFonts.label("", color, FONT_SIZE, 8, UiFonts.BOLD)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	parent.add_child(label)
	return label
