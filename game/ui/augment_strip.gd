extends PanelContainer

const Augments := preload("res://game/player/augments.gd")
const AttributeBar := preload("res://game/ui/attribute_bar.gd")
const UiFonts := preload("res://game/ui/ui_fonts.gd")

const ICONS := {
	"fire_rate": preload("res://assets/ui/augments/fire_rate.png"),
	"ranged_damage": preload("res://assets/ui/augments/ranged_damage.png"),
	"melee_damage": preload("res://assets/ui/augments/melee_damage.png"),
	"armor": preload("res://assets/ui/augments/armor.png"),
	"speed": preload("res://assets/ui/augments/speed.png"),
}
const ICON_SCALE := 4.0
const FONT_SIZE := 48
const IDLE_COLOR := Color(0.65, 0.65, 0.65)
const IDLE_ICON := Color(1, 1, 1, 0.5)

var player: Node
## The first icon is the one that stays put, so it goes nearest the corner.
var from_right := false

var _row: HBoxContainer
var _cells: Array[Array] = []
var _shown: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 24)
	add_child(_row)


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var now: Array[Dictionary] = []
	if not player.is_dead():
		now = Augments.of(player)
	if now != _shown:
		_shown = now
		_refresh()


func _refresh() -> void:
	while _cells.size() < _shown.size():
		_cells.append(_make_cell())
	for i in _cells.size():
		var box: Control = _cells[i][0]
		box.visible = i < _shown.size()
		if box.visible:
			_fill(_cells[i], _shown[i])
	visible = not _shown.is_empty()


func _make_cell() -> Array:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var label := UiFonts.label("", Color.WHITE, FONT_SIZE, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(label)
	_row.add_child(box)
	if from_right:
		_row.move_child(box, 0)
	return [box, icon, label]


func _fill(cell: Array, augment: Dictionary) -> void:
	var icon: TextureRect = cell[1]
	var label: Label = cell[2]
	icon.texture = ICONS[augment["stat"]]
	icon.custom_minimum_size = icon.texture.get_size() * ICON_SCALE
	var text: String = augment.get("text", "")
	label.visible = text != ""
	label.text = text
	var has_amount := augment.has("amount")
	var amount := int(augment.get("amount", 1))
	icon.modulate = IDLE_ICON if amount == 0 else Color.WHITE
	label.custom_minimum_size.x = _room_for(text) if has_amount else 0.0
	label.add_theme_color_override("font_color", Color.WHITE if not has_amount else
		IDLE_COLOR if amount == 0 else
		AttributeBar.POSITIVE_COLOR if amount > 0 else AttributeBar.NEGATIVE_COLOR)


# Two digits' worth, so the icons after it don't shuffle about as it changes.
func _room_for(text: String) -> float:
	var widest := "+00%" if text.ends_with("%") else "+00"
	return ceilf(UiFonts.for_size(FONT_SIZE).get_string_size(widest,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
