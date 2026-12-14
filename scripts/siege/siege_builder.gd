extends Node2D
## Siege mode: every local player's building, repairing and readying up
## (scripts/siege/siege_game.gd owns the build points and says what's
## allowed). Drawn in the world: each building player's cursor, with what
## it would build or do there.
##
## Controller (keyboard):
##   RB (B)            build mode on / off (B also leaves it)
##   D-pad left/right (Z / C)  pick a defense
##   right stick       moves the cursor round the player (keyboard: the mouse)
##   A (left click)    build there, or upgrade the defense under the cursor
##   Y (X)             sell the defense under the cursor (clears rubble)
##   hold X (E)        repair a damaged defense or gate next to you, or
##                     rebuild rubble (not in build mode)
##   hold Y (Enter)    ready for the wave, in the build phase (not in build mode)
## In build mode the player can't shoot, swing or use equipment.

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const SiegeDefenses := preload("res://scripts/siege/siege_defenses.gd")
const UiFonts := preload("res://scripts/ui/ui_fonts.gd")

const OK_COLOR := Color(0.4, 1.0, 0.5)
const BAD_COLOR := Color(1.0, 0.35, 0.3)
const UPGRADE_COLOR := Color(1.0, 0.85, 0.3)

var game: Node
## Per player: {"building": bool, "pick": int, "cursor": Vector2, "held":
## {button name: bool}, "ready_hold": float, "repair_debt": float,
## "rebuild_hold": float, "ready": bool}.
var states := {}


func _ready() -> void:
	z_index = 30


func state(player: Node) -> Dictionary:
	if not states.has(player):
		states[player] = {"building": false, "pick": 0, "cursor": player.global_position,
			"held": {}, "ready_hold": 0.0, "repair_debt": 0.0, "rebuild_hold": 0.0, "ready": false}
	return states[player]


func is_building(player: Node) -> bool:
	return state(player)["building"]


## Leaves build mode (everyone, or just `player`).
func stop_building(player: Node = null) -> void:
	for p in states:
		if player == null or p == player:
			states[p]["building"] = false
			if is_instance_valid(p):
				p.weapons_held = false


func clear_ready() -> void:
	for p in states:
		states[p]["ready"] = false
		states[p]["ready_hold"] = 0.0


func is_ready(player: Node) -> bool:
	return state(player)["ready"]


# --- Input ------------------------------------------------------------------------

## True on the frame `name`'s button goes down for `player`.
func _pressed(player: Node, name: String, down: bool) -> bool:
	var held: Dictionary = state(player)["held"]
	var was: bool = held.get(name, false)
	held[name] = down
	return down and not was


func _button(player: Node, name: String) -> bool:
	if player.bot:
		return false
	var keyboard: bool = player.device == Global.KEYBOARD
	match name:
		"build":
			return Input.is_physical_key_pressed(KEY_B) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_RIGHT_SHOULDER)
		"prev":
			return Input.is_physical_key_pressed(KEY_Z) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_DPAD_LEFT)
		"next":
			return Input.is_physical_key_pressed(KEY_C) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_DPAD_RIGHT)
		"place":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_A)
		"sell":
			return Input.is_physical_key_pressed(KEY_X) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_Y)
		"ready":
			return Input.is_physical_key_pressed(KEY_ENTER) if keyboard \
				else Input.is_joy_button_pressed(player.device, JOY_BUTTON_Y)
		"back":
			return player.drop_held()
	return false


func _physics_process(delta: float) -> void:
	if game == null or get_tree().paused:
		return
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		defense.show_range = false
	for player in game.all_players:
		if not is_instance_valid(player):
			continue
		_update_player(player, delta)
	queue_redraw()


func _update_player(player: Node, delta: float) -> void:
	var s := state(player)
	var down: bool = player.is_dead()
	if down or not game.can_build():
		if s["building"]:
			stop_building(player)
		_pressed(player, "build", _button(player, "build"))
		if down:
			return
	if _pressed(player, "build", _button(player, "build")) and game.can_build():
		s["building"] = not s["building"]
		player.weapons_held = s["building"]
	if s["building"] and _pressed(player, "back", _button(player, "back")):
		stop_building(player)
	if s["building"]:
		_update_building(player, s)
		_pressed(player, "ready", false)
		return
	_pressed(player, "back", _button(player, "back"))
	_pressed(player, "place", _button(player, "place"))
	_pressed(player, "sell", false)
	# Ready up (build phase): hold Y.
	if game.is_build_phase() and _button(player, "ready"):
		s["ready_hold"] += delta
		if s["ready_hold"] >= SiegeTuning.READY_HOLD and not s["ready"]:
			s["ready"] = true
			game.player_ready_changed()
	else:
		s["ready_hold"] = 0.0
	_update_repair(player, s, delta)


func _update_building(player: Node, s: Dictionary) -> void:
	var count := SiegeDefenses.LIST.size()
	if _pressed(player, "prev", _button(player, "prev")):
		s["pick"] = posmod(s["pick"] - 1, count)
	if _pressed(player, "next", _button(player, "next")):
		s["pick"] = posmod(s["pick"] + 1, count)
	s["cursor"] = _cursor(player)
	var hovered: Node = game.defense_at(s["cursor"])
	if hovered:
		hovered.show_range = true
	if _pressed(player, "place", _button(player, "place")):
		if hovered:
			game.try_upgrade(player, hovered)
		else:
			game.try_place(player, SiegeDefenses.LIST[s["pick"]], s["cursor"])
	if _pressed(player, "sell", _button(player, "sell")) and hovered:
		game.try_sell(player, hovered)


