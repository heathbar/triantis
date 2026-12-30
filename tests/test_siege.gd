extends "res://tests/test_case.gd"
## Siege (scripts/siege/): the map's lanes and build plates, and building at
## them with a controller.

const SiegeMap := preload("res://scripts/siege/siege_map.gd")
const SiegeFlow := preload("res://scripts/siege/siege_flow.gd")
const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const SiegeDefenses := preload("res://scripts/siege/siege_defenses.gd")
const SiegeProgress := preload("res://scripts/siege/siege_progress.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const BpIcon := preload("res://scripts/siege/bp_icon.gd")
const ModFxCore := preload("res://scripts/class_mods/mod_fx_core.gd")
const DifficultyCurve := preload("res://scripts/waves/difficulty_curve.gd")

const TEST_PATH := "user://test_siege.cfg"
const DEVICE := 90
const CRYSTAL := Rect2(-20, -20, 40, 40)
## Enough runs to see every hub layout and kind of piece.
const SEEDS := 24

var _game: GameBase
var _real := {}


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)


func _exit_tree() -> void:
	_stop()
	release_test_profiles(TEST_PATH)


## `ranked`: with every defense unlocked.
func _start(count: int, first_device := DEVICE, ranked := true) -> void:
	for i in count:
		if ranked:
			SiegeProgress.add_xp("", i, _class_of(i), 9999)
	_real = {"players": Global.players, "game_mode": Global.game_mode, "run_seed": Global.run_seed}
	var players: Array[Dictionary] = []
	for i in count:
		players.append({"slot": i, "device": first_device if i == 0 else DEVICE + i, "character": i, "skin": i, "name": "", "profile": "",
			"bot": false})
	Global.players = players
	Global.game_mode = Global.MODE_SIEGE
	Global.run_seed = 7
	_game = (load(Global.game_scene()) as PackedScene).instantiate()
	add_child(_game)
	await _frames(3)


## The class player `i` plays in these tests.
func _class_of(i: int) -> String:
	return Global.CHARACTERS[i]["class"]


func _stop() -> void:
	if _game == null:
		return
	for i in 2:
		for button: int in [JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_Y]:
			_button(button, false, i)
		_stick(0.0, i)
	_game.free()
	_game = null
	SiegeProgress.reset_guests()
	get_tree().paused = false
	Global.players = _real["players"]
	Global.game_mode = _real["game_mode"]
	Global.run_seed = _real["run_seed"]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _button(button: int, down: bool, who := 0) -> void:
	var event := InputEventJoypadButton.new()
	event.device = DEVICE + who
	event.button_index = button as JoyButton
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stick(x: float, who := 0) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE + who
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = x
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press_key(key: int) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key as Key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(2)


func _press(button: int, who := 0) -> void:
	_button(button, true, who)
	await _frames(2)
	_button(button, false, who)
	await _frames(2)


func _player(i := 0) -> Player:
	return _game.all_players[i]


## Player `i` beside plate `plate`, touching it.
func _stand_by(plate: Node, i := 0) -> void:
	_player(i).place_at(plate.global_position + Vector2(-30, 0))
	await _frames(2)


func _picking(i := 0) -> Node:
	return _game.builder.state(_player(i))["plate"]


func _ghost(i := 0) -> Node:
	return _game.builder.state(_player(i))["ghost"]


func _options(i := 0) -> Array:
	return _game.build_options(_player(i))


func _set_bp(amount: int, i := 0) -> void:
	_game.give_bp(_player(i), amount - _game.bp_of(_player(i)))


func _defenses() -> Array:
	return get_tree().get_nodes_in_group("siege_defenses")


# --- The map ---------------------------------------------------------------------------

func test_one_lane_per_squad() -> void:
	for squads in [1, 2, 3, 4]:
		var map := SiegeMap.new()
		add_child(map)
		map.setup(3, squads)
		check_eq(map.lanes.size(), squads, "%d squads' lanes" % squads)
		map.free()
	await _start(4)
	check_eq(_game.map.lanes.size(), 1, "a local game's lanes, even with four players")
	_game._start_wave()
	check(not _game._schedule.is_empty(), "a wave to spawn")
	for entry in _game._schedule.slice(0, 12):
		_game._spawn_entry(entry)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		check_eq(_game.map.lane_at(enemy.global_position), 0, "an enemy comes in down the lane")
	_stop()


