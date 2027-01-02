extends Node2D

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")
const BpIcon := preload("res://game/siege/bp_icon.gd")
const UiFonts := preload("res://game/ui/ui_fonts.gd")
const BraidPrompt := preload("res://game/braid/braid_prompt.gd")
const Revives := preload("res://game/player/revives.gd")
const MenuInput := preload("res://game/ui/menu_input.gd")

const OK_COLOR := Color(0.4, 1.0, 0.5)
const BAD_COLOR := Color(1.0, 0.35, 0.3)
const UPGRADE_COLOR := Color(1.0, 0.85, 0.3)
const DIM_COLOR := Color(0.75, 0.75, 0.75)
const DAMAGE_COLOR := Color(1.0, 0.72, 0.4)
const LEVELS := ["", "I", "II", "III"]
const BUTTONS := ["use", "prev", "next", "buy", "sell", "back"]
const DENIED_TIME := 0.3
const LEAVE_REACH := SiegeTuning.PLATE_REACH * 2.0
const PROMPT_OFFSET := Vector2(0, -26)
const PANEL_OFFSET := Vector2(0, -40)
const HEAD_WIDTH := 18.0
const HEAD_ROOM := 30.0
# Under the gun, clear of most of what comes at it.
const MANNED_OFFSET := Vector2(0, 74)
const GHOST_FADE := [0.5, 0.85]
const GHOST_SPEED := 5.0

var game: Node
var states := {}


func _ready() -> void:
	z_index = 30


func state(player: Node) -> Dictionary:
	if not states.has(player):
		states[player] = {"plate": null, "pick": 0, "built": 0, "ghost": null, "focus": null, "held": {}, "tap": -1.0,
			"denied": 0.0, "ready_hold": 0.0, "ready_blocked": false, "repair_debt": 0.0, "mending": 0.0,
			"hand": 0.0, "hand_for": 1.0, "ready": false}
	return states[player]


func is_building(player: Node) -> bool:
	return state(player)["plate"] != null


func stop_building() -> void:
	for player in states:
		close(player)
		states[player]["focus"] = null
	_light_plates()
	queue_redraw()


func clear_ready() -> void:
	for p in states:
		states[p]["ready"] = false
		states[p]["ready_hold"] = 0.0


func is_ready(player: Node) -> bool:
	return state(player)["ready"]


func open(player: Node, plate: Node) -> void:
	close(player)
	var s := state(player)
	s["plate"] = plate
	s["pick"] = s["built"]
	s["focus"] = null
	s["hand"] = 0.0
	plate.user = player
	player.building = true
	_show_ghost(player)


func close(player: Node) -> void:
	var s := state(player)
	if s["plate"] == null:
		return
	if is_instance_valid(s["plate"]):
		s["plate"].user = null
	s["plate"] = null
	_man(player, null)
	s["denied"] = 0.0
	s["tap"] = -1.0
	s["ready_blocked"] = true
	_drop_ghost(s)
	if is_instance_valid(player):
		player.building = false


# On the gun they can still upgrade it, but not sell it from under themselves
# by a slip of the thumb.
func _man(player: Node, gun: Node) -> void:
	if not is_instance_valid(player) or player.mount == gun:
		return
	if gun != null or (is_instance_valid(player.mount) and player.mount.is_in_group("siege_defenses")):
		player.set_mount(gun)


func _is_manning(player: Node) -> bool:
	return is_instance_valid(player.mount) and player.mount.is_in_group("siege_defenses")


func _show_ghost(player: Node) -> void:
	var s := state(player)
	_drop_ghost(s)
	var plate: Node = s["plate"]
	if plate.defense != null:
		return
	var item: Dictionary = game.build_options(player)[s["pick"]]
	var ghost := SiegeDefenses.make(item)
	ghost.ghost = true
	ghost.game = game
	ghost.setup(item, player, 0, player.get_attribute("engineering"))
	ghost.position = plate.position
	game.add_child(ghost)
	s["ghost"] = ghost


func _drop_ghost(s: Dictionary) -> void:
	if s["ghost"] != null and is_instance_valid(s["ghost"]):
		s["ghost"].queue_free()
	s["ghost"] = null


func _presses(player: Node, s: Dictionary) -> Dictionary:
	var held: Dictionary = s["held"]
	var out := {}
	for name: String in BUTTONS:
		var down := _button(player, name, held.get(name, true))
		out[name] = down and not held.get(name, true)
		held[name] = down
	return out


