extends CanvasLayer
## In a game, when a player's controller disconnects: everything stops and
## this asks for it back. Alone, the game pauses (as the pause menu does); in
## a Squads game the other squads play on, so it's only the message.
##
## The player stays signed in (Global.profiles) and in the game. Their
## controller coming back carries on; so does A on any controller that isn't
## anyone else's, which takes that player over (their profile, character and
## everything).
##
## GameBase adds one once the players are spawned (`players`: the game's
## players, `squads_game`).

const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const MenuInput := preload("res://scripts/ui/menu_input.gd")

## Above the pause menu and the shop.
const LAYER := 120

## Set before adding to the tree.
var players: Array[Node] = []
var squads_game := false

var menu_input := MenuInput.new()
var _root: Control
var _text: RichTextLabel
## True while this has paused the game (and should unpause it).
var _paused_it := false


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	panel.add_theme_stylebox_override("panel", StonePanelStyle.floating(70))
	center.add_child(panel)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", 56)
	_text.add_theme_font_override("normal_font", UiFonts.BOLD)
	_text.add_theme_color_override("default_color", Color(1, 0.94, 0.8))
	_text.set_meta("prompt_font_size", 56)
	panel.add_child(_text)
	_root.hide()
	Global.profiles.session_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if _paused_it and is_inside_tree():
		get_tree().paused = false


## The slots (Global.profiles) of this game's players whose controllers are
## disconnected, lowest first.
func _waiting() -> Array[int]:
	var out: Array[int] = []
	var profiles := Global.profiles
	for player in players:
		if not is_instance_valid(player) or player.bot:
			continue
		var slot: int = player.player_index
		if profiles.is_signed_in_slot(slot) and profiles.session[slot]["device"] == player.device \
				and not profiles.session[slot]["connected"]:
			out.append(slot)
	out.sort()
	return out


func _refresh() -> void:
	var waiting := _waiting()
	if waiting.is_empty():
		if _root.visible:
			_root.hide()
			if _paused_it:
				_paused_it = false
				get_tree().paused = false
				Global.set_music_paused(false)
		return
	var lines: Array[String] = []
	for slot in waiting:
		lines.append("P%d  %s:  controller disconnected" % [slot + 1, Global.profiles.player_name(slot)])
	lines.append("")
	lines.append("Reconnect it, or press {A} on another controller")
	ButtonPrompts.set_text(_text, "\n".join(lines))
	if not _root.visible:
		_root.show()
		if not squads_game and not get_tree().paused:
			_paused_it = true
			get_tree().paused = true
			Global.set_music_paused(true)


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	get_viewport().set_input_as_handled()  # nothing else while it's up
	var press := menu_input.read(event)
	if press.get("intent", "") not in ["accept", "start"]:
		return
	var device: int = press["device"]
	var waiting := _waiting()
	if waiting.is_empty():
		return
	for player in players:
		if is_instance_valid(player) and not player.bot and player.device == device:
			return  # (someone else's controller, or keyboard)
	var slot := waiting[0]
	for player in players:
		if is_instance_valid(player) and not player.bot and player.player_index == slot:
			player.device = device
	Global.profiles.reassign(slot, device)
