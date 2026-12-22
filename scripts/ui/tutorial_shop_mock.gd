extends HBoxContainer
## The tutorial's picture of the shop (scripts/ui/tutorial_menu.gd): one
## player's shop column in the real one's chalkboard look (shop.gd and
## chalk_style.gd: slate board, chalk-boxed rows, menu-board prices,
## Pixel Operator Bold), with a
## cursor that acts out a few presses on a loop, and a caption beside it
## saying which button does what.
##
## `mode` "kits": buys Upgrade Kits until the gun is fully upgraded, then
## promotes it to the next tier (the tier ladder shows where it is).
## `mode` "tools": re-roll, bank, the STATS tab, and READY UP.

const Shop := preload("res://scripts/ui/shop.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const ResourceIcon := preload("res://scripts/ui/resource_icon.gd")
const AttributeBar := preload("res://scripts/ui/attribute_bar.gd")
const ChalkStyle := preload("res://scripts/ui/chalk_style.gd")
const ChalkLeader := preload("res://scripts/ui/chalk_leader.gd")
const Melee := preload("res://scripts/melee.gd")
const Items := preload("res://scripts/items.gd")
const Guns := preload("res://scripts/guns.gd")
const Rarity := preload("res://scripts/rarity.gd")

const COLUMN_WIDTH := 980.0
const FONT := Shop.ROW_FONT_SIZE
const PLAYER_COLOR := Color(0.2, 0.45, 1.0)
## Seconds per step of the act.
const STEP := 1.3
const KIT_GUN := "scrap_assault_rifle"
const OFFERS := ["heavy_rounds", "padded_vest", "running_shoes"]
const REROLLED := ["hollow_points", "toolkit", "long_barrel"]
const STATS := [["Armor", 10], ["Speed", 0], ["Fire Rate", 15], ["Ranged Dmg", 10],
	["Harvesting", -5], ["Engineering", -10]]

var mode := "kits"

var _t := 0.0
var _step := -1
## Cursor row: 0..2 items, 3 gun kit, 4 melee kit, 5 READY UP.
var _cursor := 3
var _resources := 140
var _gun_tier := 0
var _gun_level := 0
var _rerolls := 0
var _banked := -1
var _ready_up := false
var _stats_tab := false

var _resource_label: Label
var _timer_label: Label
var _tabs: Array[PanelContainer] = []
var _board: StyleBox
var _shop_page: VBoxContainer
var _stats_page: VBoxContainer
## [panel, name label, tag label, cost label] per row: three items, two
## kits, READY UP.
var _rows: Array = []
var _reroll_cost: Label
var _caption: RichTextLabel
var _subcaption: Label
var _ladder: Array[Label] = []
var _pips: Label


func _ready() -> void:
	add_theme_constant_override("separation", 90)
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_build_column())
	add_child(_build_callout())
	_restart()


func _process(delta: float) -> void:
	_t += delta
	var step := int(_t / STEP)
	if step != _step:
		_step = step
		if mode == "kits":
			_kits_step(step)
		else:
			_tools_step(step)
	var left := maxi(0, 60 - int(_t * 3.0) % 60)
	_timer_label.text = "0:%02d" % left


func _restart() -> void:
	_t = 0.0
	_step = -1
	_resources = 140
	_gun_tier = 0
	_gun_level = 0
	_rerolls = 0
	_banked = -1
	_ready_up = false
	_stats_tab = false
	_cursor = 3
	_show_offers(OFFERS)
	_refresh()


# --- The act ----------------------------------------------------------------------

func _kits_step(step: int) -> void:
	var max_level := Guns.MAX_LEVEL
	if step == 0:
		_restart()
		_step = 0
		_caption_text("{A}  Buy an Upgrade Kit", "Each level makes your gun stronger")
	elif step <= max_level:
		_buy(_kit_cost())
		_gun_level += 1
		if _gun_level >= max_level:
			_caption_text("Fully upgraded!", "Now the kit promotes it to the next tier")
	elif step == max_level + 1:
		_caption_text("{A}  Promote", "Better tier, and the levels start over")
	elif step == max_level + 2:
		_buy(_kit_cost())
		_gun_tier += 1
		_gun_level = 0
		_caption_text("Solid!", "Scrap, Solid, Legit, Legendary, Mythic")
	elif step >= max_level + 5:
		_t = 0.0
		_step = -1
	_refresh()


func _tools_step(step: int) -> void:
	match step:
		0:
			_restart()
			_step = 0
			_cursor = 0
			_caption_text("{Y}  Re-roll", "New items. Costs double each time, this wave")
		1:
			_buy(Items.reroll_cost(_rerolls, 1))
			_rerolls += 1
			_show_offers(REROLLED)
		2:
			_cursor = 1
			_caption_text("{X}  Bank", "Keep an item for the next shop")
		3:
			_banked = 1
		4:
			_stats_tab = true
			_cursor = 5
			_caption_text("{LB} {RB}  STATS tab", "Your stats as they are right now")
		6:
			_caption_text("READY UP", "Or press Start. The shop closes after 60 s anyway")
		7:
			_ready_up = true
		9:
			_t = 0.0
			_step = -1
	_refresh()


