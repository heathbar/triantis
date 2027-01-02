extends CanvasLayer

const BpIcon := preload("res://game/siege/bp_icon.gd")
const SiegeWaveBar := preload("res://game/siege/siege_wave_bar.gd")
const UiFonts := preload("res://game/ui/ui_fonts.gd")
const ButtonPrompts := preload("res://game/ui/button_prompts.gd")
const HealthHud := preload("res://game/ui/health_hud.gd")

const MARGIN := 40
const ROW_SIZE := 52
const HINT_SIZE := 40
const READY_SIZE := 60
const HINT_COLOR := Color(0.85, 0.85, 0.85)
const NAME_SIZE := 56
const LINE_SIZE := 44
const LINE_GAP := 8.0
const LINE_ICON := 32.0
const BUTTON_ICON := 60
const PANEL_PAD := Vector2(28, 16)
const PANEL_COLOR := Color(0.05, 0.05, 0.08, 0.85)
const DENIED_COLOR := Color(1.0, 0.35, 0.3)
const ARROW_ROOM := 48.0
const ARROW := 16.0
const BUILD_COLOR := Color(0.36, 0.78, 1.0)
const HURRY_COLOR := Color(1.0, 0.35, 0.3)
const HURRY_SECONDS := 10.0
const WAVE_COLOR := Color(1.0, 0.75, 0.25)
const CLEARED_COLOR := Color(0.4, 0.95, 0.45)

var game: Node
var _box: VBoxContainer
var _rows := {}
var _repair_hint: Control
var _ready_hint: Control
var _bp := {}
var _wave_bar: Control
var _panels: Control
var _marks := RegEx.create_from_string("\\{([A-Z]+)\\}")
var _icons := {}


func _ready() -> void:
	layer = 5
	_panels = Control.new()
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panels.draw.connect(_draw_panels)
	add_child(_panels)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_bottom = -MARGIN
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_repair_hint = HBoxContainer.new()
	_repair_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_repair_hint.add_theme_constant_override("separation", 12)
	_repair_hint.hide()
	_box.add_child(_repair_hint)
	_repair_hint.add_child(_prompt("hold %s by a damaged defense to repair it. Costs" % _button_names("{X}", "E")))
	_repair_hint.add_child(BpIcon.new(26.0))
	for player in game.all_players:
		var points := HBoxContainer.new()
		points.add_theme_constant_override("separation", 10)
		points.add_child(BpIcon.new())
		_bp[player] = UiFonts.label("", BpIcon.BP_COLOR, HealthHud.FONT_SIZE, 0)
		points.add_child(_bp[player])
		game.hud.add_beside_resources(player, points)
	_wave_bar = SiegeWaveBar.new()
	game.hud.replace_wave_clock(_wave_bar)
	_ready_hint = _prompt("hold %s ready" % _button_names("{RB}", "Enter"), READY_SIZE)
	_wave_bar.add_sibling(_ready_hint)


func _label(font_size: int, color: Color) -> Label:
	return UiFonts.label("", color, font_size, 10, UiFonts.BOLD)  # Reads better over the world.


func _prompt(text: String, font_size := HINT_SIZE) -> RichTextLabel:
	var label := ButtonPrompts.label(text, HINT_COLOR, font_size, 10)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_override("normal_font", UiFonts.BOLD)
	return label


func _button_names(button: String, key: String) -> String:
	var on_keyboard: Array = game.all_players.filter(func(player: Node) -> bool: return player.device == Global.KEYBOARD)
	if on_keyboard.is_empty():
		return button
	return key if on_keyboard.size() == game.all_players.size() else "%s / %s" % [button, key]


func _process(_delta: float) -> void:
	if game == null:
		return
	var builder: Node = game.builder
	var scrolling := false
	for player in _bp:
		var bp_text := str(game.bp_of(player))
		if _bp[player].text != bp_text:
			_bp[player].text = bp_text
	if game.is_build_phase():
		_wave_bar.show_share(game.build_share_left(), HURRY_COLOR if game.build_seconds_left() <= HURRY_SECONDS else BUILD_COLOR)
	else:
		_wave_bar.show_share(game.wave_share_done(), CLEARED_COLOR if game.is_wave_cleared() else WAVE_COLOR)
	_panels.queue_redraw()
	for player in game.all_players:
		if not is_instance_valid(player):
			continue
		var building: bool = builder.is_building(player)
		var row: Label = _rows.get(player)
		if building and row == null:
			row = _label(ROW_SIZE, player.color.lightened(0.3))
			_box.add_child(row)
			_box.move_child(row, 0)
			_rows[player] = row
		elif not building and row != null:
			row.queue_free()
			_rows.erase(player)
			row = null
		if row:
			var offer: Dictionary = builder.panel(player)
			var text := "%s:  %s" % [player.display_name(), offer["blurb"]]
			if row.text != text:
				row.text = text
			scrolling = scrolling or offer["arrows"]
	_ready_hint.visible = game.is_build_phase()
	_repair_hint.visible = game.is_wave_running() and not scrolling and _any_damaged()