func test_plates_are_clear_ground_on_every_map() -> void:
	var kinds := {}
	var hubs := {}
	for run in SEEDS:
		var map := SiegeMap.new()
		add_child(map)
		map.setup(run, 4)
		hubs[SiegeMap.HUB_LAYOUTS.find(map.hub_blocks)] = true
		var before := []
		for act in SiegeMap.MAX_PIECES - SiegeMap.START_PIECES + 1:
			map.set_act(act)
			for i in map.lanes[0]["pieces"]:
				kinds[map.lanes[0]["kinds"][i]] = true
			var spots: Array = map.plates.map(func(p: Dictionary) -> Vector2: return p["at"])
			for at: Vector2 in before:
				check(at in spots, "run %d act %d: the plate at %s is still there" % [run, act + 1, at])
			check(spots.size() > before.size(), "run %d act %d: more plates" % [run, act + 1])
			before = spots
			var keep_off: Array = [CRYSTAL.grow(24.0)]
			for lane in map.lanes:
				keep_off.append(lane["spawn"].grow(32.0))
			for i in spots.size():
				var at: Vector2 = spots[i]
				var r := Rect2(at - Vector2(16, 16), Vector2(32, 32))
				var where := "run %d act %d, %s: plate at %s" % [run, act + 1, map.lanes[0]["kinds"], at]
				check_eq(at.posmod(16.0), Vector2.ZERO, "%s is on the grid" % where)
				for dy in 4:
					for dx in 4:
						check(map.is_floor_at(r.position + Vector2(4 + dx * 8, 4 + dy * 8)), "%s is on open floor" % where)
				for other: Rect2 in keep_off:
					check(not r.intersects(other), "%s keeps off the crystal and spawns" % where)
				for j in i:
					check(not r.intersects(Rect2(spots[j] - Vector2(16, 16), Vector2(32, 32))),
						"%s doesn't overlap the one at %s" % [where, spots[j]])
		map.free()
	check_eq(kinds.size(), SiegeMap.PIECE_KINDS.size(), "every kind of piece was tried")
	check_eq(hubs.size(), SiegeMap.HUB_LAYOUTS.size(), "every hub was tried")


## Whatever's built, enemies have a way to the crystal (through walls if need
## be); with nothing built, an open one.
func test_enemies_can_always_reach_the_crystal() -> void:
	for run in 8:
		var map := SiegeMap.new()
		add_child(map)
		map.setup(run, 1)
		map.set_act(3)
		var flow := SiegeFlow.new(map)
		var from: Vector2 = map.lanes[0]["spawn"].get_center()
		flow.rebuild(CRYSTAL)
		var open := flow.dist_at(from)
		check(open < SiegeFlow.UNREACHED, "run %d: a way in" % run)
		for spot: Dictionary in map.plates:
			flow.set_occupied(Rect2(spot["at"] - Vector2(16, 16), Vector2(32, 32)), map)
		flow.rebuild(CRYSTAL)
		check(flow.dist_at(from) < SiegeFlow.UNREACHED, "run %d: and with every plate walled" % run)
		check(flow.dist_at(from) > open, "which is further")
		map.free()


## A crowd wedged in a gap: someone getting nowhere steps aside.
func test_a_stuck_enemy_steps_aside() -> void:
	await _start(1)
	_player().place_at(Vector2(-300, 200))  # (out of its sight)
	_game._start_wave()
	_game._schedule.clear()
	_game._schedule.append({"time": 9999.0, "group": null, "elite": false, "count": 1})
	var enemy: Enemy = _game.spawn_enemy_at(load("res://scenenodethings/enemies/brute.tscn"),
		_game.map.spawn_point(0))
	enemy.set_physics_process(false)
	var targeting: RefCounted = _game.targeting
	check_eq(targeting.pick(enemy), _game.crystal, "after the crystal")
	var way: Vector2 = _game.flow.way_at(enemy.global_position)
	check_eq(targeting.steer(enemy, _game.crystal), way, "along the lane")
	targeting.advance(SiegeTuning.STUCK_TIME + 0.1)
	targeting.steer(enemy, _game.crystal)
	check(absf(way.angle_to(targeting.steer(enemy, _game.crystal))) > 1.0, "getting nowhere: another way")
	targeting.advance(SiegeTuning.NUDGE_TIME + 0.1)
	check_eq(targeting.steer(enemy, _game.crystal), way, "then on along it")
	_stop()


# --- Building ------------------------------------------------------------------------------