## Where `player`'s build cursor is: out along their aim (the mouse for the
## keyboard player), snapped to the grid.
func _cursor(player: Node) -> Vector2:
	var at: Vector2 = player.global_position
	var aim := Vector2.ZERO
	if player.device == Global.KEYBOARD:
		var to_mouse: Vector2 = game.world_mouse_position() - at
		aim = to_mouse.limit_length(SiegeTuning.MOUSE_REACH)
	else:
		var stick := Vector2(Input.get_joy_axis(player.device, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(player.device, JOY_AXIS_RIGHT_Y))
		var dir := stick.normalized() if stick.length() > 0.3 else Vector2.from_angle(player.body.rotation)
		aim = dir * SiegeTuning.CURSOR_REACH
	var spot := at + aim
	return (spot / SiegeTuning.GRID).round() * SiegeTuning.GRID


## Hold X by a damaged defense or gate (in a wave: BP a second) or rubble.
func _update_repair(player: Node, s: Dictionary, delta: float) -> void:
	if not player.interact_held():
		s["rebuild_hold"] = 0.0
		return
	var at: Vector2 = player.global_position
	var rubble: Node = game.nearest_rubble(at, SiegeTuning.REPAIR_REACH)
	if rubble:
		s["rebuild_hold"] += delta
		if s["rebuild_hold"] >= SiegeTuning.REBUILD_HOLD:
			s["rebuild_hold"] = 0.0
			game.try_rebuild(player, rubble)
		return
	s["rebuild_hold"] = 0.0
	if not game.is_wave_running():
		return
	var target: Node = game.nearest_damaged(at, SiegeTuning.REPAIR_REACH)
	if target == null:
		return
	var rate := SiegeTuning.REPAIR_RATE * (SiegeTuning.ENGINEER_REPAIR_MULT if player.class_id == "engineer" else 1.0)
	var cost := SiegeTuning.REPAIR_BP_PER_SECOND * delta * (rate / SiegeTuning.REPAIR_RATE)
	s["repair_debt"] += cost
	if s["repair_debt"] >= 1.0:
		if not game.spend_bp(player, 1):
			s["repair_debt"] = 1.0
			return
		s["repair_debt"] -= 1.0
	target.mend(target.max_hp * rate * delta)


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	if game == null:
		return
	var font := UiFonts.SMALL
	for player in states:
		if not is_instance_valid(player) or player.is_dead():
			continue
		var s: Dictionary = states[player]
		if s["building"]:
			_draw_cursor(player, s, font)
		elif s["rebuild_hold"] > 0.0:
			var at: Vector2 = player.global_position + Vector2(0, -24)
			draw_arc(at, 5.0, -PI / 2.0, -PI / 2.0 + TAU * s["rebuild_hold"] / SiegeTuning.REBUILD_HOLD,
				24, UPGRADE_COLOR, 2.0)
		if game.is_build_phase() and not s["building"]:
			var label := "READY" if s["ready"] else ""
			if s["ready_hold"] > 0.0 and not s["ready"]:
				var at: Vector2 = player.global_position + Vector2(0, -24)
				draw_arc(at, 5.0, -PI / 2.0, -PI / 2.0 + TAU * s["ready_hold"] / SiegeTuning.READY_HOLD,
					24, OK_COLOR, 2.0)
			if label != "":
				draw_string(font, player.global_position + Vector2(-20, -22), label,
					HORIZONTAL_ALIGNMENT_CENTER, 40, UiFonts.WORLD_SMALL, OK_COLOR)


func _draw_cursor(player: Node, s: Dictionary, font: Font) -> void:
	var at: Vector2 = s["cursor"]
	var half := Vector2.ONE * SiegeTuning.FOOTPRINT / 2.0
	var hovered: Node = game.defense_at(at)
	var text := ""
	var color := OK_COLOR
	if hovered:
		var r: Rect2 = hovered.rect()
		if hovered.rubble:
			text = "Y: clear"
			color = BAD_COLOR
		elif hovered.level >= SiegeDefenses.MAX_LEVEL:
			text = "MAX  Y: sell %d" % game.sell_value(hovered)
			color = UPGRADE_COLOR
		else:
			var price := SiegeDefenses.price(hovered.item, hovered.level)
			text = "A: up %d  Y: %d" % [price, game.sell_value(hovered)]
			color = UPGRADE_COLOR if game.bp_of(player) >= price else BAD_COLOR
		draw_rect(r.grow(1.0), color, false, 1.0)
	else:
		var item: Dictionary = SiegeDefenses.LIST[s["pick"]]
		var why: String = game.place_problem(player, item, at)
		color = OK_COLOR if why == "" else BAD_COLOR
		var r := Rect2(at - half, half * 2.0)
		draw_rect(r, Color(item["color"], 0.45))
		draw_rect(r, color, false, 1.0)
		if item.has("range"):
			draw_arc(at, float(item["range"]), 0.0, TAU, 64, Color(item["color"], 0.3), 1.0)
		text = "%s %d" % [item["name"], item["cost"]] if why == "" else why
	draw_line(player.global_position, at, Color(color, 0.35), 1.0)
	draw_string(font, at + Vector2(-60, -half.y - 4), text, HORIZONTAL_ALIGNMENT_CENTER, 120,
		UiFonts.WORLD_SMALL, color)
