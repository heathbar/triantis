extends RefCounted
## Plays the tutorial (scripts/tutorial/) as one player on a made-up
## controller, for test_tutorial.gd: reads its cards, does its lessons and
## walks on, through the same input events a real controller sends. Call
## think() every physics frame.

const LessonCard := preload("res://scripts/tutorial/lesson_card.gd")
const TutorialShop := preload("res://scripts/tutorial/tutorial_shop.gd")
const ClassModPicker := preload("res://scripts/class_mods/class_mod_picker.gd")

## Frames between two button presses on a menu.
const TAP_EVERY := 12
## Physics frames between looking for a way round things again.
const REPLAN := 12
## Where the first slot with a fence starts (world x).
const FENCE_X := 3328.0

var game: Node
var player: Node2D
var device := 0
## What it presses on the shop's board, one after the other.
var shopping: Array = []

## Buttons and axes as last sent, so only changes are.
var _buttons := {}
var _axes := {}
var _tapped := -1
var _frames := 0
var _path: Array[Vector2] = []
var _goal := Vector2.INF


func _init(of_game: Node, of_player: Node2D) -> void:
	game = of_game
	player = of_player
	device = player.device
	var kit_row: int = 4  # (Items.OFFER_COUNT items, then the kits)
	shopping = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]
	for i in kit_row:
		shopping.append(JOY_BUTTON_DPAD_DOWN)
	shopping += [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]


func think() -> void:
	_frames += 1
	if _tapped >= 0:
		button(_tapped, false)
		_tapped = -1
	var menu := _menu()
	if menu:
		_let_go()
		if _frames % TAP_EVERY == 0:
			_use_menu(menu)
		return
	if game.get_tree().paused or player.is_dead():
		_let_go()
		return
	var lesson: Node = game.lesson
	if lesson == null:
		_let_go()
	elif not lesson.running:
		_let_go()
		walk(game.level.lane_point(0, game.level.progress(player.global_position) + 120.0))
	else:
		var lesson_name: String = lesson.get_script().resource_path.get_file().get_basename()
		call("_do_" + lesson_name, lesson)


## Lets go of everything.
func stop() -> void:
	_let_go()
	for b: int in _buttons:
		button(b, false)


# --- Menus ----------------------------------------------------------------------------

func _menu() -> Node:
	var found: Node = null
	for child in game.get_children():
		if child is LessonCard:
			return child
		if child is TutorialShop or child is ClassModPicker:
			found = child
			_plug_in(child)
	return found


## The shop and the Class Mods don't wait for a player whose controller isn't
## plugged in, and ours isn't really: takes that back, once.
func _plug_in(menu: Node) -> void:
	if menu.has_meta("plugged_in_%d" % device):
		return
	menu.set_meta("plugged_in_%d" % device, true)
	for seat: Variant in menu._seats:
		if seat["player"] == player:
			seat["ready"] = false
			if menu is ClassModPicker:
				seat["selected"] = -1
	menu._refresh()


func _use_menu(menu: Node) -> void:
	if menu is LessonCard:
		if not menu._closing:
			tap(JOY_BUTTON_A)
	elif menu is TutorialShop:
		if not shopping.is_empty():
			tap(shopping.pop_front())
	else:
		# The first card, then Start.
		var seat: Dictionary = menu._seats.filter(func(s: Dictionary) -> bool: return s["player"] == player)[0]
		if not seat["ready"]:
			tap(JOY_BUTTON_START if seat["selected"] >= 0 else JOY_BUTTON_A)


# --- Lessons ----------------------------------------------------------------------------

func _do_move(lesson: Node) -> void:
	if lesson.has_finished(player):
		_let_go()
	else:
		walk(lesson._rings[player][lesson.done(player)])


func _do_shoot(_lesson: Node) -> void:
	_fight(false)


func _do_swing(_lesson: Node) -> void:
	_fight(true)


func _do_resources(_lesson: Node) -> void:
	var near := _nearest(game.get_tree().get_nodes_in_group("pickups"))
	if near:
		aim(Vector2.ZERO)
		walk(near.global_position)
	else:
		_fight(false)


func _do_equipment(_lesson: Node) -> void:
	_fight(false)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if player.equipment_cooldown <= 0.0 and _frames % 20 < 10 else 0.0)


func _do_checkpoint(_lesson: Node) -> void:
	aim(Vector2.ZERO)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	walk(game.level.plate_rect(game.segment, 0).get_center())


func _do_revive(lesson: Node) -> void:
	aim(Vector2.ZERO)
	if lesson.has_finished(player):
		_let_go()
		return
	var near := _nearest(lesson._mates.filter(func(mate: Node) -> bool: return mate.is_dead()))
	if near == null:
		_let_go()
		return
	var close := player.global_position.distance_to(near.global_position) < 14.0
	button(JOY_BUTTON_X, close)
	if close:
		stick(Vector2.ZERO)
	else:
		walk(near.global_position)


func _do_fences(lesson: Node) -> void:
	button(JOY_BUTTON_X, false)
	# Up to the fence, along with whoever's nearest on the other side (its two
	# panes are 64 to 256 and 288 to 480 px into the slot).
	var target := _nearest(game.get_tree().get_nodes_in_group("enemies"))
	var x: float = target.global_position.x if target else lesson.beat_from
	var spot := Vector2(clampf(x, FENCE_X + 72.0, FENCE_X + 472.0), 326.0)
	if absf(spot.x - FENCE_X - 272.0) < 24.0:
		spot.x = FENCE_X + (248.0 if spot.x < FENCE_X + 272.0 else 296.0)
	if player.global_position.distance_to(spot) > 10.0:
		walk(spot)
	else:
		stick(Vector2.ZERO)
	aim(player.global_position.direction_to(target.global_position) if target else Vector2.ZERO)