func _draw_panels() -> void:
	if game == null:
		return
	var to_ui: Transform2D = game.world_to_ui()
	var view: Rect2 = game.world_view_rect()
	for player in game.all_players:
		if not is_instance_valid(player):
			continue
		var panel: Dictionary = game.builder.panel(player)
		if not panel.is_empty():
			_draw_panel(panel, player.color, to_ui * panel["at"], view)


func _draw_panel(panel: Dictionary, color: Color, at: Vector2, view: Rect2) -> void:
	var lines: Array = panel["lines"]
	var size := Vector2(0, PANEL_PAD.y * 2.0 - LINE_GAP)
	for i in lines.size():
		var width := _line_width(i, lines[i][0])
		size.x = maxf(size.x, width + (ARROW_ROOM * 2.0 if i == 0 and panel["arrows"] else 0.0))
		size.y += _size(i) + LINE_GAP
	size.x += PANEL_PAD.x * 2.0
	var corner := Vector2(at.x - size.x / 2.0, at.y - size.y).clamp(view.position, view.end - size).round()
	var box := Rect2(corner, size.round())
	_panels.draw_rect(box, PANEL_COLOR)
	_panels.draw_rect(box, DENIED_COLOR if panel["denied"] else color, false, 5.0)
	var y := box.position.y + PANEL_PAD.y
	for i in lines.size():
		_draw_line(i, Vector2(roundf(box.get_center().x - _line_width(i, lines[i][0]) / 2.0), y),
			lines[i][0], lines[i][1])
		y += _size(i) + LINE_GAP
	if panel["arrows"]:
		var middle := box.position.y + PANEL_PAD.y + NAME_SIZE / 2.0
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(box.get_center().x + side * (box.size.x / 2.0 - PANEL_PAD.x), middle)
			_panels.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side, -1.0) * ARROW,
				tip + Vector2(-side, 1.0) * ARROW]), Color.WHITE)


func _pieces(text: String) -> Array:
	var pieces := []
	var from := 0
	for found in _marks.search_all(text):
		var mark := found.get_string()
		if mark != BpIcon.MARK and not ButtonPrompts.ICONS.has(found.get_string(1)):
			continue
		pieces.append(text.substr(from, found.get_start() - from))
		pieces.append(BpIcon.BP_TEXTURE if mark == BpIcon.MARK else _button_icon(found.get_string(1)))
		from = found.get_end()
	pieces.append(text.substr(from))
	return pieces


# The button art is 512 px with no mipmaps: drawn this small straight from it, its lines break up.
func _button_icon(button: String) -> Texture2D:
	if not _icons.has(button):
		var art := ButtonPrompts.icon(button)
		var picture := art.get_image()
		if picture == null or picture.is_empty():  # Headless.
			return art
		picture.resize(BUTTON_ICON, BUTTON_ICON, Image.INTERPOLATE_LANCZOS)
		_icons[button] = ImageTexture.create_from_image(picture)
	return _icons[button]


func _piece_width(i: int, piece: Variant) -> float:
	if piece is String:
		return _font(i).get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(i)).x
	return LINE_ICON if piece == BpIcon.BP_TEXTURE else float(BUTTON_ICON)


func _line_width(i: int, text: String) -> float:
	return _pieces(text).reduce(func(sum: float, piece: Variant) -> float: return sum + _piece_width(i, piece), 0.0)


func _draw_line(i: int, at: Vector2, text: String, color: Color) -> void:
	var ascent := _font(i).get_ascent(_size(i))
	for piece: Variant in _pieces(text):
		var width := _piece_width(i, piece)
		if piece is String:
			_panels.draw_string(_font(i), at + Vector2(0, ascent), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(i), color)
		elif piece == BpIcon.BP_TEXTURE:
			_panels.draw_texture_rect(piece, Rect2(Vector2(at.x, at.y + ascent - LINE_ICON).round(), Vector2.ONE * LINE_ICON), false)
		else:
			var top := at.y + ascent - LINE_ICON / 2.0 - BUTTON_ICON / 2.0
			_panels.draw_texture_rect(piece, Rect2(Vector2(at.x, top).round(), Vector2.ONE * BUTTON_ICON), false, color)
		at.x += width


func _font(line: int) -> Font:
	return UiFonts.BOLD if line == 0 else UiFonts.REGULAR


func _size(line: int) -> int:
	return NAME_SIZE if line == 0 else LINE_SIZE


func _any_damaged() -> bool:
	for node in get_tree().get_nodes_in_group("siege_structures"):
		if node.kind != "crystal" and node.solid and node.hp < node.max_hp * 0.75:
			return true
	return false
