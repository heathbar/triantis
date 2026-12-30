extends CanvasLayer

const BpIcon := preload("res://scripts/siege/bp_icon.gd")
const SiegeWaveBar := preload("res://scripts/siege/siege_wave_bar.gd")
const UiFonts := preload("res://scripts/ui/ui_fonts.gd")
const HealthHud := preload("res://scripts/ui/health_hud.gd")

const MARGIN := 40
const ROW_SIZE := 52
const HINT_SIZE := 40
const NAME_SIZE := 56
const LINE_SIZE := 44
const LINE_GAP := 8.0
const LINE_ICON := 32.0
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
var _hint: Label
var _hint_cost: Control
var _bp := {}
var _wave_bar: Control
var _panels: Control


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
	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 12)
	_box.add_child(hint_row)
	_hint = _label(HINT_SIZE, Color(0.85, 0.85, 0.85))
	hint_row.add_child(_hint)
	_hint_cost = BpIcon.new(26.0)
	_hint_cost.hide()
	hint_row.add_child(_hint_cost)
	for player in game.all_players:
		var points := HBoxContainer.new()
		points.add_theme_constant_override("separation", 10)
		points.add_child(BpIcon.new())
		_bp[player] = UiFonts.label("", BpIcon.BP_COLOR, HealthHud.FONT_SIZE, 0)
		points.add_child(_bp[player])
		game.hud.add_beside_resources(player, points)
	_wave_bar = SiegeWaveBar.new()
	game.hud.replace_wave_clock(_wave_bar)


func _label(font_size: int, color: Color) -> Label:
	return UiFonts.label("", color, font_size, 10, UiFonts.BOLD)  # reads better over the world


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
	var hint := ""
	if game.is_build_phase():
		hint = "X / E at a build plate: build, upgrade or repair    hold Y / Enter: ready"
	var repairs: bool = game.is_wave_running() and not scrolling and _any_damaged()
	if repairs:
		hint = "hold X / E by a damaged defense to repair it. Costs"
	if scrolling:
		hint = "left / right or LB / RB: choose a defense"
	_hint_cost.visible = repairs
	if _hint.text != hint:
		_hint.text = hint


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


func _line_width(i: int, text: String) -> float:
	var words := _font(i).get_string_size(text.replace(BpIcon.MARK, ""), HORIZONTAL_ALIGNMENT_LEFT, -1, _size(i)).x
	return words + text.count(BpIcon.MARK) * LINE_ICON


func _draw_line(i: int, at: Vector2, text: String, color: Color) -> void:
	var ascent := _font(i).get_ascent(_size(i))
	var parts := text.split(BpIcon.MARK)
	for k in parts.size():
		if k > 0:
			_panels.draw_texture_rect(BpIcon.BP_TEXTURE,
				Rect2(Vector2(at.x, at.y + ascent - LINE_ICON).round(), Vector2.ONE * LINE_ICON), false)
			at.x += LINE_ICON
		_panels.draw_string(_font(i), at + Vector2(0, ascent), parts[k], HORIZONTAL_ALIGNMENT_LEFT, -1, _size(i), color)
		at.x += _font(i).get_string_size(parts[k], HORIZONTAL_ALIGNMENT_LEFT, -1, _size(i)).x


func _font(line: int) -> Font:
	return UiFonts.BOLD if line == 0 else UiFonts.REGULAR


func _size(line: int) -> int:
	return NAME_SIZE if line == 0 else LINE_SIZE


func _any_damaged() -> bool:
	for node in get_tree().get_nodes_in_group("siege_structures"):
		if node.kind != "crystal" and node.solid and node.hp < node.max_hp * 0.75:
			return true
	return false
