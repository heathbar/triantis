extends CanvasLayer

const LIFETIME := 6.0
const FADE := 0.6
const MAX_LINES := 6
const FONT_SIZE := 40
const OUTLINE := 10
const MARGIN := 40.0
## Clear of the bottom-left player panel and its augment strip.
const BOTTOM := 240.0
const TEXT_COLOR := Color(1, 1, 1)
const OUT_COLOR := Color(1.0, 0.55, 0.45)
const UP_COLOR := Color(0.55, 1.0, 0.6)
const ALERT_PATH := "res://assets/misc/alert.wav"
const ALERT_VOLUME := 0.7

var _box: VBoxContainer
var _alert: AudioStream
var _ages := {}


func _init() -> void:
	layer = 3  # Over the HUD (and the Campaign's bar), under the campfire and menus.
	process_mode = Node.PROCESS_MODE_ALWAYS  # Lines fade on while the game is paused.


func _ready() -> void:
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	_box.anchor_left = 0.0
	_box.anchor_right = 0.0
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = MARGIN
	_box.offset_right = MARGIN
	_box.offset_top = -BOTTOM
	_box.offset_bottom = -BOTTOM
	_box.grow_horizontal = Control.GROW_DIRECTION_END
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_box)
	if ResourceLoader.exists(ALERT_PATH):
		_alert = load(ALERT_PATH) as AudioStream
	Squads.mode_message.connect(_on_mode_message)


func player_down(player: Node) -> void:
	@warning_ignore("static_called_on_instance")
	var who := Global.player_label(player.player_index, player.player_name)
	_add_death(Squads.my_squad(), who, player.color)
	Squads.send_mode_message(-1, ["ko", who, player.color])


func player_up(player: Node, by: String) -> void:
	@warning_ignore("static_called_on_instance")
	var who := Global.player_label(player.player_index, player.player_name)
	_add_up(Squads.my_squad(), who, player.color, by)
	Squads.send_mode_message(-1, ["up", who, player.color, by])


func squad_out() -> void:
	_add_out(Squads.my_squad())
	Squads.send_mode_message(-1, ["out"])


func _on_mode_message(squad: int, data: Array) -> void:
	if data.is_empty() or squad == Squads.my_squad() or squad < 0 or squad >= Squads.MAX_SQUADS:
		return
	match str(data[0]):
		"ko":
			if data.size() >= 3 and data[2] is Color:
				_add_death(squad, str(data[1]), data[2])
		"out":
			_add_out(squad)
		"up":
			if data.size() >= 4 and data[2] is Color:
				_add_up(squad, str(data[1]), data[2], str(data[3]))


func _add_death(squad: int, who: String, color: Color) -> void:
	_add_line([[_squad_tag(squad), _squad_color(squad)], [who, color], ["died", TEXT_COLOR]])
	if _alert:
		Global.play_sfx(_alert, ALERT_VOLUME, true)


func _add_up(squad: int, who: String, color: Color, by: String) -> void:
	_add_line([[_squad_tag(squad), _squad_color(squad)], [who, color],
		["revived by %s" % by if by != "" else "revived", UP_COLOR]])


func _add_out(squad: int) -> void:
	_add_line([[_squad_tag(squad), _squad_color(squad)], ["squad is out!", OUT_COLOR]])


## Games sharing a Campaign lane are one squad to their players.
static func _squad_tag(squad: int) -> String:
	return Squads.team_name(Squads.team_of(squad)).to_upper()


static func _squad_color(squad: int) -> Color:
	return Squads.team_color(Squads.team_of(squad))


func _add_line(parts: Array) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 16)
	for part: Array in parts:
		var label := Label.new()
		label.text = part[0]
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_font_override("font", UiFonts.BOLD)  # Reads better over the world.
		label.add_theme_color_override("font_color", part[1])
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", OUTLINE)
		line.add_child(label)
	_box.add_child(line)
	_ages[line] = 0.0
	while _box.get_child_count() > MAX_LINES:
		_remove(_box.get_child(0))


func _remove(line: Node) -> void:
	_ages.erase(line)
	_box.remove_child(line)
	line.queue_free()


func _process(delta: float) -> void:
	for line: Control in _ages.keys():
		var age: float = _ages[line] + delta
		if age >= LIFETIME + FADE:
			_remove(line)
			continue
		_ages[line] = age
		line.modulate.a = clampf(1.0 - (age - LIFETIME) / FADE, 0.0, 1.0)
