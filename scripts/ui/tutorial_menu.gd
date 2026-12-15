extends CenterContainer
## The Tutorial on the title screen: a short slide show of how the game
## plays. Each slide is a title, a moving picture and two or three lines of
## text. Most pictures are little scripted scenes drawn with the game's own
## art (scripts/ui/tutorial_scene.gd); the class, shop and Class Mod slides
## are mock-ups of those screens (built here, and tutorial_shop_mock.gd).
##
## Controls: Left / Right (D-pad, left stick, arrows / A D) or LB / RB turn
## the page; A / Enter is Next (Done on the last slide closes it, as does
## B / Escape, via the title screen). The mouse clicks Back / Previous / Next.
## `closed` when the player leaves.

signal closed

const TutorialScene := preload("res://scripts/ui/tutorial_scene.gd")
const ShopMock := preload("res://scripts/ui/tutorial_shop_mock.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const MenuInput := preload("res://scripts/ui/menu_input.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const Guns := preload("res://scripts/guns.gd")
const Melee := preload("res://scripts/melee.gd")
const Equipment := preload("res://scripts/equipment.gd")
const PlayerSkins := preload("res://scripts/player/player_skins.gd")
const PlayerSprite := preload("res://scripts/player/player_sprite.gd")
const AttributeBar := preload("res://scripts/ui/attribute_bar.gd")
const Hearts := preload("res://scripts/ui/hearts.gd")
const StonePanelStyle := preload("res://scripts/ui/stone_panel_style.gd")
const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const Shop := preload("res://scripts/ui/shop.gd")

## The pictures are TutorialScene.SIZE world pixels shown this many times
## over (whole pixels, like the game's view).
const STAGE_SCALE := 6
const STAGE_SIZE := Vector2(TutorialScene.SIZE * STAGE_SCALE)
const TITLE_FONT := 100
const BODY_FONT := 50
## Room kept for the text, so the panel doesn't change size between slides.
const BODY_HEIGHT := 270.0
const TEXT_COLOR := Color(1, 1, 1, 0.95)
const DIM := Color(1, 1, 1, 0.6)
## Seconds each class shows on the class slide, and each card stays picked
## on the Class Mod slide.
const CLASS_TIME := 2.4
const CARD_TIME := 1.6

## title, picture (a TutorialScene kind, or "classes" / "shop_kits" /
## "shop_tools" / "mods"), and lines of text ({A} etc. become button icons).
var _slides := [
	{"title": "Pick a Class", "picture": "classes", "lines": [
		"On character select {LB}{RB} picks your class and {UP}{DOWN} your skin (just a look).",
		"Your class's gun and melee weapon stay with you all run: the shop upgrades them but never swaps them. Equipment and stats can change: buy new equipment and stat items to cover weak spots."]},
	{"title": "Move", "picture": "move", "lines": [
		"{LS} moves you (W A S D on the keyboard).",
		"Touching an enemy costs half a heart, and big enemies take a whole one. Keep moving and keep your distance."]},
	{"title": "Shoot and Swing", "picture": "shoot", "lines": [
		"Push {RS} the way you want to shoot: you keep firing while you hold it (keyboard: hold the left mouse button to fire at the pointer).",
		"{RT} swings your melee weapon (Space or right mouse) at enemies that get close. You can't shoot while you swing."]},
	{"title": "Collect Resources", "picture": "resources", "lines": [
		"Enemies drop blue resources. Get near them and they fly to you; spend them in the shop.",
		"Harvesting makes your pull reach further. Your squad mates often get a copy of what you pick up."]},
	{"title": "Equipment", "picture": "equipment", "lines": [
		"{LT} uses your equipment (F on the keyboard): a turret, a mine, a shield, a healing bubble...",
		"Then it recharges. The disc by your hearts fills up clockwise, and the wrench comes back when it's ready.",
		"Engineering makes equipment recharge faster, last longer and hit harder."]},
	{"title": "The Shop: Upgrade Your Weapons", "picture": "shop_kits", "lines": [
		"Between waves everyone shops at once, each with their own controller. {A} buys.",
		"Enemies get tougher every wave, so keep buying Upgrade Kits. A fully upgraded weapon is promoted to the next tier: Scrap, Solid, Legit, Legendary, Mythic."]},
	{"title": "The Shop: Re-roll, Bank, Stats", "picture": "shop_tools", "lines": [
		"{Y} re-rolls the items for new ones (the price doubles each time, that wave). {X} banks an item to keep it for the next shop.",
		"{LB}{RB} opens your STATS tab. Pick READY UP (or press Start) when you're done: the shop closes after %d seconds anyway." % int(Shop.SHOP_TIME)]},
	{"title": "Revive Fallen Teammates", "picture": "revive", "lines": [
		"Stand over a knocked-out player and hold {X} (E on the keyboard) until the ring fills: they're back with one full heart.",
		"It works on other squads' players too, but not through walls or windows. If your whole squad goes down, the run is over (in a Squads game, until the wave ends)."]},
	{"title": "The Tide", "picture": "tide", "lines": [
		"In the Campaign your squad fights its way along a lane while the tide rolls in behind you.",
		"It hurts for as long as you touch it, and it swallows the enemies and resources it reaches. Keep moving forward."]},
	{"title": "Windows and Turrets", "picture": "windows", "lines": [
		"Lanes run side by side, and the walls between them have windows. Shots fly through the glass, so you can help the squad next door.",
		"Gun ports hold turrets: {X} gets on, {RS} aims across the next lane, {X} or {B} gets off. They never run out of ammo."]},
	{"title": "Airstrike Pads", "picture": "airstrike", "lines": [
		"Stand on the glowing pad beside a window and hold {X}: an airstrike carpets the lane on the other side.",
		"Then the pad needs %d seconds to recharge." % int(BraidTuning.FAVOUR_RECHARGE)]},
	{"title": "Bosses and Class Mods", "picture": "mods", "lines": [
		"A boss comes every 5th wave in the Arena, and at the end of every act in the Campaign. Crowned elites hit for a whole heart.",
		"After each boss, pick a Class Mod card. It changes how your weapon works, and picking a branch again takes it up to stage 3. {X} shows a card's stages."]},
	{"title": "Good to Know", "picture": "parade", "lines": [
		"Start pauses the game; the pause menu's STATS page shows everyone's stats.",
		"Arena: survive each wave until the clock runs out. Every 4th wave has an objective, explained when it comes up.",
		"Controls, on the title screen, shows every button. Good luck!"]},
]

var back_button: Button
var prev_button: Button
var next_button: Button

var _index := 0
var _active := false
var _menu_input := MenuInput.new()
var _title: Label
var _frame: PanelContainer
var _picture: Control
var _body: RichTextLabel
var _counter: Label
## The class / Class Mod slides' moving parts, updated in _process.
var _picture_time := 0.0
var _picture_step := -1
var _class_parts := {}
var _cards: Array[Control] = []


## `panel_style`: the panel look. `accent`: the heading colour.
func build(panel_style: StyleBox, accent := Color(1, 0.86, 0.5)) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	panel.add_child(vbox)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(_title, TITLE_FONT)
	_title.add_theme_color_override("font_color", accent)
	vbox.add_child(_title)

	# The picture, in a dark frame.
	_frame = PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.05, 0.06, 0.05, 0.85)
	frame_style.set_border_width_all(6)
	frame_style.border_color = Color(0.1, 0.08, 0.05)
	frame_style.set_content_margin_all(6)
	_frame.add_theme_stylebox_override("panel", frame_style)
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_frame.clip_contents = true
	vbox.add_child(_frame)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.scroll_active = false
	_body.fit_content = true
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(STAGE_SIZE.x, BODY_HEIGHT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_font_size_override("normal_font_size", BODY_FONT)
	_body.add_theme_font_override("normal_font", UiFonts.BOLD)  # bold reads better, like the shop
	_body.add_theme_color_override("default_color", TEXT_COLOR)
	_body.add_theme_constant_override("line_separation", 6)
	vbox.add_child(_body)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 40)
	vbox.add_child(footer)
	back_button = _button("Back", footer)
	back_button.pressed.connect(func() -> void: closed.emit())
	var gap := Control.new()
	gap.custom_minimum_size.x = 60
	footer.add_child(gap)
	prev_button = _button("Previous", footer)
	prev_button.pressed.connect(_turn.bind(-1))
	_counter = Label.new()
	_counter.custom_minimum_size.x = 220
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(_counter, 56)
	_counter.add_theme_font_override("font", UiFonts.BOLD)
	_counter.add_theme_color_override("font_color", DIM)
	footer.add_child(_counter)
	next_button = _button("Next", footer)
	next_button.pressed.connect(_turn.bind(1))

	var hint := ButtonPrompts.label("{LEFT}{RIGHT} or {LB}{RB} turn the page     {A} next     {B} back",
		DIM, 40)
	hint.add_theme_font_override("normal_font", UiFonts.BOLD)
	vbox.add_child(hint)