func test_building_at_a_plate() -> void:
	await _start(1)
	var player := _player()
	var plate: Node = _game.plates[2]
	check(_game.plates.size() >= 12, "plates down (%d)" % _game.plates.size())
	# Away from any plate X does nothing.
	player.place_at(Vector2(0, 72))
	await _press(JOY_BUTTON_X)
	check(_picking() == null, "nowhere to build in the open")
	await _stand_by(plate)
	check_eq(_game.builder.state(player)["focus"], plate, "in reach of it")
	check(plate.lit, "so it lights up")
	check(_ghost() == null, "no ghost before X")
	await _press(JOY_BUTTON_X)
	check_eq(_picking(), plate, "X opens it")
	check_eq(_ghost().kind, _options()[0]["id"], "with the first defense")
	check_eq(_ghost().global_position, plate.global_position, "on the plate")
	var panel: Dictionary = _game.builder.panel(player)
	check_eq(panel["lines"][0][0], _options()[0]["name"], "labelled")
	check_eq(panel["lines"][1][0], "%s %d" % [BpIcon.MARK, _options()[0]["cost"]], "and priced")
	check(_ghost().modulate.a < 1.0, "see-through")
	check(_defenses().is_empty(), "nothing is built yet")
	check_eq(_ghost().collision_layer, 0, "and the ghost's in nobody's way")
	# Scrolling: bumpers, D-pad, stick; round both ends. The player stands still.
	var at := player.global_position
	var count := _options().size()
	var pick := 0
	for button: int in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_SHOULDER,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		await _press(button)
		pick = posmod(pick + (1 if button in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT] else -1), count)
		check_eq(_ghost().kind, _options()[pick]["id"], "scrolled to %d" % pick)
	_stick(1.0)
	await _frames(10)
	check_eq(_ghost().kind, _options()[1]["id"], "the stick scrolls too, one a push")
	_stick(0.0)
	await _frames(2)
	check(player.global_position.distance_to(at) < 0.5, "without walking off")
	# Buying.
	await _press(JOY_BUTTON_DPAD_RIGHT)
	var item: Dictionary = _options()[2]
	var bp: int = _game.bp_of(player)
	await _press(JOY_BUTTON_A)
	check_eq(_game.bp_of(player), bp - int(item["cost"]), "A pays for it")
	await get_tree().process_frame
	check_eq(_game.siege_hud._bp[player].text, str(_game.bp_of(player)), "and the HUD shows what's left")
	check_eq(_defenses().size(), 1, "one defense")
	check_eq(plate.defense, _defenses()[0], "on the plate")
	check_eq(plate.defense.kind, item["id"], "the one that was shown")
	check(_picking() == null and _ghost() == null, "and that's that")
	check(not player.building, "free to go")
	await _frames(30)
	check_near(plate.defense.modulate.a, 1.0, "it's solid now")
	_stick(-1.0)
	await _frames(10)
	check(player.global_position.x < at.x - 5.0, "and they walk again")
	_stop()


func test_the_keyboard_player_builds_too() -> void:
	await _start(1, Global.KEYBOARD)
	var plate: Node = _game.plates[2]
	await _stand_by(plate)
	await _press_key(KEY_E)
	check_eq(_picking(), plate, "E opens it")
	await _press_key(KEY_D)
	await _press_key(KEY_RIGHT)
	await _press_key(KEY_A)
	check_eq(_ghost().kind, _options()[1]["id"], "D, right and A scroll")
	await _press_key(KEY_Q)
	check(_picking() == null, "Q backs out")
	await _press_key(KEY_E)
	await _press_key(KEY_ENTER)
	check(plate.defense != null, "Enter buys")
	check(not _game.builder.is_ready(_player()), "without readying up")
	_stop()


func test_backing_out_and_not_affording_it() -> void:
	await _start(1)
	var plate: Node = _game.plates[2]
	await _stand_by(plate)
	# A stick already pushed over as they open it doesn't scroll.
	_game.builder.state(_player())
	_stick(1.0)
	await _frames(1)
	_player().place_at(plate.global_position + Vector2(-30, 0))
	_button(JOY_BUTTON_X, true)
	await _frames(3)
	check_eq(_ghost().kind, _options()[0]["id"], "still the first one")
	_button(JOY_BUTTON_X, false)
	_stick(0.0)
	await _frames(2)
	await _press(JOY_BUTTON_B)
	check(_picking() == null and _ghost() == null, "B backs out")
	check(_defenses().is_empty(), "with nothing bought")
	_set_bp(5)
	await _press(JOY_BUTTON_X)
	await _press(JOY_BUTTON_A)
	check(_defenses().is_empty(), "too dear")
	check_eq(_game.bp_of(_player()), 5, "costs nothing")
	check_eq(_picking(), plate, "still choosing")
	_player().place_at(Vector2(0, 72))
	await _frames(2)
	check(_picking() == null, "moved away: backed out")
	_stop()