func _buy(cost: int) -> void:
	_resources = maxi(0, _resources - cost)


func _kit_cost() -> int:
	return 12 + _gun_level * 3 + _gun_tier * 10


func _caption_text(text: String, sub: String) -> void:
	ButtonPrompts.set_text(_caption, text)
	_subcaption.text = sub


func _show_offers(ids: Array) -> void:
	for i in 3:
		var item := Items.find(ids[i])
		_rows[i][1].text = item.get("name", ids[i])
		_rows[i][1].add_theme_color_override("font_color", item.get("color", Color.WHITE))
		_rows[i][3].text = str(int(item.get("cost", 10)))


func _refresh() -> void:
	_resource_label.text = str(_resources)
	_shop_page.visible = not _stats_tab
	_stats_page.visible = _stats_tab
	_board.rim_color = PLAYER_COLOR if _ready_up else Shop.BORDER_IDLE.lerp(PLAYER_COLOR, 0.4)
	_board.accent = Shop.chalk_tint(PLAYER_COLOR)
	for i in _tabs.size():
		var on := (i == 1) == _stats_tab
		var tab_style: StyleBox = _tabs[i].get_theme_stylebox("panel")
		tab_style.lit = on
		tab_style.tint = Shop.chalk_tint(PLAYER_COLOR)
		_tabs[i].get_child(0).add_theme_color_override("font_color",
			Shop.TITLE_COLOR if on else Shop.TAB_IDLE_COLOR)
	# The gun's kit, worded like shop.gd's _show_tune_row.
	var kit: Array = _rows[3]
	if _gun_level >= Guns.MAX_LEVEL and _gun_tier + 1 < Rarity.TIERS.size():
		kit[1].text = "Gun tier upgrade"
		kit[1].add_theme_color_override("font_color", Rarity.TIERS[_gun_tier + 1]["color"])
		kit[2].text = "LV 0/1"
	else:
		kit[1].text = "Gun Upgrade Kit"
		kit[1].add_theme_color_override("font_color", Shop.TUNE_COLOR)
		kit[2].text = "LV %d/%d" % [_gun_level, Guns.MAX_LEVEL]
	kit[3].text = str(_kit_cost())
	for i in _rows.size():
		var price: String = _rows[i][3].text
		var cost := int(price) if price.is_valid_int() else 0
		_rows[i][3].add_theme_color_override("font_color",
			Shop.PRICE_COLOR if _resources >= cost else Shop.PRICE_TOO_EXPENSIVE)
		var style: StyleBox = _rows[i][0].get_theme_stylebox("panel")
		var selected := not _ready_up and (i == 5 if _stats_tab else i == _cursor)
		var banked := i == _banked
		if i < 3:
			_rows[i][2].text = "BANKED" if banked else ""
		if selected:
			style.rim_color = Shop.chalk_tint(PLAYER_COLOR)
		else:
			style.rim_color = Shop.BANKED_RIM if banked else Color(1, 1, 1, 0)
	var reroll := Items.reroll_cost(_rerolls, 1)
	_reroll_cost.text = str(reroll)
	_reroll_cost.add_theme_color_override("font_color",
		Shop.RESOURCE_COLOR if _resources >= reroll else Shop.TOO_EXPENSIVE)
	var ready_label: Label = _rows[5][1]
	ready_label.text = "READY!" if _ready_up else "READY UP"
	ready_label.add_theme_color_override("font_color", PLAYER_COLOR if _ready_up else Color.WHITE)
	if _ladder.is_empty():
		return
	for i in _ladder.size():
		var on := i == _gun_tier
		_ladder[i].modulate = Color.WHITE if on else Color(1, 1, 1, 0.35)
		_ladder[i].text = ("[%s]" if on else "%s") % Rarity.TIERS[i]["name"]
	_pips.text = "Level %d / %d" % [_gun_level, Guns.MAX_LEVEL]


# --- Building ---------------------------------------------------------------------

