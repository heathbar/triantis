extends CanvasLayer
## Between-wave shop. Every player gets their own column and browses it with
## their own controller (or the keyboard) at the same time, spending resources
## on this wave's random items (scripts/items.gd). Runs while the game is paused.
## Guns, melee weapons and equipment are sold among the items; buying one
## replaces the one the player holds. Under the items, two UPGRADE KIT rows always
## offer the player's gun (Items.tune_offer) and melee weapon
## (Items.melee_tune_offer) their next upgrade level, or a promotion to the
## next tier once fully tuned.
##
## Each column has two tabs: SHOP (the items for sale) and STATS (the player's
## attributes and current stats), plus a third, MODS (the Class Mods
## they've picked, scripts/class_mods/class_mod.gd), once they have one.
##
## Controls (per player):
##   LB / RB, Q / E     - switch between the SHOP, STATS (and MODS) tabs
##   Up / Down          - choose a row (D-pad, left stick, arrows / WS)
##   A / Enter / Space  - buy it (or an Upgrade Kit); on "READY" (or Start), ready up
##   Y / R              - re-roll: swap every unbanked item for new random
##                        ones (costs double each time this wave)
##   X                  - bank / un-bank the selected item (keeps it for next wave)
##   B / Escape         - un-ready
##
## The mouse drives the keyboard player's column: hover a row to select it,
## click to buy (or ready up / un-ready on the READY row), right-click to bank,
## click a tab to switch to it, click the re-roll line to re-roll.
##
## READY UP sits under the tabs, so it's there on every tab: on SHOP it's the
## last row; on STATS and MODS it's the only one, so A readies up.
##
## The shop closes after SHOP_TIME seconds even if not everyone is ready
## (a countdown in the top-right corner), so nobody holds the squad up.
##
## Emits `all_ready` once every player is ready (or time runs out), then
## removes itself.
##
## Looks like a market chalkboard (scripts/ui/chalk_style.gd): each column a
## slate board in a pine frame, chalk rules under the rows, a chalk box round
## the chosen row, prices written like a menu board's (chalk dot leaders to
## a resource icon and the number). Text is Pixel Operator Bold
## (FONT), which reads better at these sizes than the regular cut.

signal all_ready

const Items := preload("res://scripts/items.gd")
const Guns := preload("res://scripts/guns.gd")
const Melee := preload("res://scripts/melee.gd")
const Equipment := preload("res://scripts/equipment.gd")
const AttributeBar := preload("res://scripts/ui/attribute_bar.gd")
const PlayerStats := preload("res://scripts/ui/player_stats.gd")
const MenuInput := preload("res://scripts/ui/menu_input.gd")
const ResourceIcon := preload("res://scripts/ui/resource_icon.gd")
const ButtonPrompts := preload("res://scripts/ui/button_prompts.gd")
const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const ActTheme := preload("res://scripts/act_theme.gd")
const FitToScreen := preload("res://scripts/ui/fit_to_screen.gd")
const ChalkStyle := preload("res://scripts/ui/chalk_style.gd")
const ChalkLeader := preload("res://scripts/ui/chalk_leader.gd")
## Darkens the act's floor behind the shop (dark enough that the boards
## stand out sharply from it).
const BACKGROUND_DIM := Color(0, 0, 0, 0.85)
## Every bit of the shop's text (the SHOP title is bold anyway).
const FONT := UiFonts.BOLD

## Resource numbers on the board (the header's count, the re-roll cost):
## lighter than the resource icon's deep blue (ResourceIcon.COLOR), which
## hardly showed on the dark slate.
const RESOURCE_COLOR := Color(0.45, 0.68, 1.0)
## The SHOP title, on its plank sign: chalk white.
const TITLE_COLOR := Color(0.96, 0.95, 0.88)
const TITLE_OUTLINE := Color(0.1, 0.13, 0.12)
## Rows, tabs and MODS cards of the old flat look: other screens' READY UP
## buttons (make_ready_row) and the tutorial's shop mock-up still use them.
const ROW_BG := Color(0.12, 0.15, 0.12)
const ROW_SELECTED_BG := Color(0.22, 0.3, 0.22)
const BORDER_IDLE := Color(0.35, 0.4, 0.35)
const MUTED := Color(0.75, 0.75, 0.75)
## A row's name text (and READY UP's).
const ROW_FONT_SIZE := 44
const ROW_OUTLINE := 6
const TOO_EXPENSIVE := Color(1.0, 0.4, 0.4)
## Prices: written on the slate beside a resource icon, in the colour the
## player's own resources are (so they read as costs), red when they can't
## afford it; SOLD and MAX muted.
const PRICE_COLOR := RESOURCE_COLOR
const PRICE_TOO_EXPENSIVE := TOO_EXPENSIVE
const PRICE_MUTED := MUTED
const PRICE_FONT_SIZE := 48
## Tab names: the active one white and underlined in the player's chalk, the
## rest dimmer.
const TAB_FONT_SIZE := 48
const TAB_IDLE_COLOR := Color(0.6, 0.62, 0.6)
const BANK_COLOR := Color(1.0, 0.8, 0.25)
## Coloured chalk is paler than paint: the chosen row's chalk box is the
## player's colour this far towards white (chalk_tint).
const CHALK_LIGHTEN := 0.3
## A banked row's chalk box: gold chalk, fainter than the chosen row's.
const BANKED_RIM := Color(1.0, 0.86, 0.48, 0.75)
## A Gift from another player shows in the column's header this long
## (seconds), then fades over GIFT_FADE.
const GIFT_SHOW := 4.0
const GIFT_FADE := 0.6
const TUNE_COLOR := Color(0.55, 0.85, 1.0)
## Guns.LEVEL_BONUSES stat ids as shown in the Upgrade Kit description.
const UPGRADE_STAT_NAMES := {"fire_rate": "fire rate", "damage": "damage", "range": "range"}
## The same for Melee.LEVEL_BONUSES.
const MELEE_UPGRADE_STAT_NAMES := {"fire_rate": "swing speed", "damage": "damage", "range": "reach"}
const BUFF_COLOR := AttributeBar.POSITIVE_COLOR
const DEBUFF_COLOR := AttributeBar.NEGATIVE_COLOR
# Controller icons only: no keyboard text.
const HINT := "{LB}{RB} switch tab     {UP}{DOWN} choose     {A} buy" \
	+ "     {X} bank item     {B} un-ready"

## Seconds before the shop closes on its own. With SHOP_WARN left the screen
## flashes, and from then on the countdown is red and pops every second.
const SHOP_TIME := 60.0
const SHOP_WARN := 10.0
## The SHOP_WARN flash: a full-screen wash of this colour, fading out over
## WARN_FLASH_TIME, WARN_FLASHES times.
const WARN_FLASH_COLOR := Color(1.0, 0.25, 0.15, 0.45)
const WARN_FLASH_TIME := 0.35
const WARN_FLASHES := 2
const TIMER_COLOR := Color(0.85, 0.85, 0.85)
const TIMER_WARN_COLOR := Color(1.0, 0.4, 0.3)