func test_a_plate_opens_on_the_last_thing_that_player_built() -> void:
	await _start(2)
	_set_bp(500)
	await _stand_by(_game.plates[2])
	await _press(JOY_BUTTON_X)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	var built: String = _game.plates[2].defense.kind
	check_eq(built, _options()[2]["id"], "built the third one")
	await _stand_by(_game.plates[3])
	await _press(JOY_BUTTON_X)
	check_eq(_ghost().kind, built, "the next plate starts there")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_X)
	check_eq(_ghost().kind, built, "only looking at another doesn't change it")
	await _press(JOY_BUTTON_B)
	_game.try_place(_player(), _options()[0], _game.plates[4])
	await _stand_by(_game.plates[4])
	await _press(JOY_BUTTON_X)
	await _press(JOY_BUTTON_A)
	check_eq(_game.plates[4].defense.level, 2, "upgraded something else")
	await _press(JOY_BUTTON_B)
	await _stand_by(_game.plates[3])
	await _press(JOY_BUTTON_X)
	check_eq(_ghost().kind, built, "which doesn't count as building")
	await _press(JOY_BUTTON_B)
	await _stand_by(_game.plates[5], 1)
	await _press(JOY_BUTTON_X, 1)
	check_eq(_ghost(1).kind, _options(1)[0]["id"], "nor does what the other player built")
	_stop()


func test_upgrade_sell_and_no_accidental_ready() -> void:
	await _start(1)
	var plate: Node = _game.plates[2]
	await _stand_by(plate)
	_set_bp(500)
	check(_game.try_place(_player(), SiegeDefenses.find("gun_turret"), plate), "a turret")
	check(not _game.try_place(_player(), SiegeDefenses.find("wall"), plate), "one to a plate")
	await _press(JOY_BUTTON_X)
	check_eq(_picking(), plate, "X opens a built plate")
	check(_ghost() == null, "with no ghost over what's there")
	await _press(JOY_BUTTON_A)
	check_eq(plate.defense.level, 2, "A upgrades it")
	await _press(JOY_BUTTON_A)
	check_eq(plate.defense.level, 3, "again")
	await _press(JOY_BUTTON_A)
	check_eq(plate.defense.level, 3, "no further")
	_button(JOY_BUTTON_Y, true)
	await _frames(60)
	check(plate.defense == null, "Y sells it")
	check_eq(_game.bp_of(_player()), 500, "for all of it, this build phase")
	check(_picking() == null, "and closes the panel")
	check(not _game.builder.is_ready(_player()), "still holding Y isn't readying up")
	_button(JOY_BUTTON_Y, false)
	await _frames(2)
	check(_game.is_build_phase(), "still building")
	_button(JOY_BUTTON_Y, true)
	await _frames(50)
	check(not _game.is_build_phase(), "holding it afresh is")
	_stop()


func test_one_player_at_a_plate() -> void:
	await _start(2)
	var plate: Node = _game.plates[2]
	await _stand_by(plate, 0)
	_player(1).place_at(plate.global_position + Vector2(-30, 20))
	await _frames(2)
	await _press(JOY_BUTTON_X, 0)
	await _press(JOY_BUTTON_X, 1)
	check_eq(_picking(0), plate, "the first has it")
	check(_picking(1) != plate, "the second doesn't")
	await _press(JOY_BUTTON_B, 0)
	await _press(JOY_BUTTON_B, 1)
	await _press(JOY_BUTTON_X, 1)
	check_eq(_picking(1), plate, "until it's free")
	# Knocked out while choosing: it's free again.
	_player(1).health = 0
	_player(1)._die(_player(1).global_position)
	await _frames(2)
	check(plate.user == null and _ghost(1) == null, "going down lets go of it")
	_stop()


func test_holding_x_repairs_and_rebuilds() -> void:
	await _start(1)
	var plate: Node = _game.plates[2]
	await _stand_by(plate)
	_player().dummy = true  # (nothing hurts them)
	_set_bp(500)
	_game.try_place(_player(), SiegeDefenses.find("wall"), plate)
	_game._start_wave()
	_game._schedule.clear()
	_game._schedule.append({"time": 9999.0, "group": null, "elite": false, "count": 1})
	var wall: Node = plate.defense
	wall.hurt(60)
	_button(JOY_BUTTON_X, true)
	await _frames(170)
	_button(JOY_BUTTON_X, false)
	await _frames(3)
	check_eq(wall.hp, wall.max_hp, "held X mends it")
	check(_picking() == null, "and doesn't open the panel")
	wall.hurt(9999)
	await _frames(2)
	check(wall.rubble, "broken")
	check_eq(plate.defense, wall, "its rubble keeps the plate")
	_button(JOY_BUTTON_X, true)
	await _frames(70)
	_button(JOY_BUTTON_X, false)
	await _frames(3)
	check(not wall.rubble, "held X rebuilds it")
	check_eq(_game.bp_of(_player()), 500 - 10 - 5 - 10, "a wall, half of it mended and a new one paid for")
	wall.hurt(9999)
	await _press(JOY_BUTTON_X)
	check_eq(_picking(), plate, "a tap opens its panel")
	await _press(JOY_BUTTON_Y)
	check(plate.defense == null, "where Y clears it")
	check(get_tree().get_nodes_in_group("siege_rubble").is_empty(), "all of it")
	_stop()