func _button(player: Node, name: String, was := false) -> bool:
	if player.bot:
		return false
	if player.device == Global.KEYBOARD:
		match name:
			"use":
				return player.interact_held()
			"prev":
				return Input.is_action_pressed(&"left")
			"next":
				return Input.is_action_pressed(&"right")
			"buy":
				return Input.is_physical_key_pressed(KEY_ENTER) or not _is_manning(player) \
					and (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
			"sell":
				return Input.is_physical_key_pressed(KEY_X)
			"ready":
				return Input.is_physical_key_pressed(KEY_ENTER)
			"back":
				return player.drop_held()
		return false
	var device: int = player.device
	var stick := MenuInput.STICK_RELEASE if was else MenuInput.STICK_PRESS
	match name:
		"use":
			return player.interact_held()
		"prev":
			return Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT) \
				or Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER) \
				or Input.get_joy_axis(device, JOY_AXIS_LEFT_X) <= -stick
		"next":
			return Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT) \
				or Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER) \
				or Input.get_joy_axis(device, JOY_AXIS_LEFT_X) >= stick
		"buy":
			return Input.is_joy_button_pressed(device, JOY_BUTTON_A)
		"sell":
			return Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
		"ready":
			return Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER)
		"back":
			return player.drop_held()
	return false


func _physics_process(delta: float) -> void:
	if game == null or get_tree().paused:
		return
	for player in game.all_players:
		if is_instance_valid(player):
			_update_player(player, delta)
	var breath := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * GHOST_SPEED)
	for player in states:
		var ghost: Variant = states[player]["ghost"]
		if ghost != null:
			ghost.modulate.a = lerpf(GHOST_FADE[0], GHOST_FADE[1], breath)
	_light_plates()
	queue_redraw()


func _light_plates() -> void:
	var lit := {}
	for player in states:
		var plate: Node = states[player]["focus"]
		if plate != null and plate.user == null:
			lit[plate] = true
	for plate: Node in game.plates:
		plate.lit = lit.has(plate)


func _update_player(player: Node, delta: float) -> void:
	var s := state(player)
	var pressed := _presses(player, s)
	s["denied"] = maxf(s["denied"] - delta, 0.0)
	s["focus"] = null
	if player.is_dead() or not game.can_build():
		close(player)
		s["tap"] = -1.0
		s["ready_hold"] = 0.0
		s["hand"] = 0.0
		return
	if s["plate"] != null:
		s["ready_hold"] = 0.0
		var repairing: bool = pressed["use"] and _can_repair(s["plate"].defense)
		if pressed["back"] or (pressed["use"] and not repairing) \
				or s["plate"].edge_distance(player.global_position) > LEAVE_REACH:  # Reset Position can move them.
			close(player)
		elif s["plate"].defense != null:
			var defense: Node = s["plate"].defense
			_man(player, defense if defense.takes_gunner() and game.is_wave_running() else null)
			_manage(player, s, pressed)
		else:
			_choose(player, s, pressed)
		return
	_update_ready(player, s, delta)
	_update_use(player, s, pressed["use"], delta)


func _update_ready(player: Node, s: Dictionary, delta: float) -> void:
	var down := _button(player, "ready")
	if not down:
		s["ready_blocked"] = false
	if not game.is_build_phase() or not down or s["ready_blocked"]:
		s["ready_hold"] = 0.0
		return
	s["ready_hold"] += delta
	if s["ready_hold"] >= SiegeTuning.READY_HOLD and not s["ready"]:
		s["ready"] = true
		game.player_ready_changed()


func _choose(player: Node, s: Dictionary, pressed: Dictionary) -> void:
	if s["ghost"] == null:
		_show_ghost(player)
	var step := int(pressed["next"]) - int(pressed["prev"])
	if step != 0:
		s["pick"] = posmod(s["pick"] + step, game.build_options(player).size())
		s["denied"] = 0.0
		_show_ghost(player)
	if pressed["buy"]:
		if game.try_place(player, game.build_options(player)[s["pick"]], s["plate"]):
			s["built"] = s["pick"]
			close(player)
		else:
			s["denied"] = DENIED_TIME


func _manage(player: Node, s: Dictionary, pressed: Dictionary) -> void:
	_drop_ghost(s)
	var defense: Node = s["plate"].defense
	if pressed["buy"]:
		var done: bool = game.try_rebuild(player, defense) if defense.rubble else game.try_upgrade(player, defense)
		if not done:
			s["denied"] = DENIED_TIME
	elif pressed["use"]:
		if not game.try_repair(player, defense):
			s["denied"] = DENIED_TIME
	elif pressed["sell"] and not _is_manning(player):
		game.try_sell(player, defense)
		close(player)