func _do_airstrike(lesson: Node) -> void:
	aim(Vector2.ZERO)
	if lesson.has_finished(player):
		# Out of the way, for the others.
		button(JOY_BUTTON_X, false)
		walk(game.level.lane_point(0, 4300.0 + 40.0 * player.player_index))
		return
	var pad: Node2D = lesson._pad
	if pad.used:
		_let_go()
		return
	var close := player.global_position.distance_to(pad.global_position) < 12.0
	button(JOY_BUTTON_X, close)
	if close:
		stick(Vector2.ZERO)
	else:
		walk(pad.global_position)


func _do_turrets(_lesson: Node) -> void:
	if player.is_mounted():
		button(JOY_BUTTON_X, false)
		stick(Vector2.ZERO)
		var target := _nearest(game.get_tree().get_nodes_in_group("enemies"))
		aim(player.mount.global_position.direction_to(target.global_position) if target else Vector2.ZERO)
		return
	aim(Vector2.ZERO)
	# One each: ours is the one with our number.
	var turrets: Array = game.level.turrets.filter(func(t: Node) -> bool: return t.lane == 0)
	var at: Vector2 = turrets[game.all_players.find(player) % turrets.size()].seat()
	if player.global_position.distance_to(at) < 12.0:
		stick(Vector2.ZERO)
		if _frames % 10 == 0:
			tap(JOY_BUTTON_X)
	else:
		button(JOY_BUTTON_X, false)
		walk(at)


func _do_class_mods(lesson: Node) -> void:
	_do_checkpoint(lesson)


func _do_tide(lesson: Node) -> void:
	_do_checkpoint(lesson)
	var target := _nearest(game.get_tree().get_nodes_in_group("enemies"))
	aim(player.global_position.direction_to(target.global_position) if target else Vector2.ZERO)


## Goes for the nearest enemy, with the gun or the melee weapon.
func _fight(melee: bool) -> void:
	var target := _nearest(game.get_tree().get_nodes_in_group("enemies"))
	if target == null:
		aim(Vector2.ZERO)
		axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		walk(game.level.lane_point(0, clampf(game.level.progress(player.global_position), 900.0, 2300.0)))
		return
	var away: float = player.global_position.distance_to(target.global_position)
	var reach: float = 22.0 if melee else minf(player.shot_speed * player.shot_lifetime * 0.8, 170.0)
	# (Not aiming on the way there: that shoots.)
	aim(player.global_position.direction_to(target.global_position) if not melee or away < 34.0 else Vector2.ZERO)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if melee and away < 34.0 else 0.0)
	if away > reach:
		walk(target.global_position)
	else:
		stick(Vector2.ZERO)


func _nearest(nodes: Array) -> Node2D:
	var best: Node2D = null
	for node: Node2D in nodes:
		if best == null or player.global_position.distance_squared_to(node.global_position) \
				< player.global_position.distance_squared_to(best.global_position):
			best = node
	return best


# --- Walking ----------------------------------------------------------------------------

## Pushes the stick towards `to`, round the walls.
func walk(to: Vector2) -> void:
	if _frames % REPLAN == 0 or _goal == Vector2.INF or _goal.distance_to(to) > 24.0:
		_goal = to
		# (Clear of the walls if it can be: a player's wider than a cell.)
		_path = _way(player.global_position, to, 2)
		if _path.is_empty():
			_path = _way(player.global_position, to, 1)
	while _path.size() > 1 and player.global_position.distance_to(_path[0]) < 9.0:
		_path.pop_front()
	var next: Vector2 = _path[0] if not _path.is_empty() else to
	if _path.size() <= 1:
		next = to
	var off := next - player.global_position
	stick(off.normalized() if off.length() > 2.0 else Vector2.ZERO)


## Cell centres from `from` to `to` over open floor with at least `room`
## clearance (BraidGrid.clearance), breadth first.
func _way(from: Vector2, to: Vector2, room: int) -> Array[Vector2]:
	var grid: RefCounted = game.level.grid
	var start: Vector2i = grid.cell_of(from)
	var end: Vector2i = grid.cell_of(game.level.nearest_open(to))
	var came := {start: start}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size() and not came.has(end):
		var c := queue[i]
		i += 1
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + step
			if not came.has(n) and grid.is_free(n) and (n == end or grid.clearance(n) >= room) \
					and n.x > mini(start.x, end.x) - 12 and n.x < maxi(start.x, end.x) + 12:
				came[n] = c
				queue.append(n)
	var out: Array[Vector2] = []
	var c := end
	while came.has(c) and c != start:
		out.push_front(grid.cell_center(c))
		c = came[c]
	return out


# --- The controller ---------------------------------------------------------------------

func stick(v: Vector2) -> void:
	axis(JOY_AXIS_LEFT_X, v.x)
	axis(JOY_AXIS_LEFT_Y, v.y)


func aim(v: Vector2) -> void:
	axis(JOY_AXIS_RIGHT_X, v.x)
	axis(JOY_AXIS_RIGHT_Y, v.y)


func axis(which: int, value: float) -> void:
	if is_equal_approx(_axes.get(which, 0.0), value):
		return
	_axes[which] = value
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)


func button(which: int, down: bool) -> void:
	if _buttons.get(which, false) == down:
		return
	_buttons[which] = down
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = which
	event.pressed = down
	event.pressure = 1.0 if down else 0.0
	Input.parse_input_event(event)


## Presses `which`, until the next frame.
func tap(which: int) -> void:
	button(which, true)
	_tapped = which


func _let_go() -> void:
	stick(Vector2.ZERO)
	aim(Vector2.ZERO)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	button(JOY_BUTTON_X, false)