func test_defenses_last_from_act_to_act() -> void:
	await _start(1)
	_set_bp(9999)
	var before: int = _game.plates.size()
	# (The plates are the only limit: the dearest defense fits on every one.)
	for plate: Node in _game.plates:
		check(_game.try_place(_player(), SiegeDefenses.find("mortar"), plate), "a mortar on it")
	var built := _defenses().size()
	check_eq(built, before, "one on every plate")
	for act in 3:
		_game._grow_lanes()
		check(_game.plates.size() > before, "act %d brings more plates" % (act + 2))
		before = _game.plates.size()
		check_eq(_game.plates.size(), _game.map.plates.size(), "one at each of the map's spots")
	check_eq(_defenses().size(), built, "and everything built still stands")
	_stop()


# --- Waves -----------------------------------------------------------------------------------

func test_waves_are_three_times_the_standard_run() -> void:
	await _start(1)
	var standard: WaveSet = load(GameBase.DEFAULT_WAVE_SET)
	for i in _game.siege_waves.waves.size():
		var ours: WaveDefinition = _game.siege_waves.waves[i]
		var base: WaveDefinition = standard.waves[i]
		if base.is_boss_wave():
			continue
		check_eq(ours.enemy_count(1, _game.siege_waves.get_player_scaling()),
			base.enemy_count(1, standard.get_player_scaling()) * 3, "wave %d" % (i + 1))
	var dropped := [0]
	_game.child_entered_tree.connect(func(node: Node) -> void:
		if node.is_in_group("pickups") or node.has_signal("collected"):
			dropped[0] += 1)
	_game._start_wave()
	for i in 3000:
		_game._drop_resources(Vector2(0, 72), 1)
	await _frames(2)
	check(absi(dropped[0] - 1000) < 150, "but a third of the drops each (%d of 3000)" % dropped[0])
	_stop()


func test_enemies_are_three_times_as_tough_but_defenses_no_stronger() -> void:
	await _start(1)
	_game._start_wave()
	var wave: WaveDefinition = _game.current_wave()
	var scene: PackedScene = wave.enemy_groups[0].enemy_scene
	var plain: Enemy = scene.instantiate()
	var scaling: PlayerScaling = _game.siege_waves.get_player_scaling()
	var expected := plain.max_health * wave.enemy_health_multiplier * scaling.health_multiplier(1) * 3.0
	plain.free()
	var enemy: Enemy = _game.spawn_enemy_at(scene, Vector2(0, 72))
	check(absf(enemy.max_health - expected) <= 1.0, "three times the health (%d, not %.1f)" % [enemy.max_health, expected])
	check_near(_game.wave_enemy_health(), DifficultyCurve.TARGETS[0],
		"what defenses and equipment grow with is unchanged")
	_stop()


func test_only_so_many_enemies_at_once() -> void:
	await _start(1)
	_game.wave_index = 19
	_game._start_wave()
	for entry in _game._schedule:
		entry["time"] = 0.0
	var size: int = _game._wave_size
	await _frames(2)
	var out: int = _game._enemies_left()
	check(out >= SiegeTuning.MOST_ALIVE and out < SiegeTuning.MOST_ALIVE + 10, "held at the limit (%d)" % out)
	check_eq(out + _game._waiting, size, "and the rest are still to come")
	for enemy in get_tree().get_nodes_in_group("enemies").slice(0, 60):
		enemy.take_damage(999999)
	await _frames(2)
	check(_game._waiting < size - out, "as room is made")
	_stop()


func test_time_to_loot_after_the_last_enemy() -> void:
	await _start(1)
	_player().dummy = true
	_game._start_wave()
	_game._schedule.clear()
	_game._waiting = 0
	_game._wave_size = 2
	var spot: Vector2 = _game.map.spawn_point(0)
	var grunt: PackedScene = load("res://scenenodethings/enemies/brute.tscn")
	var last := [_game.spawn_enemy_at(grunt, spot), _game.spawn_enemy_at(grunt, spot)]
	await _frames(2)
	check_near(_game.wave_share_done(), 0.0, "the bar starts empty")
	last[0].take_damage(999999)
	await _frames(2)
	check_near(_game.wave_share_done(), 0.5, "half way")
	check(not _game.hud._timer_label.visible, "and there's no clock")
	last[1].take_damage(999999)
	await _frames(int(SiegeTuning.LOOT_TIME * 60.0) - 20)
	check(_game.is_wave_running(), "still running with everyone dead")
	check(_game.is_wave_cleared(), "but won")
	check_near(_game.wave_share_done(), 1.0, "the bar's full")
	_game.crystal.hurt(99999)
	check(not _game.crystal.is_dead(), "a late shot can't lose it")
	await _frames(40)
	check(not _game.is_wave_running(), "then it ends")
	_stop()