enum Tab { SHOP, STATS, MODS }
const TAB_NAMES := ["SHOP", "STATS", "MODS"]
## Every tab page is at least this tall (taller if any page needs it), and
## they all share one size (see _refresh_seat), so switching never resizes
## the column.
const PAGE_HEIGHT := 870

## One per player: {"player", "tab", "cursor", "ready", "offer" (item ids),
## "sold" / "banked" (bools, one per offer slot), "price_waves" (waves-done
## each slot is priced at; see _waves_done), "rerolls" (re-rolls bought
## this wave), and UI node references}.
## Cursor rows on the SHOP tab: the offered items, the gun's and the melee
## weapon's UPGRADE KIT, then READY.
var _seats: Array[Dictionary] = []
var _menu_input := MenuInput.new()
var _hint: RichTextLabel
## Holds the shop's contents; scaled down to fit the screen (FitToScreen).
var _center: CenterContainer
var _timer_label: Label
var _time_left := SHOP_TIME
var bg: TextureRect  # the act floor behind the shop
var _done := false
## Waves played before this shop (1 for the first shop); sets item prices
## (Items.price). A banked item keeps the price from the shop it was banked
## in instead (seat "price_waves").
var _waves_done := 1
## The same for the last shop of the game, the priciest.
var _last_waves_done := 1
## Item details heights _tallest_description has measured, kept from shop to
## shop: Vector2(width, font size) -> {text: height}.
static var _measured_heights := {}


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


## `price_waves`: waves done for pricing, if not next_wave_index (Boss Rush
## prices as if the skipped waves had been played). `next_label`: what's
## next, if not just the wave number (a boss). `next_heading`: replaces the
## whole "Next: Wave N / M" line if set.
func open(players: Array[Node], next_wave_index: int, total_waves: int, price_waves := -1,
		next_label := "", next_heading := "") -> void:
	_waves_done = price_waves if price_waves >= 1 else next_wave_index
	_last_waves_done = maxi(total_waves - 1, _waves_done)
	# The current act's floor (meadow grass outside the campaign), tiled at
	# its in-game pixel size, under a dark veil.
	bg = TextureRect.new()
	bg.texture = ActTheme.environment("background", Global.MENU_GRASS)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = BACKGROUND_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit_background)
	_fit_background()

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center = center
	get_viewport().size_changed.connect(_fit_to_screen)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	center.add_child(vbox)

	# The title on a plank sign.
	var sign_board := PanelContainer.new()
	sign_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign_board.add_theme_stylebox_override("panel", ChalkStyle.make(ChalkStyle.Piece.PLAQUE, 80, 18))
	var title := _label("SHOP", TITLE_COLOR, 120, 20)
	title.add_theme_color_override("font_outline_color", TITLE_OUTLINE)
	sign_board.add_child(title)
	vbox.add_child(sign_board)
	var next := "Next: FINAL WAVE" if next_wave_index == total_waves - 1 \
		else "Next: Wave %d / %d" % [next_wave_index + 1, total_waves]
	if not next_heading.is_empty():
		next = next_heading  # Braid mode: segments, not waves.
	if not next_label.is_empty():
		next = "%s  -  %s" % [next, next_label]
	vbox.add_child(_label(next, Color(0.85, 0.85, 0.85), 60, 10))
	# The countdown sits in the top-right corner, off the columns.
	_timer_label = _label("", TIMER_COLOR, 60, 10)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_timer_label)
	_timer_label.add_theme_stylebox_override("normal", ChalkStyle.make(ChalkStyle.Piece.STRIP, 40, 14))
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	_timer_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_show_time()

	var columns := HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 40)
	vbox.add_child(columns)

	var ordered := players.duplicate()
	ordered.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	for player in ordered:
		var offer := Items.roll_offer(player)
		var sold: Array[bool] = []
		var banked: Array[bool] = []
		var slot_waves: Array[int] = []
		for id in offer:
			sold.append(false)
			var was_banked: bool = id in player.banked_items
			banked.append(was_banked)
			slot_waves.append(mini(int(player.banked_price_waves.get(id, _waves_done)), _waves_done)
				if was_banked else _waves_done)
		var seat := {
			"player": player, "tab": Tab.SHOP, "cursor": 0, "ready": false,
			"offer": offer, "sold": sold, "banked": banked, "price_waves": slot_waves,
			"rerolls": 0,
		}
		# An NPC teammate (scripts/player/player_bot.gd) buys one gun Upgrade
		# Kit or promotion a visit, when it can afford it.
		if player.bot != null:
			Items.buy_tune(player, _waves_done)
		_build_column(seat, columns)
		_seats.append(seat)
		# New kit changes the item details (and how tall they can get), so
		# they're measured again (before the refresh these signals also cause).
		for kit_changed: Signal in [player.gun_changed, player.melee_changed,
				player.equipment_changed, player.attributes_changed]:
			kit_changed.connect(func(_x) -> void: seat["measured_width"] = -1.0)
		player.resources_changed.connect(_on_player_changed.unbind(1))
		player.attributes_changed.connect(_on_player_changed.unbind(1))
		player.gun_changed.connect(_on_player_changed.unbind(1))
		player.melee_changed.connect(_on_player_changed.unbind(1))
		player.equipment_changed.connect(_on_player_changed.unbind(1))
		player.gift_received.connect(_show_gift.bind(seat))

	_hint = ButtonPrompts.label(HINT, Color(0.75, 0.75, 0.75), 44, 8)
	_hint.add_theme_font_override("normal_font", FONT)
	_hint.add_theme_stylebox_override("normal", ChalkStyle.make(ChalkStyle.Piece.STRIP, 40, 14))
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_hint)

	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_ready_up_disconnected()
	_refresh()
	# A dummy squad (scripts/net/dummy_squad.gd) is done at once (deferred:
	# whoever opened the shop is about to wait for all_ready).
	if Global.dummy_squad:
		_check_all_ready.call_deferred()


## The countdown: when it runs out, everyone is readied up and the shop closes.
func _process(delta: float) -> void:
	if _done:
		return
	# Up / down held: the cursor keeps moving (MenuInput).
	for press in _menu_input.held_repeats(delta):
		var seat := _seat_for(press["device"])
		if not seat.is_empty():
			_handle(seat, press["intent"])
	var was_left := _time_left
	_time_left = maxf(_time_left - delta, 0.0)
	_show_time()
	if was_left > SHOP_WARN and _time_left <= SHOP_WARN:
		_warn_flash()
	if _time_left <= SHOP_WARN and _time_left > 0.0 and ceili(was_left) != ceili(_time_left):
		_pop_timer(1.6 if ceili(_time_left) == int(SHOP_WARN) else 1.25)
	if _time_left <= 0.0:
		for seat in _seats:
			seat["ready"] = true
		_check_all_ready()


## The SHOP_WARN warning: the screen flashes WARN_FLASH_COLOR.
func _warn_flash() -> void:
	var wash := ColorRect.new()
	wash.color = WARN_FLASH_COLOR
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := wash.create_tween()
	for i in WARN_FLASHES:
		tween.tween_property(wash, "modulate:a", 1.0, 0.0)
		tween.tween_property(wash, "modulate:a", 0.0, WARN_FLASH_TIME)
	tween.tween_callback(wash.queue_free)