func open() -> void:
	show()
	_active = true
	_show_slide(0)
	next_button.grab_focus()


## Leaving (the title screen pans away): stop taking input and drop the
## picture, so nothing keeps animating off-screen.
func close() -> void:
	_active = false
	_menu_input.release_all()
	_clear_picture()


func _button(text: String, parent: Node) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(460, 120)
	parent.add_child(button)
	return button


func _input(event: InputEvent) -> void:
	if not _active or not is_visible_in_tree():
		return
	var press := _menu_input.read(event)
	match press.get("intent", ""):
		"left", "prev_tab":
			_turn(-1)
		"right", "next_tab":
			_turn(1)
		"accept", "start":
			# A presses whichever button the mouse last pointed at, else Next.
			var focus := get_viewport().gui_get_focus_owner()
			if focus == back_button or focus == prev_button:
				(focus as Button).pressed.emit()
			else:
				_turn(1)
		_:
			return
	get_viewport().set_input_as_handled()


func _turn(by: int) -> void:
	var to := _index + by
	if to >= _slides.size():
		closed.emit()
		return
	if to < 0:
		return
	_show_slide(to)


func _show_slide(index: int) -> void:
	_index = index
	var slide: Dictionary = _slides[index]
	_title.text = slide["title"]
	var text := ""
	for line: String in slide["lines"]:
		if not text.is_empty():
			text += "\n"
		text += ButtonPrompts.bbcode(line, BODY_FONT, TEXT_COLOR)
	_body.text = "[center]%s[/center]" % text
	_counter.text = "%d / %d" % [index + 1, _slides.size()]
	prev_button.disabled = index == 0
	next_button.text = "Done" if index == _slides.size() - 1 else "Next"
	if prev_button.has_focus() and prev_button.disabled:
		next_button.grab_focus()
	_clear_picture()
	_picture = _build_picture(slide["picture"])
	_picture.custom_minimum_size = STAGE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_picture)