func _build_column() -> Control:
	var panel := PanelContainer.new()
	_board = ChalkStyle.make(ChalkStyle.Piece.PANEL, 56, 52)
	_board.content_margin_bottom = 64  # clear of the eraser on the tray
	panel.add_theme_stylebox_override("panel", _board)
	panel.custom_minimum_size.x = COLUMN_WIDTH
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var tag := _label("P1", PLAYER_COLOR, 80, 12)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(tag)
	header.add_child(ResourceIcon.new(44.0))
	_resource_label = _label("", Shop.RESOURCE_COLOR, 64, 10)
	header.add_child(_resource_label)
	var gap := Control.new()
	gap.custom_minimum_size.x = 40
	header.add_child(gap)
	# The real countdown sits in the screen's corner; here it's on the board.
	_timer_label = _label("", Shop.TIMER_COLOR, 48, 8)
	_timer_label.add_theme_stylebox_override("normal", ChalkStyle.make(ChalkStyle.Piece.STRIP, 28, 8))
	header.add_child(_timer_label)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	box.add_child(tabs)
	tabs.add_child(ButtonPrompts.label("{LB}", Shop.MUTED, 34))
	for tab_name in ["SHOP", "STATS"]:
		var tab_panel := PanelContainer.new()
		tab_panel.add_theme_stylebox_override("panel", ChalkStyle.make(ChalkStyle.Piece.TAB, 14, 0))
		tab_panel.add_child(_label(tab_name, Shop.TAB_IDLE_COLOR, Shop.TAB_FONT_SIZE, Shop.ROW_OUTLINE))
		tabs.add_child(tab_panel)
		_tabs.append(tab_panel)
	tabs.add_child(ButtonPrompts.label("{RB}", Shop.MUTED, 34))

	_shop_page = VBoxContainer.new()
	_shop_page.add_theme_constant_override("separation", 16)
	box.add_child(_shop_page)
	for i in 3:
		_rows.append(_row(_shop_page))
	var reroll := HBoxContainer.new()
	reroll.alignment = BoxContainer.ALIGNMENT_END
	reroll.add_theme_constant_override("separation", 10)
	_shop_page.add_child(reroll)
	var reroll_label := ButtonPrompts.label("{Y} Re-roll", Shop.MUTED, 36, 6)
	reroll_label.add_theme_font_override("normal_font", Shop.FONT)
	reroll.add_child(reroll_label)
	reroll.add_child(ResourceIcon.new(26.0))
	_reroll_cost = _label("", Shop.RESOURCE_COLOR, 36, 6)
	reroll.add_child(_reroll_cost)
	for i in 2:
		_rows.append(_row(_shop_page))
	_rows[4][1].text = "Melee Upgrade Kit"
	_rows[4][1].add_theme_color_override("font_color", Shop.TUNE_COLOR)
	_rows[4][2].text = "LV 0/%d" % Melee.MAX_LEVEL
	_rows[4][3].text = "9"

	_stats_page = VBoxContainer.new()
	_stats_page.add_theme_constant_override("separation", 14)
	box.add_child(_stats_page)
	for stat in STATS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 20)
		var name_label := _label(stat[0], Color(1, 1, 1, 0.85), 44, 8)
		name_label.custom_minimum_size.x = 340
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_child(name_label)
		var bar := AttributeBar.new()
		bar.custom_minimum_size = Vector2(440, 26)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value = stat[1]
		line.add_child(bar)
		line.add_child(_label("%+d" % stat[1], Color(1, 1, 1, 0.7), 40, 8))
		_stats_page.add_child(line)

	# READY UP sits under the pages, as in the shop; no tag or price.
	var ready := _row(box)
	ready[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ready[2].hide()
	ready[3].get_parent().hide()
	_rows.append(ready)
	return panel


## A chalk row like shop.gd's _build_row: name, dot leaders, tag (BANKED,
## LV), resource icon and price. Returns [panel, name_label, tag_label,
## cost_label].
func _row(parent: Node) -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", ChalkStyle.make(ChalkStyle.Piece.ITEM, 20, 8))
	parent.add_child(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)
	var name_label := _label("", Color.WHITE, FONT, Shop.ROW_OUTLINE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.add_child(ChalkLeader.new(name_label))
	line.add_child(name_label)
	var tag_label := _label("", Shop.BANK_COLOR, 28, 4)
	line.add_child(tag_label)
	var price := HBoxContainer.new()
	price.add_theme_constant_override("separation", 8)
	line.add_child(price)
	price.add_child(ResourceIcon.new(26.0))
	var cost := _label("", Shop.PRICE_COLOR, Shop.PRICE_FONT_SIZE, Shop.ROW_OUTLINE + 2)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Two digits' room, as the shop's _align_prices: the icons line up.
	cost.custom_minimum_size.x = ceilf(Shop.FONT.get_string_size("00",
		HORIZONTAL_ALIGNMENT_LEFT, -1, Shop.PRICE_FONT_SIZE).x)
	price.add_child(cost)
	return [row, name_label, tag_label, cost]


func _build_callout() -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 820
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 24)
	_caption = ButtonPrompts.label("", Color(1, 0.86, 0.5), 80, 10)
	_caption.add_theme_font_override("normal_font", Shop.FONT)
	box.add_child(_caption)
	_subcaption = _label("", Color.WHITE, 48, 8)
	_subcaption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subcaption.custom_minimum_size.x = 820
	box.add_child(_subcaption)
	if mode == "kits":
		var ladder := HBoxContainer.new()
		ladder.alignment = BoxContainer.ALIGNMENT_CENTER
		ladder.add_theme_constant_override("separation", 22)
		box.add_child(ladder)
		for tier in Rarity.TIERS:
			var label := _label(tier["name"], tier["color"], 40, 8)
			ladder.add_child(label)
			_ladder.append(label)
		_pips = _label("", Color(1, 1, 1, 0.85), 48, 8)
		box.add_child(_pips)
	return box


func _label(text: String, color: Color, font_size: int, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", Shop.FONT)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
