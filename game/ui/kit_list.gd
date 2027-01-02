extends VBoxContainer
# A character select card's four kits. A new player should see what there is to
# play for, so locked ones are listed too, with what they take instead of what
# they do: both would be a lot to read from the sofa.

const Kits := preload("res://game/kits/kits.gd")
const LoadoutView := preload("res://game/ui/loadout_view.gd")
const StoneInsetStyle := preload("res://game/ui/stone_inset_style.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Guns := preload("res://game/weapons/guns.gd")
const Melee := preload("res://game/weapons/melee.gd")

const PICTURE := "res://assets/ui/kits/%s.png"
const LOCK := preload("res://assets/ui/kits/lock.png")
# Three whole pixels a texel on a 4K screen, as on the Siege card.
const PICTURE_SCALE := 3.0 * 1864.0 / 2160.0
const PICTURE_WIDTH := 108.0
const PADDING := Vector2(12, 12)
const GAP := 10
const LOCK_GAP := 6
const NAME_SIZE := 46
const TEXT_SIZE := 32
const TEXT_COLOR := Color(0.87, 0.87, 0.85)
const LOCKED_COLOR := Color(0.6, 0.6, 0.6)
const LOCKED_TINT := Color(0.4, 0.41, 0.48)
const NEXT_COLOR := Color(1, 0.86, 0.5)
const LATER_COLOR := Color(0.66, 0.61, 0.5)
const LOCK_LATER := Color(0.65, 0.65, 0.65)
const FILL := Color(0, 0, 0, 0.3)
const PICKED_FILL := 0.4

var _rows: Array[Dictionary] = []
var _kits: Array[String] = []


func _init(width: float) -> void:
	add_theme_constant_override("separation", 12)
	for i in Unlocks.KIT_STEPS.size() + 1:
		_rows.append(_build_row(width))


func _build_row(width: float) -> Dictionary:
	var style := StoneInsetStyle.make(PADDING.x, PADDING.y) as StoneInsetStyle
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	panel.add_child(row)
	# Not a container: the biggest weapons' empty margins would push the card
	# wider.
	var spot := Control.new()
	spot.custom_minimum_size.x = PICTURE_WIDTH
	row.add_child(spot)
	var picture := TextureRect.new()
	picture.set_anchors_preset(Control.PRESET_CENTER)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spot.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var words_width := width - PICTURE_WIDTH - GAP - PADDING.x * 2.0
	var name_label := _wrapped(words_width, NAME_SIZE)
	words.add_child(name_label)
	var text := _wrapped(words_width)
	text.modulate = TEXT_COLOR
	words.add_child(text)
	var how_row := HBoxContainer.new()
	how_row.add_theme_constant_override("separation", LOCK_GAP)
	words.add_child(how_row)
	var lock := TextureRect.new()
	lock.texture = LOCK
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.custom_minimum_size = (LOCK.get_size() * PICTURE_SCALE).ceil()
	lock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	how_row.add_child(lock)
	var how := _wrapped(words_width - lock.custom_minimum_size.x - LOCK_GAP)
	how_row.add_child(how)
	return {"panel": panel, "style": style, "spot": spot, "picture": picture, "name": name_label, "text": text,
		"how_row": how_row, "how": how, "lock": lock}


func _wrapped(width: float, font_size := TEXT_SIZE) -> Label:
	var text := _label(font_size)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", 4)
	text.custom_minimum_size.x = width
	# A wrapped label's height comes from its width, which one on a hidden step
	# never gets from its container.
	text.size.x = width
	return text


func show_kits(class_id: String, owned: Array, picked: String, accent: Color) -> void:
	_kits.assign([Kits.STANDARD] + Kits.of_class(class_id).map(func(kit: Dictionary) -> String: return kit["id"]))
	for i in _rows.size():
		var row := _rows[i]
		row["panel"].visible = i < _kits.size()
		if i >= _kits.size():
			continue
		var kit_id := _kits[i]
		var step := Unlocks.step_of(class_id, kit_id)
		var locked := step != "" and step not in owned
		var is_picked := kit_id == picked
		var art := picture(class_id, kit_id)
		var size_shown := art.get_size() * PICTURE_SCALE
		row["spot"].custom_minimum_size.y = minf(size_shown.y, PICTURE_WIDTH)
		row["picture"].texture = art
		row["picture"].offset_left = -size_shown.x / 2.0
		row["picture"].offset_right = size_shown.x / 2.0
		row["picture"].offset_top = -size_shown.y / 2.0
		row["picture"].offset_bottom = size_shown.y / 2.0
		row["picture"].modulate = LOCKED_TINT if locked else Color.WHITE
		row["name"].text = Kits.kit_name(class_id, kit_id)
		row["name"].modulate = LOCKED_COLOR if locked else Color.WHITE
		row["text"].text = Kits.find(class_id, kit_id).get("text", _standard_text(class_id))
		row["text"].visible = not locked
		row["how_row"].visible = locked
		if locked:
			var in_reach: bool = step == Unlocks.KIT_STEPS[0] or Unlocks.KIT_STEPS[0] in owned
			row["how"].text = Unlocks.how_to(class_id, step)
			row["how"].modulate = NEXT_COLOR if in_reach else LATER_COLOR
			row["lock"].modulate = Color.WHITE if in_reach else LOCK_LATER
		row["style"].fill = Color(accent.darkened(0.55), PICKED_FILL) if is_picked else FILL
		row["style"].rim_color = accent if is_picked else Color.TRANSPARENT


func kit_at(point: Vector2) -> Variant:
	for i in _kits.size():
		if _rows[i]["panel"].get_global_rect().has_point(point):
			return _kits[i]
	return null


static func picture(class_id: String, kit_id: String) -> Texture2D:
	var kit := Kits.find(class_id, kit_id)
	if ResourceLoader.exists(PICTURE % kit_id):
		return load(PICTURE % kit_id)
	var gun: String = kit.get("gun", CharacterClasses.starting_gun(class_id))
	if kit.has("melee") or (not kit.has("gun") and LoadoutView.leans_on_melee(class_id)):
		var melee: String = kit.get("melee", CharacterClasses.starting_melee(class_id))
		return LoadoutView.melee_picture(Melee.get_weapon(melee)["type"])
	return LoadoutView.gun_picture(Guns.get_gun(gun)["type"])


static func _standard_text(class_id: String) -> String:
	return "%s, %s and %s" % [
		LoadoutView.type_of(Guns.get_gun(CharacterClasses.starting_gun(class_id)), Guns.TYPES)["name"],
		LoadoutView.type_of(Melee.get_weapon(CharacterClasses.starting_melee(class_id)), Melee.TYPES)["name"],
		Equipment.find(CharacterClasses.starting_equipment(class_id)).get("name", "no equipment")]


static func _label(font_size: int) -> Label:
	var label := UiFonts.label("", Color.WHITE, font_size, -1, UiFonts.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_constant_override("outline_size", 6)
	return label