func _clear_picture() -> void:
	if _picture:
		_picture.queue_free()
		_picture = null
	_class_parts.clear()
	_cards.clear()
	_picture_time = 0.0
	_picture_step = -1


func _process(delta: float) -> void:
	if not _active:
		return
	_picture_time += delta
	if not _class_parts.is_empty():
		var step := int(_picture_time / CLASS_TIME)
		if step != _picture_step:
			_picture_step = step
			_show_class(step)
	elif not _cards.is_empty():
		var step := int(_picture_time / CARD_TIME) % _cards.size()
		if step != _picture_step:
			_picture_step = step
			for i in _cards.size():
				_cards[i].modulate = Color.WHITE if i == step else Color(1, 1, 1, 0.45)


# --- Pictures -------------------------------------------------------------------

func _build_picture(kind: String) -> Control:
	match kind:
		"classes":
			return _build_classes()
		"shop_kits", "shop_tools":
			var mock := ShopMock.new()
			mock.mode = "kits" if kind == "shop_kits" else "tools"
			return mock
		"mods":
			return _build_mods()
	# A scene in world pixels, scaled up by whole pixels.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = STAGE_SCALE
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var viewport := SubViewport.new()
	viewport.size = TutorialScene.SIZE
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.snap_2d_transforms_to_pixel = true
	viewport.snap_2d_vertices_to_pixel = true
	container.add_child(viewport)
	var scene := TutorialScene.new()
	scene.kind = kind
	viewport.add_child(scene)
	return container


