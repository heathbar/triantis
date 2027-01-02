extends VBoxContainer
## The pause menu's and character select's DEFENSES tabs only have room for
## PAGE_ROWS of them.

const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeDefense := preload("res://game/siege/siege_defense.gd")
const BpIcon := preload("res://game/siege/bp_icon.gd")
const ButtonPrompts := preload("res://game/ui/button_prompts.gd")

const PAGE_ROWS := 5
const ICON_WIDTH := 120.0
const GAP := 4
const ROW_HEIGHT := 104.0
# Three whole pixels a texel on a 4K screen, where a UI unit is 2160 / 1864.
const ICON_SCALE := 3.0 * 1864.0 / 2160.0
const NAME_SIZE := 38
const TEXT_SIZE := 30
const RANK_SIZE := 48
const BAR_HEIGHT := 22.0
const BAR_COLOR := Color(0.4, 0.95, 0.45)
const BAR_BACK := Color(0, 0, 0, 0.45)
const HAVE_COLOR := Color(0.95, 0.95, 0.92)
const LOCKED_COLOR := Color(0.55, 0.55, 0.55)
const TEXT_COLOR := Color(0.78, 0.78, 0.76)
const NEXT_COLOR := Color(1, 0.86, 0.5)
const LOCKED_TINT := Color(0.34, 0.35, 0.42)

static var _icons := {}

var width := 560.0
var _shown := []


func _init(card_width: float) -> void:
	width = card_width
	custom_minimum_size.x = width
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 6)


static func pages(class_id: String) -> int:
	return ceili(SiegeProgress.order(class_id).size() / float(PAGE_ROWS)) if SiegeProgress.has_ranks(class_id) else 1


func show_progress(class_id: String, xp: int, guest := false, page := 0) -> void:
	if _shown == [class_id, xp, guest, page]:
		return
	_shown = [class_id, xp, guest, page]
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not SiegeProgress.has_ranks(class_id):
		add_child(_label("No ranks: builds everything", TEXT_COLOR, NAME_SIZE))
		return
	var rank := SiegeProgress.rank_at(xp, class_id)
	var top := rank >= SiegeProgress.max_rank(class_id)
	var from := SiegeProgress.xp_for_rank(rank)
	var need := SiegeProgress.xp_for_rank(rank + 1) - from
	var head := HBoxContainer.new()
	head.add_child(_stretched(_label("Rank %d" % rank, Color.WHITE, RANK_SIZE)))
	head.add_child(_label("Everything unlocked" if top else "%d / %d XP to rank %d" % [xp - from, need, rank + 1],
		NEXT_COLOR if top else TEXT_COLOR, TEXT_SIZE))
	add_child(head)
	add_child(bar(1.0 if top else float(xp - from) / need, width, BAR_HEIGHT))
	var all := SiegeProgress.order(class_id)
	var have := SiegeProgress.unlocked(class_id, rank).size()
	var first := maxi(page - 1, 0) * PAGE_ROWS
	var last := mini(first + PAGE_ROWS, all.size()) if page > 0 else all.size()
	for i in range(first, last):
		add_child(_row(all[i], maxi(i - SiegeProgress.STARTERS + 2, 1), i >= have, i == have))
	if last < all.size():
		add_child(ButtonPrompts.label("{X} %d more" % (all.size() - last), TEXT_COLOR, TEXT_SIZE, 6))
	elif guest:
		add_child(_label("Sign in with a profile to keep your rank", NEXT_COLOR, TEXT_SIZE))


func _row(item: Dictionary, at_rank: int, locked: bool, next: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	var spot := CenterContainer.new()
	spot.custom_minimum_size = Vector2(ICON_WIDTH, ROW_HEIGHT)
	spot.add_child(_picture(item, locked))
	row.add_child(spot)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(_stretched(words))
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(_stretched(_label(item["name"], LOCKED_COLOR if locked else HAVE_COLOR, NAME_SIZE)))
	if locked:
		title.add_child(_label("Rank %d" % at_rank, NEXT_COLOR if next else LOCKED_COLOR, TEXT_SIZE))
	else:
		title.add_child(BpIcon.new(24.0))
		title.add_child(_label(str(item["cost"]), BpIcon.BP_COLOR, NAME_SIZE))
	words.add_child(title)
	var blurb := _label(item["blurb"], LOCKED_COLOR if locked else TEXT_COLOR, TEXT_SIZE)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.add_theme_constant_override("line_spacing", 0)
	blurb.custom_minimum_size.x = width - ICON_WIDTH - GAP
	# A wrapped label's height comes from its width, which one on a hidden
	# tab never gets from its container.
	blurb.size.x = blurb.custom_minimum_size.x
	words.add_child(blurb)
	return row


func _picture(item: Dictionary, locked: bool) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = icon(item)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = picture.texture.get_size() * ICON_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.modulate = LOCKED_TINT if locked else Color.WHITE
	return picture


static func icon(item: Dictionary) -> Texture2D:
	var id: String = item["id"]
	if not _icons.has(id):
		var sheet := SiegeDefense.sheet(picture_of(item))
		var at := frame_of(item, sheet.get_size())
		var cut := AtlasTexture.new()
		cut.atlas = sheet
		var picture := sheet.get_image()
		# Headless, textures have no pixels to find the edges of.
		var used := Rect2i(Vector2i.ZERO, at.size) if picture == null or picture.is_empty() \
			else picture.get_region(at).get_used_rect()
		cut.region = Rect2(at.position + used.position, used.size)
		_icons[id] = cut
	return _icons[id]


static func picture_of(item: Dictionary) -> String:
	return item.get("card", item.get("art", item["id"]))


static func frame_of(item: Dictionary, sheet: Vector2i) -> Rect2i:
	if item.has("card"):
		return Rect2i(Vector2i.ZERO, sheet)
	var frames := int(item.get("frames", 1))
	@warning_ignore("integer_division")
	var cell := Vector2i(sheet.x / frames, sheet.y / 2)
	@warning_ignore("integer_division")
	return Rect2i(Vector2i(frames / 8 * cell.x if item.has("tip") else 0, 0), cell)


static func bar(share: float, bar_width: float, height: float) -> Control:
	var back := ColorRect.new()
	back.color = BAR_BACK
	back.custom_minimum_size = Vector2(bar_width, height)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = BAR_COLOR
	fill.size = Vector2(roundf(bar_width * share), height)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	return back


static func _stretched(control: Control) -> Control:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return control


static func _label(text: String, color: Color, font_size: int) -> Label:
	var label := UiFonts.label(text, color, font_size, 6, UiFonts.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label
