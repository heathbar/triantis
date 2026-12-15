extends CanvasLayer
## Siege mode's own HUD lines (the rest is the shared HUD,
## scripts/ui/health_hud.gd): at the bottom, a row per player in build mode
## (the defense they've picked, its price and what it does) and, in the
## build phase, the controls.

const SiegeDefenses := preload("res://scripts/siege/siege_defenses.gd")
const UiFonts := preload("res://scripts/ui/ui_fonts.gd")

const MARGIN := 40
const ROW_SIZE := 52
const HINT_SIZE := 40

var game: Node
var _box: VBoxContainer
var _rows := {}
var _hint: Label


func _ready() -> void:
	layer = 5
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
	_hint = _label(HINT_SIZE, Color(0.85, 0.85, 0.85))
	_box.add_child(_hint)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)  # reads better over the world
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _process(_delta: float) -> void:
	if game == null:
		return
	var builder: Node = game.builder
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
			var s: Dictionary = builder.state(player)
			var item: Dictionary = SiegeDefenses.LIST[s["pick"]]
			var text := "%s:  < %s >  %d BP   (%d DU)   %s      BP %d   DU %d/%d" % [
				player.display_name(), item["name"], item["cost"], item["du"], item["blurb"],
				game.bp_of(player), game.du_used_of(player), game.du_cap()]
			if row.text != text:
				row.text = text
	var hint := ""
	if game.is_build_phase():
		hint = "RB / B: build    D-pad / Z C: pick    A / click: place or upgrade    Y / X: sell    hold Y / Enter: ready"
	elif game.is_wave_running():
		hint = "hold X / E by a damaged defense or gate to repair it (costs BP)" if _any_damaged() else ""
	if _hint.text != hint:
		_hint.text = hint


func _any_damaged() -> bool:
	for node in get_tree().get_nodes_in_group("siege_structures"):
		if node.kind != "crystal" and node.solid and node.hp < node.max_hp * 0.75:
			return true
	return false