## The countdown swells to `peak` times its size and settles back.
func _pop_timer(peak: float) -> void:
	_timer_label.pivot_offset = _timer_label.size * Vector2(1.0, 0.0)
	var tween := _timer_label.create_tween()
	tween.tween_property(_timer_label, "scale", Vector2.ONE * peak, 0.08)
	tween.tween_property(_timer_label, "scale", Vector2.ONE, 0.3)


func _show_time() -> void:
	var secs := ceili(_time_left)
	var text := "Moving on in %ds" % secs
	if _timer_label.text != text:
		_timer_label.text = text
		_timer_label.add_theme_color_override("font_color",
			TIMER_WARN_COLOR if _time_left <= SHOP_WARN else TIMER_COLOR)


## Tile the floor over the whole screen at its in-game pixel size.
func _fit_background() -> void:
	var view := bg.get_viewport_rect()
	bg.scale = Vector2.ONE * Global.MENU_GRASS_SCALE
	bg.position = view.position
	bg.size = view.size / Global.MENU_GRASS_SCALE


func _input(event: InputEvent) -> void:
	if _done:
		return
	var press := _menu_input.read(event)
	if press.is_empty():
		return
	var seat := _seat_for(press["device"])
	if seat.is_empty():
		return
	get_viewport().set_input_as_handled()
	_handle(seat, press["intent"])


func _handle(seat: Dictionary, intent: String) -> void:
	var cursor: int = seat["cursor"]
	var on_shop: bool = seat["tab"] == Tab.SHOP and not seat["ready"]
	match intent:
		"prev_tab", "next_tab":
			var step := -1 if intent == "prev_tab" else 1
			seat["tab"] = posmod(seat["tab"] + step, seat["tab_labels"].size())
		"up", "down":
			if on_shop:
				var step := -1 if intent == "up" else 1
				# Stops at the top and bottom (no wrapping round).
				seat["cursor"] = clampi(cursor + step, 0, _row_count(seat) - 1)
		"accept":
			if seat["ready"]:
				pass
			elif seat["tab"] != Tab.SHOP or cursor == _ready_row(seat):
				# Off the SHOP tab, READY UP is the only row.
				seat["ready"] = true
			elif cursor == _tune_row(seat):
				_buy_tune(seat)
			elif cursor == _melee_tune_row(seat):
				_buy_melee_tune(seat)
			else:
				_buy_item(seat, cursor)
		"bank":
			if on_shop and cursor < seat["offer"].size():
				_toggle_bank(seat, cursor)
		"reroll":
			if on_shop:
				_reroll(seat)
		"start":
			seat["ready"] = true
		"back":
			seat["ready"] = false
	_refresh()
	_check_all_ready()


## SHOP tab rows: one per offered item, the two UPGRADE KITs, then READY.
func _row_count(seat: Dictionary) -> int:
	return seat["offer"].size() + 3


func _tune_row(seat: Dictionary) -> int:
	return seat["offer"].size()


func _melee_tune_row(seat: Dictionary) -> int:
	return seat["offer"].size() + 1


func _ready_row(seat: Dictionary) -> int:
	return _row_count(seat) - 1


func _buy_tune(seat: Dictionary) -> void:
	var row: PanelContainer = seat["rows"][_tune_row(seat)]
	_flash(row, Color(0.5, 1.0, 0.5) if Items.buy_tune(seat["player"], _waves_done) else Color(1.0, 0.4, 0.4))


func _buy_melee_tune(seat: Dictionary) -> void:
	var row: PanelContainer = seat["rows"][_melee_tune_row(seat)]
	_flash(row, Color(0.5, 1.0, 0.5) if Items.buy_melee_tune(seat["player"], _waves_done)
		else Color(1.0, 0.4, 0.4))


func _buy_item(seat: Dictionary, slot: int) -> void:
	var row: PanelContainer = seat["rows"][slot]
	if seat["sold"][slot] or not Items.buy(seat["player"], Items.find(seat["offer"][slot]),
			seat["price_waves"][slot]):
		_flash(row, Color(1.0, 0.4, 0.4))
		return
	seat["sold"][slot] = true
	seat["banked"][slot] = false  # bought, so no longer held for later
	_flash(row, Color(0.5, 1.0, 0.5))


