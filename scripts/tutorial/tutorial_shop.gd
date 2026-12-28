extends "res://scripts/ui/shop.gd"
## The tutorial's shop (scripts/tutorial/lessons/shop.gd): the real one, with
## a short list at the top of each player's board of things to try in it,
## ticked off as they do them. Everyone gets enough resources to do them all.
##
## READY UP with something left on the list asks first; pressed again, it
## skips the rest. The countdown only starts once somebody's ready.

## id -> what to do, with its button on a controller and on the keyboard.
const LIST := {
	"kit": ["Buy an Upgrade Kit", "{A}", "Enter"],
	"reroll": ["Re-roll the items", "{Y}", "R"],
	"bank": ["Bank an item", "{X}", "X"],
	"stats": ["Look at your STATS", "{RB}", "E"],
}
## Everyone has at least this many resources to start with.
const POCKET_MONEY := 40
const LIST_FONT := 38
const TICK_COLOR := Color(0.45, 0.95, 0.45)


## Seat -> {id: its Line}.
var _lists := {}
## Seat -> pressed READY UP with something left on the list: again means it.
var _sure := {}


## One thing on a list: a chalk box, ticked once it's done, and its words.
class Line extends HBoxContainer:
	const BOX := 30.0
	var ticked := false
	var _box := Control.new()

	func _init(words: RichTextLabel) -> void:
		add_theme_constant_override("separation", 16)
		_box.custom_minimum_size = Vector2(BOX, BOX)
		_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_box.draw.connect(_draw_box)
		add_child(_box)
		add_child(words)

	func tick() -> void:
		if ticked:
			return
		ticked = true
		_box.queue_redraw()
		modulate = TICK_COLOR
		create_tween().tween_property(self, "modulate", Color(1, 1, 1, 0.55), 0.6)

	func _draw_box() -> void:
		_box.draw_rect(Rect2(Vector2.ZERO, Vector2(BOX, BOX)), Color(1, 1, 1, 0.8), false, 4.0)
		if ticked:
			_box.draw_polyline(PackedVector2Array([Vector2(5, 14), Vector2(13, 24), Vector2(33, -5)]),
				TICK_COLOR, 7.0)


func open(players: Array[Node], next_wave_index: int, total_waves: int, price_waves := -1,
		next_label := "", next_heading := "") -> void:
	for player in players:
		if player.resources < POCKET_MONEY:
			player.add_resources(POCKET_MONEY - player.resources)
	super(players, next_wave_index, total_waves, price_waves, next_label, next_heading)
	# (The lists need the room: with this too the boards would be shrunk to fit
	# the screen, and their letters blur.)
	_next_label.hide()
	for seat in _seats:
		_top_up(seat)


func _build_column(seat: Seat, parent: Node) -> void:
	super(seat, parent)
	var board: VBoxContainer = parent.get_child(-1).get_child(0)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	board.add_child(list)
	board.move_child(list, 1)  # under the header
	_lists[seat] = {}
	for id: String in LIST:
		var entry: Array = LIST[id]
		var words: String = "%s  %s" % [entry[1], entry[0]]
		if seat.player.device == Global.KEYBOARD:
			words = "%s  (%s)" % [entry[0], entry[2]]
		var label := ButtonPrompts.label(words, TITLE_COLOR, LIST_FONT, 6)
		label.add_theme_font_override("normal_font", FONT)
		_lists[seat][id] = Line.new(label)
		list.add_child(_lists[seat][id])


func _process(delta: float) -> void:
	var waiting := not _seats.any(func(seat: Seat) -> bool: return seat.ready)
	if waiting:
		_time_left = SHOP_TIME + delta
	super(delta)
	_timer_label.visible = not waiting


func _handle(seat: Seat, intent: String) -> void:
	var to_ready: bool = intent == "start" or (intent == "accept"
		and (seat.tab != Tab.SHOP or seat.cursor == _ready_row(seat)))
	if to_ready and not seat.ready and not _has_tried_all(seat) and not _sure.get(seat, false):
		_sure[seat] = true
		seat.tab = Tab.SHOP
		seat.cursor = _ready_row(seat)
		for line: Line in _lists[seat].values():
			if not line.ticked:
				_flash(line, BANK_COLOR)
		_refresh()
		return
	_sure[seat] = false
	var player: Node = seat.player
	var kits := [player.gun_id, player.gun_level, player.melee_id, player.melee_level]
	var rerolls := seat.rerolls
	super(seat, intent)
	if _done:
		return
	if kits != [player.gun_id, player.gun_level, player.melee_id, player.melee_level]:
		_lists[seat]["kit"].tick()
	if seat.rerolls > rerolls:
		_lists[seat]["reroll"].tick()
	if true in seat.banked:
		_lists[seat]["bank"].tick()
	if seat.tab == Tab.STATS:
		_lists[seat]["stats"].tick()
	_top_up(seat)


func _has_tried_all(seat: Seat) -> bool:
	return _lists[seat].values().all(func(line: Line) -> bool: return line.ticked)


## Whatever `seat`'s player still has to buy, they can afford.
func _top_up(seat: Seat) -> void:
	var player: Node = seat.player
	var need := 0
	if not _lists[seat]["kit"].ticked:
		need += maxi(Items.tune_offer(player, _waves_done)["cost"],
			Items.melee_tune_offer(player, _waves_done)["cost"])
	if not _lists[seat]["reroll"].ticked:
		need += Items.reroll_cost(seat.rerolls, _waves_done, player)
	if player.resources < need:
		player.add_resources(need - player.resources)


func _refresh_shop_page(seat: Seat) -> void:
	super(seat)
	if _sure.get(seat, false) and not seat.ready:
		seat.names[_ready_row(seat)].text = "SKIP THE REST?"