func test_the_level_shows_on_the_plate() -> void:
	await _start(1)
	_set_bp(500)
	var plate: Node = _game.plates[2]
	var looks := {plate.texture(): true}
	_game.try_place(_player(), SiegeDefenses.find("wall"), plate)
	for level in SiegeDefenses.MAX_LEVEL:
		looks[plate.texture()] = true
		_game.try_upgrade(_player(), plate.defense)
	check_eq(looks.size(), SiegeDefenses.MAX_LEVEL + 1, "a different light each level")
	plate.defense.set_rubble(true)
	check_eq(plate.texture(), plate.TEXTURE, "rubble's plate has gone out")
	_stop()


func test_damage_stays_until_someone_pays_for_it() -> void:
	await _start(1)
	var plate: Node = _game.plates[2]
	await _stand_by(plate)
	_set_bp(500)
	_game.try_place(_player(), SiegeDefenses.find("gun_turret"), plate)
	_game.try_upgrade(_player(), plate.defense)
	var turret: Node = plate.defense
	turret.hp = roundi(turret.max_hp * 0.4)
	_game._start_build_phase(45.0)
	check(turret.hp < turret.max_hp, "a new build phase mends nothing")
	check_eq(_game.refunds(turret)[_player()], roundi(60 * SiegeTuning.SELL_SHARE * turret.hp / turret.max_hp), "it sells for what's left of it")
	_set_bp(100)
	await _press(JOY_BUTTON_X)
	var text := str(_game.builder.panel(_player())["lines"])
	check("upgrade" in text and "repair" in text, "both are on offer")
	await _press(JOY_BUTTON_X)
	check_eq(turret.hp, turret.max_hp, "X mends all of it")
	check_eq(_game.bp_of(_player()), 100 - 36, "for the missing share of everything spent on it")
	check_eq(_picking(), plate, "and the panel stays, to upgrade")
	check(not "repair" in str(_game.builder.panel(_player())["lines"]), "nothing left to repair")
	await _press(JOY_BUTTON_X)
	check(_picking() == null, "so X closes it again")
	turret.hp = 1
	_set_bp(3)
	await _press(JOY_BUTTON_X)
	await _press(JOY_BUTTON_X)
	check_eq(turret.hp, 1, "too dear")
	check_eq(_game.bp_of(_player()), 3, "costs nothing")
	await _press(JOY_BUTTON_B)
	_button(JOY_BUTTON_X, true)
	await _frames(60)
	_button(JOY_BUTTON_X, false)
	check_eq(_game.bp_of(_player()), 0, "holding X spends what there is")
	check(turret.hp > 1 and turret.hp <= 1 + ceili(turret.max_hp * 4 / 60.0), "on that much mending (%d)" % turret.hp)
	_stop()


## Every gun on every plate, walls beside it or not.
func test_turrets_hit_what_they_aim_at() -> void:
	await _start(1)
	_player().place_at(Vector2(-300, 200))
	_game._start_wave()
	_game._schedule.clear()
	_game._schedule.append({"time": 9999.0, "group": null, "elite": false, "count": 1})
	for id: String in ["gun_turret", "flame_turret"]:
		for plate: Node in _game.plates.slice(2, 8):
			for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var at: Vector2 = plate.global_position + way * 48.0
				if not _game.map.is_floor_at(at) or not _game.map.is_floor_at(at + way * 12.0):
					continue
				_set_bp(999)
				_game.try_place(_player(), SiegeDefenses.find(id), plate)
				var enemy: Enemy = _game.spawn_enemy_at(load("res://scenenodethings/enemies/brute.tscn"), at)
				enemy.set_physics_process(false)
				var before: int = enemy.health
				await _frames(45)
				check(enemy.health < before, "%s at %s hits %s" % [id, plate.global_position, way])
				if id == "flame_turret":
					check(ModFxCore.is_burning(enemy), "and sets it on fire")
				enemy.free()
				_game.try_sell(_player(), plate.defense)
				await _frames(20)
	_stop()


# --- Everyone's own build points -----------------------------------------------------------

## An enemy with `health` that player i hits for `hits[i]`, then dies.
func _kill(hits: Array) -> void:
	var enemy: Enemy = _game.spawn_enemy_at(load("res://scenenodethings/enemy.tscn"), _game.map.spawn_point(0))
	enemy.health = hits.reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	for i in hits.size():
		if hits[i] > 0:
			enemy.take_damage(hits[i], _player(i))


func _earned(i: int) -> float:
	return _game._wallets[_player(i)]["earned"]