## Class slide: one class at a time, what it keeps for the run and what can
## change, cycling through every class (and a different skin each time).
func _build_classes() -> Control:
	var root := HBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 80)

	var figure_box := VBoxContainer.new()
	figure_box.alignment = BoxContainer.ALIGNMENT_CENTER
	figure_box.add_theme_constant_override("separation", 16)
	root.add_child(figure_box)
	var figure := TextureRect.new()
	figure.custom_minimum_size = Vector2(380, 470)
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	figure_box.add_child(figure)
	var skin_label := _label("", DIM, 40)
	figure_box.add_child(skin_label)

	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 10)
	info.custom_minimum_size.x = 1400
	root.add_child(info)
	var name_label := _label("", Color.WHITE, 96)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(name_label)
	var description := _label("", DIM, 52)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(description)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 20
	info.add_child(spacer)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 70)
	info.add_child(columns)
	var kept := VBoxContainer.new()
	kept.add_theme_constant_override("separation", 12)
	kept.custom_minimum_size.x = 600
	columns.add_child(kept)
	kept.add_child(_heading("KEPT ALL RUN"))
	var gun_label := _left_label("", 52)
	kept.add_child(gun_label)
	var melee_label := _left_label("", 52)
	kept.add_child(melee_label)
	kept.add_child(_left_label("(upgraded in the shop)", 42, DIM))

	var change := VBoxContainer.new()
	change.add_theme_constant_override("separation", 10)
	columns.add_child(change)
	change.add_child(_heading("CAN CHANGE IN THE SHOP"))
	var equipment_label := _left_label("", 52, Equipment.COLOR)
	change.add_child(equipment_label)
	var bars := []
	for attribute in CharacterClasses.ATTRIBUTES:
		if not attribute["id"] in ["lives", "armor", "speed", "melee_damage", "harvesting", "engineering"]:
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 18)
		var stat_name := _left_label(attribute["name"], 44, DIM)
		stat_name.custom_minimum_size.x = 300
		line.add_child(stat_name)
		var bar: Control
		if attribute.get("hearts", false):
			bar = Hearts.new()
			bar.heart_size = 36
			bar.max_width = 340
		else:
			bar = AttributeBar.new()
			bar.track_color = Color(1, 1, 1, 0.1)
			bar.custom_minimum_size = Vector2(340, 26)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(bar)
		change.add_child(line)
		bars.append([attribute, bar])

	_class_parts = {"figure": figure, "skin": skin_label, "name": name_label,
		"description": description, "gun": gun_label, "melee": melee_label,
		"equipment": equipment_label, "bars": bars}
	return root


func _show_class(step: int) -> void:
	var characters := Global.CHARACTERS.filter(func(c): return not c.get("sandbox", false))
	var character: Dictionary = characters[step % characters.size()]
	var class_id: String = character["class"]
	var data: Dictionary = CharacterClasses.CLASSES[class_id]
	var skin := step % PlayerSkins.count()
	var parts := _class_parts
	parts["figure"].texture = PlayerSkins.cropped_texture(skin)
	parts["figure"].material = PlayerSprite.make_material(character["color"])
	parts["skin"].text = "Skin: %s" % PlayerSkins.get_skin(skin)["name"]
	parts["name"].text = data["name"]
	parts["name"].add_theme_color_override("font_color", character["color"])
	parts["description"].text = data["description"]
	parts["gun"].text = "Gun:  %s" % Guns.get_gun(data["gun"]).get("name", "?")
	parts["melee"].text = "Melee:  %s" % Melee.get_weapon(data["melee"]).get("name", "?")
	var equipment := Equipment.find(data.get("equipment", ""))
	parts["equipment"].text = "Equipment:  %s" % equipment.get("name", "none")
	var attributes: Dictionary = data["attributes"]
	for pair in parts["bars"]:
		var value: int = attributes.get(pair[0]["id"], 0)
		if pair[0].get("hearts", false):
			pair[1].max_health = value * CharacterClasses.HALVES_PER_HEART
			pair[1].health = value * CharacterClasses.HALVES_PER_HEART
		else:
			pair[1].value = value


## Class Mod slide: a Sniper's first three cards, the pick moving along them.
func _build_mods() -> Control:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 30)
	root.add_child(_label("A Sniper's Class Mod cards", DIM, 44))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 50)
	root.add_child(row)
	var branches: Array = ClassMod.TREES.get("sniper", {}).get("gun", [])
	for i in mini(3, branches.size()):
		var branch: Dictionary = branches[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", StonePanelStyle.make(40))
		card.custom_minimum_size = Vector2(600, 460)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 14)
		card.add_child(box)
		box.add_child(_label(branch["name"], Color(1, 0.86, 0.5), 64))
		box.add_child(_label("Stage 1 of 3", DIM, 36))
		var text := _label(branch["stages"][0]["text"], TEXT_COLOR, 42)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 520
		box.add_child(text)
		row.add_child(card)
		_cards.append(card)
	root.add_child(ButtonPrompts.label("{X} see all 3 stages     {A} pick", DIM, 40))
	return root


func _heading(text: String) -> Label:
	var label := _left_label(text, 44, Color(1, 0.86, 0.5))
	return label


func _left_label(text: String, font_size: int, color := TEXT_COLOR) -> Label:
	var label := _label(text, color, font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", UiFonts.BOLD)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