func _can_repair(defense: Node) -> bool:
	return defense != null and not defense.rubble and defense.missing_share() > 0.0


func _update_use(player: Node, s: Dictionary, pressed: bool, delta: float) -> void:
	var held: bool = player.interact_held()
	var plate: Node = null if _by_downed_teammate(player) else game.plate_near(player.global_position, player)
	s["focus"] = plate
	if plate == null or plate.defense == null:
		s["tap"] = -1.0
		s["hand"] = 0.0
		if plate != null and pressed:
			open(player, plate)
		return
	if pressed:
		s["tap"] = 0.0
		s["mending"] = 0.0
	if not held:
		if s["tap"] >= 0.0 and s["tap"] <= SiegeTuning.TAP_TIME and plate.user == null:
			open(player, plate)
		s["tap"] = -1.0
		s["hand"] = 0.0
		return
	if s["tap"] >= 0.0:
		s["tap"] += delta
	s["hand_for"] = SiegeTuning.REBUILD_HOLD if plate.defense.rubble else plate.defense.hand_hold()
	if s["hand_for"] == 0.0:
		s["hand"] = 0.0
		if s["tap"] > SiegeTuning.TAP_TIME:
			_repair(player, s, plate.defense, delta)
		return
	s["hand"] += delta
	if s["hand"] >= s["hand_for"]:
		s["hand"] = 0.0
		s["tap"] = -1.0
		if plate.defense.rubble:
			game.try_rebuild(player, plate.defense)
		else:
			plate.defense.lend_hand()


func _by_downed_teammate(player: Node) -> bool:
	for other in game.all_players:
		if other != player and is_instance_valid(other) and other.is_dead() and game.can_revive(other) \
				and player.global_position.distance_to(other.global_position) <= Revives.REACH:
			return true
	return false


func _repair(player: Node, s: Dictionary, target: Node, delta: float) -> void:
	if not _can_repair(target):
		return
	var rate := SiegeTuning.REPAIR_RATE * (SiegeTuning.ENGINEER_REPAIR_MULT if player.class_id == "engineer" else 1.0)
	s["mending"] += target.max_hp * rate * delta
	var points := mini(floori(s["mending"]), target.max_hp - target.hp)
	if points == 0:
		return
	# Build points are whole and a frame's mending costs a fraction of one.
	var owed: float = s["repair_debt"] + target.spent * float(points) / target.max_hp
	if not game.spend_bp(player, floori(owed)):
		s["mending"] = 0.0
		return
	s["repair_debt"] = owed - floorf(owed)
	s["mending"] -= points
	target.mend(points)


func _draw() -> void:
	if game == null:
		return
	var prompts := {}
	for player in states:
		if not is_instance_valid(player) or player.is_dead():
			continue
		var s: Dictionary = states[player]
		if s["plate"] != null:
			_draw_range(player, s)
			continue
		var focus: Node = s["focus"]
		if focus != null and focus.user == null and not prompts.has(focus):
			prompts[focus] = player.device == Global.KEYBOARD
		var at: Vector2 = player.global_position + Vector2(0, -24)
		if s["hand"] > SiegeTuning.TAP_TIME:
			BraidPrompt.draw_ring(self, at, 5.0, s["hand"] / s["hand_for"], UPGRADE_COLOR)
		if not game.is_build_phase():
			continue
		if s["ready"]:
			_text("READY", player.global_position + Vector2(0, -22), OK_COLOR)
		elif s["ready_hold"] > 0.0:
			BraidPrompt.draw_ring(self, at, 5.0, s["ready_hold"] / SiegeTuning.READY_HOLD, OK_COLOR)
	for plate: Node in prompts:
		BraidPrompt.draw_button(self, _prompt_at(plate), prompts[plate])


# Never over the face of someone standing behind the tower.
func _prompt_at(plate: Node) -> Vector2:
	var at: Vector2 = plate.global_position + (PROMPT_OFFSET if plate.defense == null else PANEL_OFFSET)
	for player in states:
		if is_instance_valid(player) and states[player]["focus"] == plate and absf(player.global_position.x - at.x) < HEAD_WIDTH \
				and player.global_position.y < plate.global_position.y:
			at.y = minf(at.y, player.global_position.y - HEAD_ROOM)
	return at


func _text(line: String, at: Vector2, color: Color) -> void:
	draw_string(UiFonts.SMALL, at + Vector2(-80, 0), line, HORIZONTAL_ALIGNMENT_CENTER, 160,
		UiFonts.WORLD_SMALL, color)