func test_everyone_has_their_own_build_points() -> void:
	await _start(1)
	check_eq(_game.bp_of(_player()), SiegeTuning.START_BP, "alone: all of it")
	_stop()
	await _start(4)
	var dearest := 0
	for class_id: String in SiegeProgress.ORDER:
		var pair := SiegeProgress.unlocked(class_id, 1)
		dearest = maxi(dearest, int(pair[0]["cost"]) + int(pair[1]["cost"]))
	for i in 4:
		check_eq(_game.bp_of(_player(i)), _game.bp_of(_player()), "all start level")
		check(_game.bp_of(_player(i)) >= dearest, "with enough for both their defenses")
	var before: int = _game.bp_of(_player(1))
	check(_game.try_place(_player(0), SiegeDefenses.find("wall"), _game.plates[0]), "one builds")
	check_eq(_game.bp_of(_player(1)), before, "and nobody else pays")
	_set_bp(0, 0)
	check(not _game.try_place(_player(0), SiegeDefenses.find("wall"), _game.plates[1]), "or lends")
	await get_tree().process_frame
	await get_tree().process_frame
	check_eq(_game.siege_hud._bp[_player(0)].text, "0", "each sees their own")
	check_eq(_game.siege_hud._bp[_player(1)].text, str(before), "in their corner")
	_stop()


func test_kills_pay_by_damage() -> void:
	await _start(2)
	_game._start_wave()
	var from := [_earned(0), _earned(1)]
	_kill([75, 25])
	var got := [_earned(0) - from[0], _earned(1) - from[1]]
	check(got[0] > 0.0, "a kill pays")
	check_near(got[0] / got[1], 3.0, "three times the damage, three times the pay")
	_kill([0, 40])
	check_near(_earned(0) - from[0], got[0], "none dealt, none paid")
	var bp: int = _game.bp_of(_player(1))
	for i in 50:
		_kill([0, 40])
	check(_game.bp_of(_player(1)) > bp + 10, "part points add up")
	_stop()


func test_a_lead_is_worth_having_but_can_be_caught() -> void:
	await _start(2)
	_game._start_wave()
	for wave in 40:
		_game.earn_bp(_player(0), 100.0)
		_game.earn_bp(_player(1), 50.0)
		_game._pay_catch_up()
		check(_earned(0) > _earned(1), "whoever does better is ahead")
	var gap := _earned(0) - _earned(1)
	check(gap < 50.0 * 5.0, "but only so far (%.0f after 40 waves)" % gap)
	for wave in 4:
		_game.earn_bp(_player(0), 100.0)
		_game.earn_bp(_player(1), 100.0)
		_game._pay_catch_up()
	check(_earned(0) - _earned(1) < gap / 2.0, "and doing as well halves it in a few waves")
	_stop()


func test_selling_pays_back_whoever_paid() -> void:
	await _start(2)
	var plate: Node = _game.plates[2]
	var turret := SiegeDefenses.find("gun_turret")
	_set_bp(500, 0)
	_set_bp(500, 1)
	_game.try_place(_player(0), turret, plate)
	_game.try_upgrade(_player(1), plate.defense)
	check_eq(plate.defense._credit(), _player(0), "paid the same: still the builder's")
	_game.try_upgrade(_player(1), plate.defense)
	check_eq(plate.defense._credit(), _player(1), "its damage is whoever's paid most")
	_game.try_sell(_player(1), plate.defense)
	check_eq(_game.bp_of(_player(0)), 500, "the builder's part goes back to them")
	check_eq(_game.bp_of(_player(1)), 500, "and the upgrades to who bought those")
	_game.try_place(_player(0), turret, plate)
	_game._start_wave()
	_game.try_sell(_player(1), plate.defense)
	check_eq(_game.bp_of(_player(1)), 500, "nothing for selling someone else's")
	check_eq(_game.bp_of(_player(0)), 500 - roundi(int(turret["cost"]) * (1.0 - SiegeTuning.SELL_SHARE)),
		"they get what it's worth")
	_stop()


# --- Ranks -----------------------------------------------------------------------------------

func test_every_class_has_its_own_five() -> void:
	var users := {}
	for class_id: String in CharacterClasses.CLASSES:
		if class_id == "custom":
			check_eq(SiegeProgress.unlocked(class_id, 1).size(), SiegeDefenses.LIST.size(), "the sandbox class has everything")
			continue
		var order := SiegeProgress.order(class_id)
		check_eq(order.size(), 5, "%s has five" % class_id)
		for item: Dictionary in order:
			check(not item.is_empty(), "%s's are all real" % class_id)
			check(class_id not in users.get(item["id"], []), "%s has %s once" % [class_id, item["id"]])
			users[item["id"]] = users.get(item["id"], []) + [class_id]
		var pair := SiegeProgress.unlocked(class_id, 1)
		check_eq(pair.map(func(item: Dictionary) -> String: return item["kind"]), ["blocker", "tower"],
			"%s starts with a wall and a tower" % class_id)
		check_eq(SiegeProgress.unlocked(class_id, SiegeProgress.max_rank(class_id)), order, "%s has them all at the top rank" % class_id)
	check_eq(users.size(), SiegeDefenses.LIST.size(), "and every defense is somebody's")
	for id: String in users:
		check(users[id].size() <= 2, "%s is shared by two at most" % id)