## Replaces every unbanked item (bought ones too) with a new random one, not
## one already on offer. Fails, at no cost, if everything is banked or the
## player can't afford it.
func _reroll(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	var row: Control = seat["reroll"]
	var cost := Items.reroll_cost(seat["rerolls"], _waves_done, player)
	var slots: Array[int] = []
	for slot in seat["offer"].size():
		if not seat["banked"][slot]:
			slots.append(slot)
	if slots.is_empty() or player.resources < cost:
		_flash(row, Color(1.0, 0.4, 0.4))
		return
	var keep: Array[String] = []
	for slot in seat["offer"].size():
		if seat["banked"][slot]:
			keep.append(seat["offer"][slot])
	var fresh := Items.roll_random(player, slots.size(), seat["offer"])
	if fresh.size() < slots.size():
		# Not enough unseen items: allow the replaced ones back.
		fresh.append_array(Items.roll_random(player, slots.size() - fresh.size(), keep + fresh))
	player.spend_resources(cost)
	seat["rerolls"] += 1
	for i in mini(slots.size(), fresh.size()):
		seat["offer"][slots[i]] = fresh[i]
		seat["sold"][slots[i]] = false
		seat["price_waves"][slots[i]] = _waves_done
	_flash(row, Color(0.5, 1.0, 0.5))


func _toggle_bank(seat: Dictionary, slot: int) -> void:
	if seat["sold"][slot]:
		return
	seat["banked"][slot] = not seat["banked"][slot]
	_flash(seat["rows"][slot], BANK_COLOR)


## Remembers each player's banked (unsold) items for the next shop, each
## with the price it's locked at.
func _save_banks() -> void:
	for seat in _seats:
		var kept: Array[String] = []
		var locked := {}
		for slot in seat["offer"].size():
			if seat["banked"][slot] and not seat["sold"][slot]:
				kept.append(seat["offer"][slot])
				locked[seat["offer"][slot]] = seat["price_waves"][slot]
		seat["player"].banked_items = kept
		seat["player"].banked_price_waves = locked


func _check_all_ready() -> void:
	for seat in _seats:
		if not seat["ready"]:
			return
	_done = true
	_save_banks()
	all_ready.emit()
	queue_free()


func _seat_for(device: int) -> Dictionary:
	for seat in _seats:
		if seat["player"].device == device:
			return seat
	return {}


## A player whose controller is unplugged can't ready up, so don't wait on them.
func _ready_up_disconnected() -> void:
	var connected := Input.get_connected_joypads()
	for seat in _seats:
		var device: int = seat["player"].device
		if device != Global.KEYBOARD and device not in connected:
			seat["ready"] = true


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected or _done:
		return
	_menu_input.forget(device)
	_ready_up_disconnected()
	_refresh()
	_check_all_ready()


func _on_player_changed() -> void:
	if not _done:
		_refresh()


## Another player bought a Gift: "+16 from Sam" in this player's header for
## a moment (the resources are already theirs).
func _show_gift(amount: int, from: String, seat: Dictionary) -> void:
	if _done:
		return
	var label: Label = seat["gift"]
	label.text = "+%d from %s" % [amount, from]
	label.modulate.a = 1.0
	var old: Variant = seat.get("gift_tween")
	if old is Tween and old.is_valid():
		old.kill()
	var fade := label.create_tween()
	fade.tween_interval(GIFT_SHOW)
	fade.tween_property(label, "modulate:a", 0.0, GIFT_FADE)
	seat["gift_tween"] = fade
	_flash(seat["resources"], Color(0.6, 1.0, 0.6))


# --- Mouse (keyboard player's column only) ----------------------------------

func _on_row_mouse(event: InputEvent, seat: Dictionary, slot: int) -> void:
	if _done:
		return
	if event is InputEventMouseMotion:
		if not seat["ready"] and seat["cursor"] != slot:
			seat["cursor"] = slot
			_refresh()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if seat["ready"]:
				# Clicking READY! again un-readies.
				if slot == _ready_row(seat):
					_handle(seat, "back")
			else:
				seat["cursor"] = slot
				_handle(seat, "accept")
		MOUSE_BUTTON_RIGHT:
			if not seat["ready"]:
				seat["cursor"] = slot
				_handle(seat, "bank")
		_:
			return
	get_viewport().set_input_as_handled()


func _on_reroll_mouse(event: InputEvent, seat: Dictionary) -> void:
	if _done or seat["ready"] or not (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	_handle(seat, "reroll")
	get_viewport().set_input_as_handled()


func _on_tab_mouse(event: InputEvent, seat: Dictionary, tab: int) -> void:
	if _done or not (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	seat["tab"] = tab
	_refresh()
	get_viewport().set_input_as_handled()


## Clicks anywhere on `control` land on it, not its children.
func _make_clickable(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for child in control.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- UI ---------------------------------------------------------------------

func _build_column(seat: Dictionary, parent: Node) -> void:
	var player: Node = seat["player"]

	# The player's board: slate in a pine frame, rimmed in their colour.
	var style := ChalkStyle.make(ChalkStyle.Piece.PANEL, 56, 52)
	style.content_margin_bottom = 64  # clear of the eraser on the tray

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var tag := _label("P%d" % (player.player_index + 1), player.color, 80, 12)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.add_child(tag)
	# A Gift from another player, for a moment (_show_gift).
	var gift := _label("", RESOURCE_COLOR, 40, 8)
	gift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift.clip_text = true
	gift.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(gift)
	var resource_box := HBoxContainer.new()
	resource_box.add_theme_constant_override("separation", 12)
	header.add_child(resource_box)
	resource_box.add_child(ResourceIcon.new(44.0))
	var resources := _label("", RESOURCE_COLOR, 64, 10)
	resource_box.add_child(resources)

	# Tab bar: LB  [SHOP]  [STATS]  RB
	var tab_bar := HBoxContainer.new()
	tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_bar.add_theme_constant_override("separation", 12)
	vbox.add_child(tab_bar)
	tab_bar.add_child(ButtonPrompts.label("{LB}", MUTED, 34))
	var tab_labels: Array[PanelContainer] = []
	# MODS only once the player has a Class Mod (picks never change in the shop).
	var tab_count := TAB_NAMES.size() if not ClassMod.picks(player).is_empty() \
		else Tab.MODS
	for tab_name in TAB_NAMES.slice(0, tab_count):
		# The active one underlined in chalk (_refresh_seat).
		var tab_style := ChalkStyle.make(ChalkStyle.Piece.TAB, 14, 0)
		var tab_panel := PanelContainer.new()
		tab_panel.add_theme_stylebox_override("panel", tab_style)
		tab_panel.add_child(_label(tab_name, TAB_IDLE_COLOR, TAB_FONT_SIZE, ROW_OUTLINE))
		tab_bar.add_child(tab_panel)
		tab_labels.append(tab_panel)
	tab_bar.add_child(ButtonPrompts.label("{RB}", MUTED, 34))

	var shop_page := VBoxContainer.new()
	shop_page.custom_minimum_size.y = PAGE_HEIGHT
	shop_page.add_theme_constant_override("separation", 16)
	vbox.add_child(shop_page)
	var stats_page := VBoxContainer.new()
	stats_page.custom_minimum_size.y = PAGE_HEIGHT
	stats_page.add_theme_constant_override("separation", 16)
	vbox.add_child(stats_page)
	var mods_page := VBoxContainer.new()
	mods_page.custom_minimum_size.y = PAGE_HEIGHT
	mods_page.add_theme_constant_override("separation", 24)
	vbox.add_child(mods_page)
	_build_mods_page(seat, mods_page)

	# --- SHOP page: items, their details, READY.
	var rows: Array[PanelContainer] = []
	var names: Array[Label] = []
	var tags: Array[Label] = []
	var costs: Array[Label] = []
	for slot in seat["offer"].size() + 3:
		var r := _build_row(shop_page)
		rows.append(r[0])
		names.append(r[1])
		tags.append(r[2])
		costs.append(r[3])
	# The READY row has no tag or price, so its text centres on the whole row.
	names[-1].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tags[-1].hide()
	costs[-1].get_parent().hide()
	# Under the items: what a re-roll costs (Y, or click it).
	var reroll := HBoxContainer.new()
	reroll.alignment = BoxContainer.ALIGNMENT_END
	reroll.add_theme_constant_override("separation", 10)
	shop_page.add_child(reroll)
	var reroll_text := "Re-roll" if player.device == Global.KEYBOARD else "{Y} Re-roll"
	var reroll_label := ButtonPrompts.label(reroll_text, MUTED, 36, 6)
	reroll_label.add_theme_font_override("normal_font", FONT)
	reroll.add_child(reroll_label)
	reroll.add_child(ResourceIcon.new(26.0))
	var reroll_cost := _label("", RESOURCE_COLOR, 36, 6)
	reroll.add_child(reroll_cost)
	# The re-roll line belongs to the items, so it goes above the UPGRADE KITs.
	shop_page.move_child(reroll, rows[_tune_row(seat)].get_index())
	var description := RichTextLabel.new()
	description.bbcode_enabled = true
	# Not fit_content: its height is set (_refresh_seat) to fit the tallest
	# details, and a wrapping label measured while hidden would be far too tall.
	description.fit_content = false
	description.scroll_active = false
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	description.add_theme_font_size_override("normal_font_size", 38)
	description.add_theme_font_override("normal_font", FONT)
	description.add_theme_color_override("default_color", MUTED)
	shop_page.add_child(description)
	# READY sits under the pages, so every tab has it.
	shop_page.remove_child(rows[-1])
	vbox.add_child(rows[-1])

	# --- STATS page: attribute bars, then the stats they produce.
	var stats := PlayerStats.new()
	stats.framed = false
	stats.show_header = false
	stats.font = FONT
	stats_page.add_child(stats)

	if player.device == Global.KEYBOARD:
		for slot in rows.size():
			_make_clickable(rows[slot])
			rows[slot].gui_input.connect(_on_row_mouse.bind(seat, slot))
		for t in tab_labels.size():
			_make_clickable(tab_labels[t])
			tab_labels[t].gui_input.connect(_on_tab_mouse.bind(seat, t))
		_make_clickable(reroll)
		reroll.gui_input.connect(_on_reroll_mouse.bind(seat))

	seat.merge({
		"style": style, "resources": resources, "gift": gift, "tab_labels": tab_labels,
		"shop_page": shop_page, "stats_page": stats_page, "mods_page": mods_page,
		"rows": rows, "names": names, "tags": tags, "costs": costs, "description": description,
		"reroll": reroll, "reroll_cost": reroll_cost,
		"stats": stats,
	})


## Inner margin of a MODS page card.
const MOD_CARD_MARGIN := 18


## MODS page: one card per Class Mod `player` has, at the stage they've
## reached. Their texts wrap, so _refresh_seat sets their heights (a
## wrapping label measured while its page is hidden would be far too tall).
func _build_mods_page(seat: Dictionary, page: VBoxContainer) -> void:
	var player: Node = seat["player"]
	seat["mod_kinds"] = []
	seat["mod_texts"] = []
	for a in ClassMod.actives(player):
		var card := {"slot": a["slot"], "branch": a["branch"], "level": a["level"]}
		var gun: bool = a["slot"] == "gun"
		var style := ChalkStyle.make(ChalkStyle.Piece.ROW, MOD_CARD_MARGIN, MOD_CARD_MARGIN)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", style)
		page.add_child(panel)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 4)
		panel.add_child(inner)
		var kind := _label("", ClassMod.GUN_COLOR if gun else ClassMod.MELEE_COLOR, 30, 5)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		inner.add_child(kind)
		seat["mod_kinds"].append([kind, gun])
		var title := _label(ClassMod.card_title(card), Color.WHITE, 48, 8)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		inner.add_child(title)
		var text := RichTextLabel.new()
		text.scroll_active = false
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override("normal_font_size", 34)
		text.add_theme_font_override("normal_font", FONT)
		text.add_theme_color_override("default_color", MUTED)
		text.text = ClassMod.card_text(card)
		inner.add_child(text)
		seat["mod_texts"].append(text)


## The MODS page's weapon names (they change if the player buys a weapon).
func _refresh_mods_page(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	for k in seat["mod_kinds"]:
		var weapon: Dictionary = player.gun if k[1] else player.melee
		k[0].text = "%s: %s" % ["GUN" if k[1] else "MELEE", str(weapon.get("name", "")).to_upper()]


## Gives each MODS card text the height its wrapped text needs at page
## width `width`.
func _size_mod_texts(seat: Dictionary, width: float) -> void:
	var text_width := width - 2 * MOD_CARD_MARGIN
	for text: RichTextLabel in seat["mod_texts"]:
		var measure: RichTextLabel = text.duplicate()
		measure.visible = false
		add_child(measure)
		measure.size = Vector2(text_width, 10.0)
		text.custom_minimum_size.y = ceilf(measure.get_content_height())
		measure.queue_free()


## A row's box in the shop's old flat look (unselected). Other screens' READY
## UP buttons (make_ready_row) use it; the shop's own rows (_build_row) and
## the tutorial's mock-up of them are chalk.
static func row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ROW_BG
	style.set_border_width_all(4)
	style.border_color = ROW_BG
	style.set_corner_radius_all(12)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


## A READY UP button in the shop's old flat look, for other screens (the
## Class Mod picker): returns [row, label]. Restyle it with style_ready_row().
static func make_ready_row() -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", row_style())
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", ROW_OUTLINE)
	row.add_child(label)
	style_ready_row(row, label, false, false, Color.WHITE)
	return [row, label]


## Styles a make_ready_row() button: highlighted (player-colour border) when
## the cursor is on it, "READY!" in the player's colour once ready.
static func style_ready_row(row: PanelContainer, label: Label, selected: bool, is_ready: bool,
		color: Color) -> void:
	label.text = "READY!" if is_ready else "READY UP"
	label.add_theme_color_override("font_color", color if is_ready else Color.WHITE)
	var style: StyleBoxFlat = row.get_theme_stylebox("panel")
	style.bg_color = ROW_SELECTED_BG if selected else ROW_BG
	style.border_color = color if selected else ROW_BG


## A row: its name, chalk dot leaders, a tag (BANKED, LV), a resource icon
## and the price (no rule under it: the leaders already run across). Returns
## [panel, name_label, tag_label, cost_label]; set prices with _set_price.
func _build_row(parent: Node) -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", ChalkStyle.make(ChalkStyle.Piece.ITEM, 20, 8))
	parent.add_child(row)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	row.add_child(hbox)
	var name_label := _label("", Color.WHITE, ROW_FONT_SIZE, ROW_OUTLINE)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_child(ChalkLeader.new(name_label))
	hbox.add_child(name_label)
	var tag_label := _label("", BANK_COLOR, 28, 4)
	hbox.add_child(tag_label)
	# The icon hugs the number; the pair hides as one (the READY row).
	var price := HBoxContainer.new()
	price.add_theme_constant_override("separation", 8)
	hbox.add_child(price)
	price.add_child(ResourceIcon.new(26.0))
	var cost_label := _label("", PRICE_COLOR, PRICE_FONT_SIZE, ROW_OUTLINE + 2)
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_child(cost_label)
	return [row, name_label, tag_label, cost_label]


## The resource icons stand in for a currency sign, so they line up in one
## column: every price gets the width of the board's longest (the numbers
## right-aligned in it, digits under digits). Never narrower than before,
## so buying something never shifts the column.
func _align_prices(seat: Dictionary) -> void:
	var costs: Array = seat["costs"]
	var font := (costs[0] as Label).get_theme_font("font")
	var width: float = seat.get("price_width", 0.0)
	for cost_label: Label in costs:
		if cost_label.text.is_valid_int():
			width = maxf(width, font.get_string_size(cost_label.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, PRICE_FONT_SIZE).x)
	seat["price_width"] = width
	for cost_label: Label in costs:
		cost_label.custom_minimum_size.x = ceilf(width)


## `color` as coloured chalk: paler, like the chosen row's chalk box.
static func chalk_tint(color: Color) -> Color:
	return color.lerp(Color.WHITE, CHALK_LIGHTEN)


## Writes a row's price: a number gets the resource icon, words (SOLD, MAX)
## don't (_align_prices keeps the icons in line).
func _set_price(cost_label: Label, text: String, color: Color) -> void:
	cost_label.text = text
	_set_label_color(cost_label, color)
	cost_label.get_parent().get_child(0).visible = text.is_valid_int()


func _refresh() -> void:
	var ready_count := 0
	for seat in _seats:
		_refresh_seat(seat)
		if seat["ready"]:
			ready_count += 1
	if _hint:
		ButtonPrompts.set_text(_hint, HINT + "          Ready: %d / %d" % [ready_count, _seats.size()])
	# Columns can grow (pages never shrink); wrapped text settles a frame later.
	_fit_to_screen.call_deferred()


## Four players' columns are wider than the screen: shrink the shop to fit.
func _fit_to_screen() -> void:
	if _center:
		FitToScreen.fit(_center)


func _refresh_seat(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	var is_ready: bool = seat["ready"]
	seat["resources"].text = str(player.resources)
	seat["style"].rim_color = player.color if is_ready else BORDER_IDLE.lerp(player.color, 0.4)
	seat["style"].accent = chalk_tint(player.color)

	for t in seat["tab_labels"].size():
		var tab_panel: PanelContainer = seat["tab_labels"][t]
		var active: bool = t == seat["tab"]
		var tab_style: StyleBox = tab_panel.get_theme_stylebox("panel")
		tab_style.lit = active
		tab_style.tint = chalk_tint(player.color)
		_set_label_color(tab_panel.get_child(0), TITLE_COLOR if active else TAB_IDLE_COLOR)
	seat["shop_page"].visible = seat["tab"] == Tab.SHOP
	seat["stats_page"].visible = seat["tab"] == Tab.STATS
	seat["mods_page"].visible = seat["tab"] == Tab.MODS

	_refresh_shop_page(seat)
	_refresh_stats_page(seat)
	_refresh_mods_page(seat)
	# Every page shares one size, big enough for any of them, and it never
	# shrinks, so switching tabs (or buying) never resizes the column.
	var stats_size: Vector2 = seat["stats"].get_combined_minimum_size()
	var width := maxf(stats_size.x, _widest_row(seat))
	for page in ["shop_page", "mods_page"]:
		for child: Control in seat[page].get_children():
			width = maxf(width, child.get_combined_minimum_size().x)
	width = maxf(width, seat.get("page_width", 0.0))
	# The item details box is always as tall as the tallest details any row
	# could show (any item in the game, either Upgrade Kit), so moving the
	# cursor, buying or re-rolling never changes the shop's height.
	if seat.get("measured_width", -1.0) != width:
		seat["measured_width"] = width
		seat["description_height"] = maxf(seat.get("description_height", 0.0),
			_tallest_description(seat, width))
	seat["description"].custom_minimum_size.y = seat["description_height"]
	_size_mod_texts(seat, width)
	# get_minimum_size(): what a page's contents need, not its last size.
	var height := maxf(PAGE_HEIGHT, maxf(stats_size.y, seat.get("page_height", 0.0)))
	for page in ["shop_page", "stats_page", "mods_page"]:
		height = maxf(height, seat[page].get_minimum_size().y)
	seat["page_width"] = width
	seat["page_height"] = height
	var page_size := Vector2(width, height)
	seat["shop_page"].custom_minimum_size = page_size
	seat["stats_page"].custom_minimum_size = page_size
	seat["mods_page"].custom_minimum_size = page_size


## Height of the tallest item details the SHOP page could show `seat`'s
## player at this width: every item in the game (bought or not), and both
## Upgrade Kits as they stand. Measured on a hidden copy of the details box.
func _tallest_description(seat: Dictionary, width: float) -> float:
	var player: Node = seat["player"]
	var description: RichTextLabel = seat["description"]
	var texts: PackedStringArray = [_tune_description(player), _melee_tune_description(player),
		"Waiting for others..."]
	for item in Items.all():
		texts.append(_describe_item(player, item, false))
		texts.append(_describe_item(player, item, true))
	# Laying out over a hundred texts per player is what made opening the
	# shop hitch (~50 ms on a fast PC), and most read the same as last
	# shop's: only new ones are measured.
	var key := Vector2(width, description.get_theme_font_size(&"normal_font_size"))
	var known: Dictionary = _measured_heights.get(key, {})
	_measured_heights[key] = known
	var measure: RichTextLabel = null
	var tallest := 0.0
	for text in texts:
		var height: Variant = known.get(text)
		if height == null:
			if measure == null:
				measure = description.duplicate()
				measure.visible = false
				measure.fit_content = false
				measure.size_flags_vertical = Control.SIZE_FILL
				add_child(measure)
				measure.size = Vector2(width, 10.0)
			measure.text = text
			height = measure.get_content_height()
			known[text] = height
		tallest = maxf(tallest, height)
	if measure:
		measure.queue_free()
	return ceilf(tallest)


## How wide an item row must be to show the longest item name in the game
## (e.g. "Legendary Sledgehammer") untrimmed next to the highest price
## anything reaches (in the last shop). The column is
## at least this wide, so it doesn't change width from wave to wave. (A
## BANKED tag can still trim a long name.)
func _widest_row(seat: Dictionary) -> float:
	var name_label: Label = seat["names"][0]
	var font := name_label.get_theme_font("font")
	var font_size := name_label.get_theme_font_size("font_size")
	var cost: Label = seat["costs"][0]
	var longest := 0.0
	var priciest := maxf(cost.custom_minimum_size.x,
		FONT.get_string_size("SOLD", HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_FONT_SIZE).x)
	for item in Items.all():
		longest = maxf(longest, font.get_string_size(item["name"], HORIZONTAL_ALIGNMENT_LEFT,
			-1, font_size).x)
		priciest = maxf(priciest, FONT.get_string_size(str(Items.price(item, _last_waves_done, seat["player"])),
			HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE_FONT_SIZE).x)
	# Everything in the row besides the name and price: margins, border,
	# separations, the (empty) tag. The name label itself only asks for an
	# ellipsis' width.
	var rest: float = seat["rows"][0].get_combined_minimum_size().x \
		- name_label.get_combined_minimum_size().x - cost.get_combined_minimum_size().x
	return ceilf(longest + priciest + rest)


func _refresh_shop_page(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	var is_ready: bool = seat["ready"]

	for slot in seat["offer"].size():
		var item := Items.find(seat["offer"][slot])
		var name_label: Label = seat["names"][slot]
		var tag_label: Label = seat["tags"][slot]
		var cost_label: Label = seat["costs"][slot]
		var sold: bool = seat["sold"][slot]
		name_label.text = item["name"]
		name_label.add_theme_color_override("font_color",
			MUTED if sold else item.get("color", Color.WHITE))
		tag_label.text = "BANKED" if seat["banked"][slot] else ""
		name_label.get_child(0).struck = sold
		if sold:
			_set_price(cost_label, "SOLD", PRICE_MUTED)
		else:
			var price_waves: int = seat["price_waves"][slot]
			_set_price(cost_label, str(Items.price(item, price_waves, player)),
				PRICE_COLOR if Items.can_buy(player, item, price_waves) else PRICE_TOO_EXPENSIVE)

	_refresh_tune_row(seat)
	_refresh_melee_tune_row(seat)
	_align_prices(seat)

	var reroll_cost := Items.reroll_cost(seat["rerolls"], _waves_done, player)
	seat["reroll_cost"].text = str(reroll_cost)
	_set_label_color(seat["reroll_cost"],
		RESOURCE_COLOR if player.resources >= reroll_cost else TOO_EXPENSIVE)
	seat["reroll"].modulate = Color(0.45, 0.45, 0.45) if is_ready else Color.WHITE

	var ready_label: Label = seat["names"][_ready_row(seat)]
	ready_label.text = "READY!" if is_ready else "READY UP"
	ready_label.add_theme_color_override("font_color", player.color if is_ready else Color.WHITE)

	for i in seat["rows"].size():
		var style: StyleBox = seat["rows"][i].get_theme_stylebox("panel")
		var selected: bool = not is_ready and (i == seat["cursor"]
			if seat["tab"] == Tab.SHOP else i == _ready_row(seat))
		var banked: bool = i < seat["offer"].size() and seat["banked"][i]
		if selected:
			style.rim_color = chalk_tint(player.color)
		else:
			style.rim_color = BANKED_RIM if banked else Color(1, 1, 1, 0)

	var cursor: int = seat["cursor"]
	var description: RichTextLabel = seat["description"]
	if is_ready:
		description.text = "Waiting for others..."
	elif cursor < seat["offer"].size():
		description.text = _item_description(seat, cursor)
	elif cursor == _tune_row(seat):
		description.text = _tune_description(seat["player"])
	elif cursor == _melee_tune_row(seat):
		description.text = _melee_tune_description(seat["player"])
	else:
		description.text = "Done shopping"


## The gun's UPGRADE KIT row.
func _refresh_tune_row(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	var offer := Items.tune_offer(player, _waves_done)
	_show_tune_row(seat, _tune_row(seat), "Gun", offer, Guns.tier_of(offer["gun"]),
		player.gun_level, Guns.MAX_LEVEL)


## The melee weapon's UPGRADE KIT row.
func _refresh_melee_tune_row(seat: Dictionary) -> void:
	var player: Node = seat["player"]
	var offer := Items.melee_tune_offer(player, _waves_done)
	_show_tune_row(seat, _melee_tune_row(seat), "Melee", offer, Melee.tier_of(offer["weapon"]),
		player.melee_level, Melee.MAX_LEVEL)


## An UPGRADE KIT row: "<what> Upgrade Kit" (with the current level),
## "<what> tier upgrade" (a promotion, in the new tier's colour), or
## "<what> Maxed". `next_tier` is the
## rarity tier of the weapon after buying.
func _show_tune_row(seat: Dictionary, slot: int, what: String, offer: Dictionary,
		next_tier: Dictionary, level: int, max_level: int) -> void:
	var player: Node = seat["player"]
	var name_label: Label = seat["names"][slot]
	var tag_label: Label = seat["tags"][slot]
	var cost_label: Label = seat["costs"][slot]
	match offer["kind"]:
		"tune":
			name_label.text = "%s Upgrade Kit" % what
			name_label.add_theme_color_override("font_color", TUNE_COLOR)
		"promote":
			name_label.text = "%s tier upgrade" % what
			name_label.add_theme_color_override("font_color", next_tier["color"])
		_:
			name_label.text = "%s Maxed" % what
			name_label.add_theme_color_override("font_color", MUTED)
	# A promotion is a one-step tier upgrade, so it reads 0/1 rather than a
	# full "4/4" that looked like there was nothing left to buy.
	if offer["kind"] == "promote":
		tag_label.text = "LV 0/1"
	else:
		tag_label.text = "LV %d/%d" % [level, max_level]
	_set_label_color(tag_label, TUNE_COLOR)
	if offer["kind"] == "max":
		_set_price(cost_label, "MAX", PRICE_MUTED)
	else:
		_set_price(cost_label, str(offer["cost"]),
			PRICE_COLOR if player.resources >= offer["cost"] else PRICE_TOO_EXPENSIVE)


## What the UPGRADE KIT row would do to the player's gun, stats beside the
## current ones.
func _tune_description(player: Node) -> String:
	var offer := Items.tune_offer(player, _waves_done)
	var muted := MUTED.to_html(false)
	var now: Dictionary = player.gun_stats(player.gun, player.gun_level)
	var lines: PackedStringArray = []
	match offer["kind"]:
		"tune":
			var bonus: Dictionary = Guns.LEVEL_BONUSES[offer["level"] - 1]
			var parts: PackedStringArray = []
			for stat in bonus:
				parts.append("+%d%% %s" % [roundi(bonus[stat] * 100.0), UPGRADE_STAT_NAMES[stat]])
			lines.append("[color=#%s]Upgrades your %s: %s[/color]" % [
				muted, player.gun["name"], ", ".join(parts)])
			var new: Dictionary = player.gun_stats(player.gun, offer["level"])
			if bonus.has("damage"):
				lines.append(_compare("Damage", _damage_text(new), _damage_text(now),
					new["damage"], now["damage"], false))
			if bonus.has("fire_rate"):
				lines.append(_compare("Fire rate", "%.1f/s" % (1.0 / new["interval"]),
					"%.1f/s" % (1.0 / now["interval"]), 1.0 / new["interval"],
					1.0 / now["interval"], false))
			if bonus.has("range"):
				lines.append(_compare("Range", str(roundi(new["range"])), str(roundi(now["range"])),
					new["range"], now["range"], false))
		"promote":
			lines.append(_promote_line(player.gun_name(), offer["gun"]["name"],
				Guns.tier_of(offer["gun"])))
			lines.append_array(_gun_lines(player.gun_stats(offer["gun"]), now, false))
		_:
			lines.append("[color=#%s]Your %s is as good as it gets[/color]" % [
				muted, player.gun_name()])
	return "\n".join(lines)


## What the melee UPGRADE KIT row would do to the player's melee weapon,
## stats beside the current ones.
func _melee_tune_description(player: Node) -> String:
	var offer := Items.melee_tune_offer(player, _waves_done)
	var muted := MUTED.to_html(false)
	var now: Dictionary = player.melee_stats(player.melee, player.melee_level)
	var lines: PackedStringArray = []
	match offer["kind"]:
		"tune":
			var bonus: Dictionary = Melee.LEVEL_BONUSES[offer["level"] - 1]
			var parts: PackedStringArray = []
			for stat in bonus:
				parts.append("+%d%% %s" % [roundi(bonus[stat] * 100.0), MELEE_UPGRADE_STAT_NAMES[stat]])
			lines.append("[color=#%s]Upgrades your %s: %s[/color]" % [
				muted, player.melee["name"], ", ".join(parts)])
			var new: Dictionary = player.melee_stats(player.melee, offer["level"])
			if bonus.has("damage"):
				lines.append(_compare("Melee dmg", str(new["damage"]), str(now["damage"]),
					new["damage"], now["damage"], false))
			if bonus.has("fire_rate"):
				lines.append(_compare("Swings", "%.1f/s" % (1.0 / new["interval"]),
					"%.1f/s" % (1.0 / now["interval"]), 1.0 / new["interval"],
					1.0 / now["interval"], false))
			if bonus.has("range"):
				lines.append(_compare("Reach", str(roundi(new["range"])), str(roundi(now["range"])),
					new["range"], now["range"], false))
		"promote":
			lines.append(_promote_line(player.melee_name(), offer["weapon"]["name"],
				Melee.tier_of(offer["weapon"])))
			lines.append_array(_melee_lines(player.melee_stats(offer["weapon"]), now, false))
		_:
			lines.append("[color=#%s]Your %s is as good as it gets[/color]" % [
				muted, player.melee_name()])
	return "\n".join(lines)


## The first line of a tier upgrade's description: which tier the weapon
## goes up to (in that tier's colour) and what it becomes.
func _promote_line(now_name: String, new_name: String, tier: Dictionary) -> String:
	var muted := MUTED.to_html(false)
	return "[color=#%s]Upgrades your %s to [/color][color=#%s]%s[/color][color=#%s] tier: it becomes a %s[/color]" % [
		muted, now_name, tier["color"].to_html(false), tier["name"], muted, new_name]


## The item's effects, one per line: buffs in green, then debuffs in red.
func _item_description(seat: Dictionary, slot: int) -> String:
	var item := Items.find(seat["offer"][slot])
	return _describe_item(seat["player"], item, seat["sold"][slot],
		Items.price(item, seat["price_waves"][slot], seat["player"]))


## `paid`: what it costs in this slot (a Gift says what everyone gets); -1
## for the priciest it can be (when measuring).
func _describe_item(player: Node, item: Dictionary, sold: bool, paid := -1) -> String:
	var buff := BUFF_COLOR.to_html(false)
	var lines: PackedStringArray = []
	if sold:
		lines.append("[color=#%s]Bought[/color]" % MUTED.to_html(false))
	if Items.is_equipment(item):
		lines.append_array(_equipment_description(player, item, sold))
	if item.get("id", "") == "vampire_fangs":
		lines.append("[color=#%s]%s[/color]" % [buff, Items.fang_blurb(player, sold)])
	elif item.get("id", "") == "gift":
		if paid < 0:
			paid = Items.price(item, _last_waves_done, player)
		lines.append("[color=#%s]%s[/color]" % [buff, Items.gift_blurb(player, paid)])
	elif item.has("blurb"):
		lines.append("[color=#%s]%s[/color]" % [buff, item["blurb"]])
	for effect in Items.effects_in_order(item):
		var delta: int = effect[1]
		# What it would really add, past the -100 / +100 caps (once bought,
		# what it said).
		if not sold:
			delta = Items.effective_delta(player, effect[0]["id"], delta)
		var color := BUFF_COLOR if delta > 0 else (DEBUFF_COLOR if delta < 0 else MUTED)
		lines.append("[color=#%s]%s %+d[/color]" % [color.to_html(false), effect[0]["name"], delta])
	return "\n".join(lines)


## Damage, fire rate, range and knockback of gun stats `new` beside `now`.
func _gun_lines(new: Dictionary, now: Dictionary, sold: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append(_compare("Damage", _damage_text(new), _damage_text(now),
		new["damage"] * new["pellets"], now["damage"] * now["pellets"], sold))
	lines.append(_compare("Fire rate", "%.1f/s" % (1.0 / new["interval"]),
		"%.1f/s" % (1.0 / now["interval"]), 1.0 / new["interval"], 1.0 / now["interval"], sold))
	lines.append(_compare("Range", str(roundi(new["range"])), str(roundi(now["range"])),
		new["range"], now["range"], sold))
	lines.append(_compare("Knockback",
		PlayerStats.damage_text(roundi(new["knockback"]), new["pellets"]),
		PlayerStats.damage_text(roundi(now["knockback"]), now["pellets"]),
		new["knockback"] * new["pellets"], now["knockback"] * now["pellets"], sold))
	if new["overheat"] > 0.0:
		lines.append("[color=#%s]Overheats after %.0fs of non-stop fire[/color]" % [
			MUTED.to_html(false), new["overheat"]])
	if new["recoil"] > 0.0:
		lines.append("[color=#%s]Recoil pushes you back[/color]" % MUTED.to_html(false))
	if new["overkill"]:
		lines.append("[color=#%s]Kills carry leftover damage into the next enemy[/color]" % MUTED.to_html(false))
	return lines


## Damage, reach, arc and knockback of melee stats `new` beside `now`.
func _melee_lines(new: Dictionary, now: Dictionary, sold: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append(_compare("Melee dmg", str(new["damage"]), str(now["damage"]),
		new["damage"], now["damage"], sold))
	lines.append(_compare("Reach", str(roundi(new["range"])), str(roundi(now["range"])),
		new["range"], now["range"], sold))
	lines.append(_compare("Swing", "%d°" % roundi(rad_to_deg(new["arc"])),
		"%d°" % roundi(rad_to_deg(now["arc"])), new["arc"], now["arc"], sold))
	lines.append(_compare("Knockback", str(roundi(new["knockback"])),
		str(roundi(now["knockback"])), new["knockback"], now["knockback"], sold))
	return lines


## What a piece of equipment does, then its numbers in the player's hands
## (engineering changes them).
func _equipment_description(player: Node, item: Dictionary, sold: bool) -> PackedStringArray:
	var equipment := Equipment.find(item["equipment"])
	var muted := MUTED.to_html(false)
	var lines: PackedStringArray = []
	var key := "" if player.device == Global.KEYBOARD \
		else " " + ButtonPrompts.bbcode("{LT}", 38, MUTED)
	var header := "Equipment" + key
	if not sold and player.has_equipment():
		header += ", replaces %s" % player.equipment["name"]
	lines.append("[color=#%s]%s[/color]" % [muted, header])
	lines.append(equipment["blurb"])
	lines.append_array(Equipment.describe(equipment, player.get_attribute("engineering"),
		player.wave_enemy_health, player.equipment_tuning))
	return lines


## "Name  new  (now old)", coloured by whether new beats old. Just "Name  new"
## once bought (it's the held gun then).
func _compare(stat: String, new_text: String, old_text: String,
		new_value: float, old_value: float, sold: bool) -> String:
	if sold:
		return "%s  %s" % [stat, new_text]
	var color := MUTED
	if new_value > old_value:
		color = BUFF_COLOR
	elif new_value < old_value:
		color = DEBUFF_COLOR
	return "[color=#%s]%s  %s[/color]  [color=#%s](now %s)[/color]" % [
		color.to_html(false), stat, new_text, MUTED.to_html(false), old_text]


## Damage per projectile, with the count if the gun fires several.
func _damage_text(stats: Dictionary) -> String:
	return PlayerStats.damage_text(stats["damage"], stats["pellets"])


func _refresh_stats_page(seat: Dictionary) -> void:
	seat["stats"].show_stats(PlayerStats.snapshot(seat["player"]))


func _flash(row: Control, color: Color) -> void:
	row.modulate = color
	create_tween().tween_property(row, "modulate", Color.WHITE, 0.25)


func _set_label_color(label: Label, color: Color) -> void:
	label.add_theme_color_override("font_color", color)


func _label(text: String, color: Color, font_size: int, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiFonts.apply(label, font_size)
	label.add_theme_font_override("font", FONT)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", outline)
	return label