func _draw_range(player: Node, s: Dictionary) -> void:
	var plate: Node = s["plate"]
	var item := _item(player, s)
	if not item.has("range"):
		return
	var ring: Color = item["color"].lightened(0.3)
	var reach: float = plate.defense.stat("range") if plate.defense != null else float(item["range"])
	draw_arc(plate.global_position, reach, 0.0, TAU, 64, Color(ring, 0.55), 1.0)
	if item.has("min_range"):
		draw_arc(plate.global_position, float(item["min_range"]), 0.0, TAU, 48, Color(ring, 0.35), 1.0)


func _item(player: Node, s: Dictionary) -> Dictionary:
	var defense: Node = s["plate"].defense
	return defense.item if defense != null else game.build_options(player)[s["pick"]]


func _sell_text(player: Node, defense: Node) -> String:
	var back: Dictionary = game.refunds(defense)
	var text := "%s +%d" % [BpIcon.MARK, back.get(player, 0)] if back.has(player) else ""
	for payer: Node in back:
		if payer != player:
			text += "%s%s %s +%d" % ["   " if text != "" else "", payer.display_name(), BpIcon.MARK, back[payer]]
	return text


func _add_damage(lines: Array, defense: Node) -> void:
	if defense.deals_damage():
		lines.append(["Damage dealt: %d" % roundi(defense.damage_done), DAMAGE_COLOR])


func panel(player: Node) -> Dictionary:
	var s := state(player)
	if s["plate"] == null:
		return {}
	var plate: Node = s["plate"]
	var defense: Node = plate.defense
	var item := _item(player, s)
	var keyboard: bool = player.device == Global.KEYBOARD
	var buy := "Enter:" if keyboard else "{A}"
	var use := "E:" if keyboard else "{X}"
	var sell := "X:" if keyboard else "{Y}"
	var back := "Q:" if keyboard else "{B}"
	var lines: Array = []
	if defense != null and _is_manning(player):
		if defense.level < SiegeDefenses.MAX_LEVEL:
			var price := SiegeDefenses.price(item, defense.level)
			lines.append(["%s upgrade  %s %d" % [buy, BpIcon.MARK, price], OK_COLOR if game.bp_of(player) >= price else BAD_COLOR])
		lines.append(["%s get off" % back, DIM_COLOR])
		return {"at": plate.global_position + MANNED_OFFSET, "lines": lines, "arrows": false,
			"denied": s["denied"] > 0.0, "blurb": "%s: aim to fire" % item["name"]}
	if defense == null:
		var why: String = game.place_problem(player, item, plate)
		lines.append([item["name"], Color.WHITE])
		lines.append(["%s %d" % [BpIcon.MARK, item["cost"]], OK_COLOR if why == "" else BAD_COLOR])
		lines.append(["%s build    %s back" % [buy, back], DIM_COLOR] if why == "" else [why, BAD_COLOR])
	elif defense.rubble:
		var price: int = game.repair_price(defense)
		lines.append(["%s (broken)" % item["name"], Color.WHITE])
		_add_damage(lines, defense)
		lines.append(["%s rebuild  %s %d" % [buy, BpIcon.MARK, price], OK_COLOR if game.bp_of(player) >= price else BAD_COLOR])
		lines.append(["%s clear" % sell, DIM_COLOR])
	else:
		lines.append(["%s %s" % [item["name"], LEVELS[defense.level]], Color.WHITE])
		_add_damage(lines, defense)
		if defense.level >= SiegeDefenses.MAX_LEVEL:
			if not _can_repair(defense):
				lines.append(["Fully upgraded", UPGRADE_COLOR])
		else:
			var price := SiegeDefenses.price(item, defense.level)
			var what := "upgrade + repair" if _can_repair(defense) else "upgrade"
			lines.append(["%s %s  %s %d" % [buy, what, BpIcon.MARK, price], OK_COLOR if game.bp_of(player) >= price else BAD_COLOR])
		if _can_repair(defense):
			var price: int = game.repair_price(defense)
			var have: int = game.bp_of(player)
			var what := "repair"
			if have > 0 and have < price:
				what = "repair to %d%%" % floori(100.0 * game.hp_after_repair(player, defense) / defense.max_hp)
				price = have
			lines.append(["%s %s  %s %d" % [use, what, BpIcon.MARK, price], OK_COLOR if have > 0 else BAD_COLOR])
		lines.append(["%s sell  %s" % [sell, _sell_text(player, defense)], DIM_COLOR])
	return {"at": plate.global_position + PANEL_OFFSET, "lines": lines, "arrows": defense == null,
		"denied": s["denied"] > 0.0, "blurb": "%s: %s" % [item["name"], item["blurb"]]}