func test_a_new_player_ranks_up_as_waves_are_held() -> void:
	await _start(1, DEVICE, false)
	var order := SiegeProgress.order(_player().class_id)
	check_eq(_options(), order.slice(0, 2), "two to begin with")
	await _stand_by(_game.plates[2])
	await _press(JOY_BUTTON_X)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	check_eq(_ghost().kind, order[1]["id"], "the tower")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	check_eq(_ghost().kind, order[0]["id"], "and round to the wall")
	await _press(JOY_BUTTON_B)
	var wave := 0
	while _options().size() == 2 and wave < 20:
		wave += 1
		_game._earn_xp(SiegeProgress.wave_xp(wave))
	check_eq(wave, 3, "the first unlock comes within a first run")
	check_eq(_options()[2], order[2], "ready to build at once")
	_stop()
	await _start(1, DEVICE, false)
	check_eq(_options().size(), 2, "(tests start over)")
	_stop()


func test_ranks_are_kept_in_the_profile_for_each_class() -> void:
	var id: String = Global.profiles.create_local_profile("Mason")
	SiegeProgress.add_xp(id, 0, "soldier", 130)
	check_eq(SiegeProgress.xp_of(id, 3, "soldier"), 130, "whichever seat they're in")
	check_eq(SiegeProgress.xp_of(id, 0, "mage"), 0, "another class starts from nothing")
	check_eq(SiegeProgress.xp_of("", 0, "soldier"), 0, "and so does the guest who sat there")
	SiegeProgress.add_xp(id, 0, "mage", 50)
	Global.profiles.load_profiles()
	check_eq(SiegeProgress.rank_at(SiegeProgress.xp_of(id, 0, "soldier"), "soldier"), 3, "still there after the game closes")
	check_eq(SiegeProgress.rank_at(SiegeProgress.xp_of(id, 0, "mage"), "mage"), 2, "each by itself")
	SiegeProgress.add_xp("", 1, "tank", 50)
	check_eq(SiegeProgress.xp_of("", 1, "medic"), 0, "a guest's are by class too")
	SiegeProgress.reset_guests()
	var top := SiegeProgress.max_rank("soldier")
	for rank in range(2, top + 1):
		var need := SiegeProgress.xp_for_rank(rank)
		check_eq(SiegeProgress.rank_at(need, "soldier"), rank, "rank %d" % rank)
		check_eq(SiegeProgress.rank_at(need - 1, "soldier"), rank - 1, "not before")
	check_eq(SiegeProgress.rank_at(999999, "soldier"), top, "no further")


func test_the_summaries_show_ranks_and_build_points() -> void:
	await _start(2, DEVICE, false)
	SiegeProgress.add_xp("", 0, _class_of(0), SiegeProgress.xp_for_rank(2) - 1)
	_game._start_wave()
	_kill([30, 10])
	_game._finish_wave()
	await get_tree().process_frame
	var summary: Node = _child_with("show_summary")
	check(summary != null, "the wave's summary")
	var text := _texts(summary)
	var name: String = SiegeProgress.order(_player().class_id)[2]["name"]
	check("DEFENSES (1)" in text, "something new in the tab")
	check("%s can now build: %s" % [_player().display_name(), name] in text, "named on the first page")
	check("%s rank 2" % CharacterClasses.CLASSES[_class_of(0)]["name"] in text, "their rank with that class")
	check("%s rank 1" % CharacterClasses.CLASSES[_class_of(1)]["name"] in text, "and the other player's")
	check_eq(_options().size(), 3, "it's theirs already")
	summary.free()
	_game._game_over("Test")
	await get_tree().process_frame
	check("DEFENSES (1)" not in _texts(_child_with("show_summary")), "the run's end has plain tab names")
	check("DEFENSES" in _texts(_child_with("show_summary")), "and the tab")
	_stop()


func test_a_lost_wave_counts_for_what_was_beaten() -> void:
	await _start(1, DEVICE, false)
	_game.wave_index = 9
	_game._start_wave()
	_game._wave_done = 0.5
	_game._on_crystal_destroyed()
	check_eq(SiegeProgress.xp_of("", 0, _class_of(0)), roundi(SiegeProgress.wave_xp(10) * 0.5), "half the wave, half its XP")
	_stop()


func _child_with(method: String) -> Node:
	for child in _game.get_children():
		if child.has_method(method) and not child.is_queued_for_deletion():
			return child
	return null


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
