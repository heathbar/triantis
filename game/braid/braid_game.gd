extends GameBase
## Places along a lane are progress, not x (BraidLevel.progress), since lanes
## turn: the tide, spawning, the camera and the HUD all go by it. In a squads
## game the host owns the tide's clock, ends each segment for everyone, and
## starts the next once every squad has left the shop. Several games can share a
## lane as one squad (Squads "teams"). Only the lane host spawns and owns the
## lane's enemies, so each enemy has one owner; team-mates' games keep the same
## schedule so they can take over if it leaves. A squad that's wiped out keeps
## its enemies, or they'd all vanish at once from a shared junction.

enum State { RUNNING, CHECKPOINT, WAITING, GAME_OVER, VICTORY }

const Shop := preload("res://game/ui/shop.gd")
const BraidTuning := preload("res://game/braid/braid_tuning.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const BraidLevel := preload("res://game/braid/braid_level.gd")
const BraidTide := preload("res://game/braid/braid_tide.gd")
const BraidHud := preload("res://game/braid/braid_hud.gd")
const BraidShotWalls := preload("res://game/braid/braid_shot_walls.gd")
const BraidGenerator := preload("res://game/braid/braid_generator.gd")
const BraidLink := preload("res://game/braid/braid_link.gd")
const BraidFavour := preload("res://game/braid/braid_favour.gd")
const BraidShopBuilding := preload("res://game/braid/braid_shop_building.gd")
const BraidModifiers := preload("res://game/braid/braid_modifiers.gd")
const BraidSpawns := preload("res://game/braid/braid_spawns.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const BossIntro := preload("res://game/bosses/boss_intro.gd")

## Ignored when older than DEBUG_FILE_MAX_AGE: a test that never started.
const DEBUG_FILE := "user://braid_test.cfg"
const DEBUG_FILE_MAX_AGE := 120.0
const DEBUG_SEGMENT_LENGTH := 2560.0

const PLATE_REACH := 6.0
const SHOP_UNLOCK_DELAY := 0.75
const START_X := 160.0
const AFTER_GATE := 48.0
const SPAWN_JITTER := BraidSpawns.SPAWN_JITTER
## What enemies' bodies can't pass: _confine keeps their middles out of it.
const BODY_BLOCKERS := BraidTuning.WALL_LAYER | BraidTuning.FENCE_LAYER
const UNSTICK_SIDESTEP_AFTER := 3
const UNSTICK_SIDESTEP := 0.7
const UNSTICK_REPLAN_FRAMES := 10
## How far a joiner's own clock may drift from the host's before it jumps instead
## of easing.
const CLOCK_SNAP := 0.5
const ZOOM_LEAD := 200.0
## So players' spread can't nudge the zoom out.
const SPREAD_SLACK := 1.0
const RESET_CLEAR := 64.0

## Braid's own table, so tuning it never changes the arena game's (which uses the
## wave set's).
@export var player_scaling: PlayerScaling = preload("res://balance/braid/braid_player_scaling.tres")

var level: BraidLevel
var tide: BraidTide
var braid_hud: BraidHud
var state := State.RUNNING
var act := 0
## A dock seed test started later plays as act 1 for difficulty, in that act's
## art.
var _start_act := 0
var segment := 0
var acts := BraidTuning.ACTS
var boss: Node2D
var segment_wave: WaveDefinition
var my_squad := 0
var my_team := 0
var lane_order: Array = [0]
var start_lane := 0
var squad_out := false
var _spawns := BraidSpawns.new(self)
## Team-mates may still be up: the camera follows them.
var _local_down := false
var _watching := -1
var run_seed := 0
var _debug := {}
var mods: Array = []

var _schedule: Array[Dictionary] = []
var _next_spawn := 0
var _clock := 0.0
var _start_calm := 0.0
var _tide_start := 0.0
var _segment_start_stats := {}
var _flow_timer := 0.0
var _clock_sync_timer := 0.0
var _plate_state: int = BraidShopBuilding.Light.WAITING
var _squad_plates := {}
var _lights := {}
var _unlock_timer := -1.0


func _ready() -> void:
	# Run straight from the editor or the Braid dock.
	if Global.players.is_empty():
		Global.players = _default_players()
		if Global.players.size() > 1:
			Global.players = Global.players.filter(func(p: Dictionary) -> bool:
				return p["device"] != Global.KEYBOARD)
			for i in Global.players.size():
				Global.players[i]["slot"] = i
				Global.players[i]["character"] = i
		Global.run_seed = randi()
	_setup_pixel_view()
	if wave_set == null:
		wave_set = load(DEFAULT_WAVE_SET)
	DifficultyCurve.apply(wave_set)

	squads_game = Squads.in_game()
	if squads_game:
		my_squad = Squads.my_squad()
		my_team = Squads.my_team()
		lane_order = Squads.teams_present()
		start_lane = maxi(lane_order.find(my_team), 0)

	# Strip tests only come from the Braid dock, in the editor; a junction test
	# (a squads game) comes with the session.
	if squads_game:
		_debug = Squads.custom_settings.get("braid_test", {}).duplicate()
	else:
		_debug = _read_debug_file() if OS.has_feature("editor") else {}
	run_seed = int(_debug.get("seed", Global.run_seed))
	mods = Global.current_modifiers().duplicate()
	if _one_act_test():
		acts = 1
	print_verbose("Braid: seed %d, %d lane(s), we're in lane %d" % [
		run_seed, lane_order.size(), start_lane + 1])

	tide = BraidTide.new()
	tide.name = "Tide"
	add_child(tide)
	tide.pickups_swallowed.connect(_on_tide_pickups)
	add_child(BraidShotWalls.new())
	braid_hud = BraidHud.new()
	add_child(braid_hud)
	# The act and chapter show in each chapter's banner and the pause menu
	# instead.
	hud.hide_wave_clock()
	_start_act = clampi(int(_debug.get("act", 1)) - 1, 0, acts - 1)
	_build_act(_start_act)

	_spawn_players(level.bounds)
	_place_players(START_X)
	_add_pause_menu()

	if squads_game:
		Squads.wave_clock.connect(_on_host_clock)
		Squads.wave_ended.connect(_on_host_segment_ended)
		Squads.wave_begin.connect(_on_squads_segment_begin)
		Squads.all_squads_down.connect(_on_all_squads_down)
		Squads.final_results.connect(_on_squad_final_results)
		var braid_link := BraidLink.new()
		braid_link.setup(self)
		add_child(braid_link)
		link = braid_link
		for player in all_players:
			player.shot_fired.connect(link.report_shot)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	_start_segment(0)


func _exit_tree() -> void:
	super()
	ActTheme.reset()  # The arena game always uses the default art.


func view_rect() -> Rect2:
	var size := view_size() / world_zoom()
	return Rect2(camera.global_position - size / 2.0, size)


func is_wave_running() -> bool:
	return state == State.RUNNING


## What the camera shows right now, less a hair more than
## BraidTuning.SCREEN_MARGIN, so walking to the limit never makes the camera zoom
## out. As it zooms back in the limit shrinks with it, but _update_camera won't
## zoom in past what fits the players, so nobody is pushed.
func max_player_spread() -> Vector2:
	return view_size() / world_zoom() - Vector2.ONE * (BraidTuning.SCREEN_MARGIN + SPREAD_SLACK) * 2.0


func round_index() -> int:
	return act * (BraidTuning.SEGMENTS_PER_ACT + 1) + segment


## A seed test that skips acts still starts at act 1's difficulty.
func _difficulty_act() -> int:
	return act - _start_act


func is_boss_round() -> bool:
	return segment == BraidTuning.SEGMENTS_PER_ACT


func in_room() -> bool:
	return level.room.has_area() and _squad_s() >= level.room_start - BraidTuning.SCREEN_WIDTH / 4.0


func _build_act(a: int) -> void:
	act = a
	# Before the level is built: its pieces, and the act's enemies, take their
	# art from the act's theme.
	ActTheme.set_act(int(_debug.get("act", 1)) - 1 if _one_act_test() else a)
	Global.play_theme_music(ActTheme.current, false, Global.ACT_MUSIC_FADE if a > _start_act else 0.0)
	if level:
		remove_child(level)
		level.queue_free()
	level = BraidLevel.new()
	level.name = "Level"
	add_child(level)
	move_child(level, 0)
	for problem in level.build(_act_layout(a), _has_room()):
		push_warning("Braid level (act %d): %s" % [a + 1, problem])
	level.add_seals(act_lane(), _squad_color(my_team))
	level.set_shop_squads(lane_order, lane_order.map(_squad_color))
	for plate in level.favours:
		plate.triggered.connect(_on_favour)
	for turret in level.turrets:
		turret.game = self
	if _mod("riptide"):
		level.tide_speed_scale = BraidModifiers.TIDE_SPEED_MULT
	tide.level = level
	# Each act's level is its own length: keep players inside this one.
	for player in all_players:
		player.move_bounds = level.bounds
	var end := level.room_start + BraidTuning.ROOM_LENGTH if level.room.has_area() \
		else level.gate_x(level.segment_count() - 1)
	braid_hud.set_act(0.0, end, level)
	if link:
		link.new_act()


func _act_layout(a: int) -> Dictionary:
	var layout := _debug_layout(_debug.get("strip", ""))
	if _debug.has("junction"):
		layout = BraidGenerator.junction_test_layout(run_seed, str(_debug["junction"]), lane_order.size())
	if layout.is_empty():
		layout = BraidGenerator.act_layout(run_seed, a, BraidTuning.SEGMENTS_PER_ACT, lane_order.size())
	return layout


func _has_room() -> bool:
	return acts > 1 or _debug.is_empty()


## Squads rotate one lane each act, so everyone gets turns in the inner lanes.
func act_lane() -> int:
	return posmod(start_lane + act, lane_order.size())


func my_lane() -> int:
	return level.lane_at(act_lane(), _squad_s())


func team_in_lane(lane: int, x: float) -> int:
	for k in lane_order.size():
		if level.lane_at(posmod(k + act, lane_order.size()), x) == lane:
			return lane_order[k]
	return -1


func chase_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for j in level.junctions:
		out.append(Rect2(j["x0"], j["pair"] * BraidTuning.BAND_HEIGHT, j["x1"] - j["x0"],
			BraidTuning.BAND_HEIGHT * 2.0))
	if level.room.has_area():
		out.append(level.room)
	return out


func _squad_color(team: int) -> Color:
	return Squads.team_color(team)


func _runs_lane() -> bool:
	return not squads_game or Squads.is_lane_host()


func _lane_player_count() -> int:
	if not squads_game:
		return all_players.size()
	return maxi(Squads.team_player_count(my_team), all_players.size())


func _start_segment(i: int) -> void:
	segment = i
	state = State.RUNNING
	squad_out = false
	set_players_safe(false)  # Safe since the last boss died.
	_local_down = false
	_watching = -1
	_plate_state = BraidShopBuilding.Light.WAITING
	_lights = {}
	_unlock_timer = -1.0
	hud.hide_notice()
	if is_boss_round():
		_start_boss()
		return
	tide.visible = true
	_tide_start = level.segment_start(i) - BraidTuning.TIDE_START_GAP
	var stop := level.gate_x(i) - BraidTuning.TIDE_GATE_STOP
	tide.reset(_tide_start, stop)
	segment_wave = _segment_wave(_difficulty_act() * BraidTuning.SEGMENTS_PER_ACT + i, level.tide_time(_tide_start, stop))
	_schedule = segment_wave.build_spawn_schedule(_lane_player_count(), player_scaling)
	_next_spawn = 0
	_clock = 0.0
	_flow_timer = 0.0
	_clock_sync_timer = 0.0
	# An act's start strip is safe: nothing spawns until the squad leaves it.
	_start_calm = BraidTuning.START_CALM_TIME if i == 0 and level.start_end > 0.0 else 0.0
	_segment_start_stats.clear()
	for player in all_players:
		_segment_start_stats[player] = {
			"kills": player.kills, "deaths": player.deaths, "points": player.points,
			"resources": player.resources,
		}
		player.wave_enemy_health = segment_wave.enemy_health_multiplier
		player.recharge_equipment()
	challenges.round_started(true)
	_update_flow()
	_update_camera(1.0)
	get_tree().paused = false
	pause_menu.enabled = true
	var n := level.segment_count()
	var chapter := "CHAPTER %d / %d" % [i + 1, n]
	pause_menu.location = ("ACT %d   %s" % [act + 1, chapter]) if acts > 1 else chapter
	braid_hud.set_bar_visible(true)
	var subtitle := segment_wave.display_name
	if i == 0:
		subtitle = "Reach the checkpoint before the tide"
		if lane_order.size() > 1:
			subtitle = "Lane %d of %d. Reach the checkpoint before the tide" % [act_lane() + 1, lane_order.size()]
		if act == 0 and not mods.is_empty():
			subtitle += "\nModifiers: %s" % BraidModifiers.names(mods)
	if acts > 1:
		braid_hud.show_banner("ACT %d" % (act + 1), subtitle, Color(1, 0.85, 0.3), chapter)
	else:
		braid_hud.show_banner(chapter, subtitle)
	_update_hud()


func _start_boss() -> void:
	tide.visible = false
	# The room is all the map there is now. Bosses shove players about and then
	# have them stay_in_bounds: with the whole act's bounds still on, a shove
	# next to a wall goes through it, out into the void.
	for player in all_players:
		player.move_bounds = level.room
	Global.play_theme_music(ActTheme.current, true)
	segment_wave = _boss_wave(act)
	_schedule = segment_wave.build_spawn_schedule(_lane_player_count(), player_scaling)
	_next_spawn = 0
	_clock = 0.0
	_flow_timer = 0.0
	_clock_sync_timer = 0.0
	_segment_start_stats.clear()
	for player in all_players:
		_segment_start_stats[player] = {
			"kills": player.kills, "deaths": player.deaths, "points": player.points,
			"resources": player.resources,
		}
		player.wave_enemy_health = segment_wave.enemy_health_multiplier
		player.recharge_equipment()
	challenges.round_started(false)
	var id := segment_wave.boss_id
	boss = load(BraidTuning.BRAID_BOSSES[id]).new()
	boss.info = Boss.boss_info(id)
	boss.setup(self, round_index(), segment_wave)
	add_child(boss)
	hud.show_boss(boss)
	challenges.watch_boss(boss)
	pause_menu.location = "ACT %d   BOSS" % (act + 1)
	braid_hud.set_bar_visible(false)
	braid_hud.show_banner(boss.info["name"].to_upper(), boss.info["summary"], boss.info["color"])
	_update_flow()
	_update_camera(1.0)
	get_tree().paused = false
	pause_menu.enabled = true
	_update_hud()


## If its boss has no Braid version yet, FALLBACK_BOSS stands in, with its own
## wave's health scaled up by how much tougher this act's enemies are.
func _boss_wave(a: int) -> WaveDefinition:
	var base: WaveDefinition = wave_set.waves[BraidTuning.BOSS_WAVES[mini(a, BraidTuning.BOSS_WAVES.size() - 1)]]
	var wave: WaveDefinition = base.duplicate()
	var d := a - _start_act
	if d != a:
		# A dock seed test started at a later act gets that act's boss, but only
		# as tough as the act its difficulty goes by.
		var easier: WaveDefinition = wave_set.waves[BraidTuning.BOSS_WAVES[mini(d, BraidTuning.BOSS_WAVES.size() - 1)]]
		wave.boss_health = roundi(base.boss_health * easier.enemy_health_multiplier
			/ maxf(base.enemy_health_multiplier, 0.01))
		wave.enemy_health_multiplier = easier.enemy_health_multiplier
		wave.enemy_speed_multiplier = easier.enemy_speed_multiplier
		wave.base_elite_chance = easier.base_elite_chance
		base = wave.duplicate()
	if not BraidTuning.BRAID_BOSSES.has(wave.boss_id):
		wave.boss_id = BraidTuning.FALLBACK_BOSS
		for i in BraidTuning.BOSS_WAVES:
			var own: WaveDefinition = wave_set.waves[i]
			if own.boss_id == BraidTuning.FALLBACK_BOSS:
				wave.boss_health = roundi(own.boss_health * base.enemy_health_multiplier
					/ maxf(own.enemy_health_multiplier, 0.01))
				break
	if _mod("tyrants") and wave.boss_health > 0:
		wave.boss_health = roundi(wave.boss_health * BraidModifiers.BOSS_HEALTH_MULT)
	if _mod("champions"):
		wave.base_elite_chance += BraidModifiers.ELITE_CHANCE_BONUS
	var adds: float = BraidTuning.BOSS_ADD_MULTIPLIER.get(wave.boss_id, 1.0)
	if _mod("horde"):
		adds *= BraidModifiers.ENEMY_COUNT_MULT
	if adds != 1.0:
		# duplicate() shares the wave set's groups: copy them before scaling.
		var groups: Array[WaveEnemyGroup] = []
		for g in wave.enemy_groups:
			if g == null:
				continue
			var copy: WaveEnemyGroup = g.duplicate()
			copy.count = roundi(g.count * adds)
			groups.append(copy)
		wave.enemy_groups = groups
		wave.opening_spawn = roundi(wave.opening_spawn * adds)
	return wave


## A fresh copy: the wave set's resources are left alone.
func _segment_wave(i: int, seconds: float) -> WaveDefinition:
	var waves := BraidTuning.SEGMENT_WAVES
	var base: WaveDefinition = wave_set.waves[waves[mini(i, waves.size() - 1)]]
	var stretch := seconds / maxf(base.duration, 1.0) * BraidTuning.ENEMY_DENSITY
	if _mod("horde"):
		stretch *= BraidModifiers.ENEMY_COUNT_MULT
	var wave := WaveDefinition.new()
	wave.display_name = base.display_name
	wave.duration = seconds
	wave.opening_spawn = base.opening_spawn
	wave.spawn_window = base.spawn_window
	wave.enemy_health_multiplier = base.enemy_health_multiplier
	wave.enemy_speed_multiplier = base.enemy_speed_multiplier
	wave.base_elite_chance = base.base_elite_chance
	if _mod("champions"):
		wave.base_elite_chance += BraidModifiers.ELITE_CHANCE_BONUS
	wave.completion_bonus = base.completion_bonus
	wave.bonus_hearts = base.bonus_hearts
	var groups: Array[WaveEnemyGroup] = []
	for g in base.enemy_groups:
		if g == null or g.enemy_scene == null:
			continue
		var copy := WaveEnemyGroup.new()
		copy.enemy_scene = g.enemy_scene
		copy.count = maxi(roundi(g.count * stretch), 1) if g.count > 0 else 0
		copy.health_multiplier = g.health_multiplier
		copy.speed_multiplier = g.speed_multiplier
		copy.cluster = g.cluster
		copy.allow_elite = g.allow_elite
		groups.append(copy)
	wave.enemy_groups = groups
	return wave


func _physics_process(delta: float) -> void:
	_update_camera(1.0 - exp(-CAMERA_SPEED * delta))
	if state != State.RUNNING:
		return
	_clock += delta
	if _start_calm > 0.0:
		_start_calm -= delta
		if _squad_s() >= level.start_end:
			_start_calm = 0.0
	# Held spawns come out together once the calm ends: the opening burst, just
	# as the squad heads into the first real strip.
	_update_team_out()
	_follow_as_dummy(delta)
	if not squad_out and _unlock_timer < 0.0 and _start_calm <= 0.0:
		while _next_spawn < _schedule.size() and _schedule[_next_spawn]["time"] <= _clock:
			var entry: Dictionary = _schedule[_next_spawn]
			_next_spawn += 1
			# A shared lane's enemies are its lane host's (the rest of the team
			# sees them as mirrors); the schedule still runs here, so another
			# game can take over if the lane host leaves.
			if _runs_lane():
				_spawns.spawn_group(entry["group"], entry["elite"], entry["count"])
	if boss:
		_boss_tick()
		return
	_check_plate()
	if _unlock_timer >= 0.0:
		_unlock_timer -= delta
		if _unlock_timer < 0.0 and (not squads_game or Squads.is_host()):
			_end_segment()
			return
	tide.update(level.tide_after(_tide_start, _clock, tide.stop_x), delta, all_players)
	_flow_timer -= delta
	if _flow_timer <= 0.0:
		_flow_timer = BraidTuning.FLOW_INTERVAL
		_update_flow()
	if squads_game and Squads.is_host():
		_clock_sync_timer -= delta
		if _clock_sync_timer <= 0.0:
			_clock_sync_timer = CLOCK_SYNC_INTERVAL
			Squads.send_wave_clock(round_index(), _clock)
	if tide.reached_stop() and (not squads_game or Squads.is_host()):
		_end_segment()


func _end_segment() -> void:
	if squads_game:
		Squads.end_wave(round_index())
	_reach_checkpoint()


func _squad_plate_state() -> int:
	if squad_out or _local_down:
		return BraidShopBuilding.Light.OUT
	# A dummy squad stands still: it never holds up the shop. Sharing a lane, it
	# counts as down instead, so it doesn't light its team's plate either.
	if Global.dummy_squad:
		return BraidShopBuilding.Light.OUT if not Squads.team_mates().is_empty() \
			else BraidShopBuilding.Light.ON_PLATE
	var gate := level.gate_x(segment)
	var plate := level.plate_rect(segment, level.lane_at(act_lane(), gate)).grow(PLATE_REACH)
	for p: Node2D in _living_players():
		if plate.has_point(p.global_position):
			return BraidShopBuilding.Light.ON_PLATE
	return BraidShopBuilding.Light.WAITING


func _check_plate() -> void:
	var here := _squad_plate_state()
	if here != _plate_state:
		_plate_state = here
		if not squads_game:
			_show_lights({my_team: here})
		elif Squads.is_host():
			_on_squad_plate(my_squad, round_index(), here)
		else:
			Squads.send_mode_message(0, ["gate", round_index(), here])
	if squads_game and Squads.is_host():
		_send_lights()  # Squads come and go.


func _on_squad_plate(squad: int, index: int, here: int) -> void:
	_squad_plates[squad] = [index, here]
	_send_lights()


func _send_lights() -> void:
	if state != State.RUNNING or boss or _unlock_timer >= 0.0:
		return
	var lights := {}
	for team in Squads.teams_present():
		var any_on := false
		var all_out := true
		for squad in Squads.team_members(team):
			var said: Array = _squad_plates.get(squad, [-1, 0])
			var light: int = said[1] if said[0] == round_index() else BraidShopBuilding.Light.WAITING
			any_on = any_on or light == BraidShopBuilding.Light.ON_PLATE
			all_out = all_out and light == BraidShopBuilding.Light.OUT
		lights[team] = BraidShopBuilding.Light.ON_PLATE if any_on \
			else (BraidShopBuilding.Light.OUT if all_out else BraidShopBuilding.Light.WAITING)
	if lights == _lights:
		return
	Squads.send_mode_message(-1, ["lights", round_index(), lights])
	_show_lights(lights)


func on_shop_lights(index: int, lights: Dictionary) -> void:
	if index == round_index() and state == State.RUNNING and not boss:
		_show_lights(lights)


func _show_lights(lights: Dictionary) -> void:
	if _unlock_timer >= 0.0:
		return
	_lights = lights
	level.set_shop_lights(segment, lights)
	for squad in lights:
		if lights[squad] == BraidShopBuilding.Light.WAITING:
			return
	_unlock_timer = SHOP_UNLOCK_DELAY
	braid_hud.show_banner("SHOP OPEN", "Every squad is at the checkpoint", Color(0.45, 0.95, 0.45))


func _boss_tick() -> void:
	if _next_spawn >= _schedule.size():
		var offset := _clock + 3.0
		_schedule = segment_wave.build_spawn_schedule(_lane_player_count(), player_scaling)
		for entry in _schedule:
			entry["time"] += offset
		_next_spawn = 0
	boss.elapsed = _clock
	_flow_timer -= get_physics_process_delta_time()
	if _flow_timer <= 0.0:
		_flow_timer = BraidTuning.FLOW_INTERVAL
		_update_flow()
	if not squads_game or Squads.is_host():
		if squads_game:
			_clock_sync_timer -= get_physics_process_delta_time()
			if _clock_sync_timer <= 0.0:
				_clock_sync_timer = CLOCK_SYNC_INTERVAL
				Squads.send_wave_clock(round_index(), _clock)
		if boss.outcome() == Objective.Outcome.SUCCESS:
			if squads_game:
				Squads.end_wave(round_index())
			_reach_checkpoint()


func _on_host_clock(index: int, elapsed: float) -> void:
	if index != round_index() or state != State.RUNNING:
		return
	if absf(elapsed - _clock) > CLOCK_SNAP:
		_clock = elapsed
	else:
		_clock = lerpf(_clock, elapsed, 0.3)


func _on_host_segment_ended(index: int, _failed: bool) -> void:
	if index == round_index() and state == State.RUNNING:
		_reach_checkpoint()


func _on_squads_segment_begin(index: int) -> void:
	if state != State.WAITING or index != round_index() + 1 or _counting_down:
		return
	var to_boss := segment + 1 == BraidTuning.SEGMENTS_PER_ACT and segment != _last_segment_of_act()
	_counting_down = true
	var next := _open_next_round()
	if to_boss:
		await _boss_intro()
		if state != State.WAITING:
			_counting_down = false
			return
	await _squads_countdown()
	if state == State.WAITING:
		_start_segment(next)


## Not skippable in a squads game, where every squad watches it together before
## the countdown.
func _boss_intro() -> void:
	var intro := BossIntro.new()
	intro.skippable = not squads_game
	add_child(intro)
	intro.play(self, camera, _boss_wave(act).boss_id, level.arena.get_center(), "Act %d" % (act + 1))
	await intro.finished


func _on_all_squads_down(index: int) -> void:
	if index == round_index() and state == State.RUNNING:
		_game_over("Every squad fell in %s  (seed %d)" % [_where(), run_seed])


func _process(_delta: float) -> void:
	if squad_out:
		_read_spectate_input()
	if state == State.RUNNING:
		_update_hud()


func _update_hud() -> void:
	if link:
		hud.sync_teammates(_sorted_teammates(), all_players.map(func(p: Node) -> int: return p.player_index))
	if boss:
		hud.set_wave_time(_clock, false)
		return
	hud.set_wave_time(tide.time_left())
	var others := []
	if link:
		var positions: Dictionary = link.team_positions()
		for team in positions:
			others.append({"x": level.progress(positions[team]["pos"]), "color": _squad_color(team),
				"alive": positions[team]["alive"]})
		for mate: Node2D in link.teammates():
			others.append({"x": level.progress(mate.global_position), "color": mate.color,
				"alive": mate.is_alive(), "player": true})
	braid_hud.update_bar(tide.front, all_players, others, level.progress)


func _flow_sources() -> Array:
	return _living_team_points()


func _in_flow(target: Node2D) -> bool:
	return target.is_in_group("players") or target.get("teammate") == true


func _update_flow() -> void:
	var sources := _flow_sources()
	if sources.is_empty():
		return
	var squad := _squad_s()
	var span := level.flow_range(
		minf(tide.front - BraidTuning.FLOW_CELL * 2.0, squad - BraidTuning.FLOW_BEHIND),
		squad + BraidTuning.FLOW_AHEAD)
	level.grid.update_flow(sources, span.x, span.y)


## Around walls toward our lane squad's players, but straight at anything else:
## the flow field only leads to ours. If it keeps getting stuck on its waypoints
## (against other enemies, say) it edges sideways too.
func _steer(enemy: Node2D, target: Node2D) -> Vector2:
	if not _in_flow(target):
		return enemy.global_position.direction_to(target.global_position)
	if enemy.unstick_left <= 0.0:
		return level.grid.steer(enemy.global_position, target.global_position)
	# Plan a few times a second (or on reaching the waypoint), not every frame.
	var frame := Engine.get_physics_frames()
	if frame - enemy.unstick_planned >= UNSTICK_REPLAN_FRAMES or enemy.unstick_waypoint == Vector2.INF \
			or enemy.global_position.distance_squared_to(enemy.unstick_waypoint) < 64.0:
		enemy.unstick_planned = frame
		enemy.unstick_waypoint = level.grid.waypoint_ahead(enemy.global_position,
			target.global_position, enemy.half_extent())
	if enemy.unstick_waypoint == Vector2.INF:
		return level.grid.steer(enemy.global_position, target.global_position)
	var dir: Vector2 = enemy.global_position.direction_to(enemy.unstick_waypoint)
	if enemy.stuck_count >= UNSTICK_SIDESTEP_AFTER:
		# Flips each time it gets stuck again.
		var side := 1.0 if (enemy.stuck_count + enemy.get_instance_id()) % 2 == 0 else -1.0
		dir = (dir + dir.orthogonal() * side * UNSTICK_SIDESTEP).normalized()
	return dir


func _living_players() -> Array[Node]:
	return all_players.filter(func(p: Node) -> bool: return not p.is_dead())


func _living_team_points() -> Array:
	var out := []
	for p: Node2D in _living_players():
		out.append(p.global_position)
	if link:
		for mate: Node2D in link.living_teammates():
			out.append(mate.global_position)
	return out


func _team_points() -> Array:
	var out := _living_team_points()
	if out.is_empty():
		for p: Node2D in all_players:
			out.append(p.global_position)
	return out


func _squad_y() -> float:
	var points := _team_points()
	var sum := 0.0
	for at: Vector2 in points:
		sum += at.y
	return sum / maxf(points.size(), 1.0)


func _squad_s() -> float:
	var points := _team_points()
	var sum := 0.0
	for at: Vector2 in points:
		sum += level.progress(at)
	return sum / maxf(points.size(), 1.0)


## Our players stay on screen with our team-mates too.
func spread_anchors() -> Array:
	var out := []
	if link and state == State.RUNNING:
		for mate: Node2D in link.living_teammates():
			out.append(mate.global_position)
	return out


func _view_edge(side: int) -> float:
	var view := view_rect()
	var lane := my_lane()
	var s := level.progress(level.clamp_to_lane(view.get_center(), lane))
	var wall := BraidTuning.OUTER_WALL
	for i in 400:
		s += BraidTuning.FLOW_CELL * side
		var seen := false
		for v in [wall, BraidTuning.BAND_HEIGHT / 2.0, BraidTuning.BAND_HEIGHT - wall]:
			if view.has_point(level.point_at(lane, s, v)):
				seen = true
				break
		if not seen:
			break
	return s


func _reach_checkpoint() -> void:
	state = State.CHECKPOINT
	challenges.round_ended()
	# Taken before the boss goes.
	var boss_points := 0
	var boss_note := ""
	if boss and boss.is_defeated():
		boss_points = boss.kill_points()
		boss_note = "%s defeated in %s     %s" % [boss.info["name"],
			_clock_text(boss.clear_time()), _boss_points_text(boss_points)]
	_clear_field()
	braid_hud.hide_banner()
	braid_hud.set_bar_visible(false)
	hud.hide_notice()
	hud.hide_boss()
	hud.set_wave_time(0.0)
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	# The Vault's thank-you note is read first.
	await EndingNote.wait_for(get_tree())

	var bonus := segment_wave.reward()
	for player in all_players:
		player.add_points(boss_points)
	var rows := _summary_rows()
	var was_out := squad_out or _local_down
	var was_squad_out := squad_out
	for player in all_players:
		player.add_resources(bonus)
		if segment_wave.bonus_hearts > 0:
			player.change_attribute("lives", segment_wave.bonus_hearts)
		player.restore_all_lives()  # Also revives knocked-out players.
	squad_out = false
	_local_down = false

	var last_round := act == acts - 1 and segment == _last_segment_of_act()
	if last_round:
		state = State.VICTORY
		if acts == BraidTuning.ACTS and _debug.is_empty():
			Global.mark_campaign_cleared()
		challenges.game_won(acts == BraidTuning.ACTS and _debug.is_empty())
		var won := "All %d acts crossed" % acts if acts > 1 else "All %d chapters crossed" % level.segment_count()
		var final_summary := _show_final_summary("VICTORY!", Color(1, 0.85, 0.3),
			"%s  (seed %d)%s" % [won, run_seed, _modifiers_note()], bonus, _end_prompt("{A}"))
		await final_summary.continued
		if squads_game and not Squads.is_host():
			hud.show_notice("Waiting for the host...")
			return
		_leave()
		return

	var n := level.segment_count()
	var summary := WaveSummary.new()
	# B, not A: a second player still mashing A from the fight would otherwise
	# skip this and buy something in the shop by accident.
	summary.back_only = true
	summary.earned = challenges.take_earned()
	add_child(summary)
	if is_boss_round():
		summary.show_summary("BOSS DEFEATED", Color(1.0, 0.85, 0.3), boss_note, rows, bonus,
			"Press {B} to continue to the shop", segment_wave.bonus_hearts)
	elif was_out:
		summary.show_summary("CHECKPOINT %d / %d" % [segment + 1, n], Color(1.0, 0.6, 0.3),
			"Your squad fell, but the others made it. You're back in!" if was_squad_out \
				else "You fell, but your squad made it. You're back in!", rows, bonus,
			"Press {B} to continue to the shop", segment_wave.bonus_hearts)
	else:
		summary.show_summary("CHECKPOINT %d / %d" % [segment + 1, n], Color(0.45, 0.95, 0.45),
			"Chapter %d crossed" % (segment + 1), rows, bonus,
			"Press {B} to continue to the shop", segment_wave.bonus_hearts)
	await summary.continued

	if is_boss_round():
		await _pick_class_mods(run_seed + act * 7 + my_squad * 101,
			"ACT %d CLEARED: CLASS MOD" % (act + 1))

	# For the shop: equipment scales to the next round's enemy health.
	var next_act := act
	var next_seg := segment + 1
	if segment == _last_segment_of_act():
		next_act += 1
		next_seg = 0
	var next_wave: WaveDefinition
	var price_wave: int
	var heading: String
	if next_seg == BraidTuning.SEGMENTS_PER_ACT:
		price_wave = BraidTuning.BOSS_WAVES[mini(next_act - _start_act, BraidTuning.BOSS_WAVES.size() - 1)]
		next_wave = _boss_wave(next_act)
		heading = "Next: BOSS  -  %s" % Boss.boss_info(next_wave.boss_id)["name"]
	else:
		var g := mini((next_act - _start_act) * BraidTuning.SEGMENTS_PER_ACT + next_seg, BraidTuning.SEGMENT_WAVES.size() - 1)
		price_wave = BraidTuning.SEGMENT_WAVES[g]
		next_wave = wave_set.waves[price_wave]
		heading = "Next: Act %d, chapter %d / %d" % [next_act + 1, next_seg + 1, n] if acts > 1 \
			else "Next: Chapter %d / %d" % [next_seg + 1, n]
	var shop := Shop.new()
	add_child(shop)
	for player in all_players:
		player.wave_enemy_health = next_wave.enemy_health_multiplier
	shop.open(all_players, next_seg, n, maxi(price_wave, 1), "", heading)
	await shop.all_ready

	# A squads game's comes once every squad is ready, just before the
	# countdown.
	if next_seg == BraidTuning.SEGMENTS_PER_ACT and not squads_game:
		await _boss_intro()

	if squads_game:
		state = State.WAITING
		show_waiting_campfire("Waiting for the other squads...")
		Squads.report_ready_for_wave(round_index() + 1)
		return
	_open_and_start()


func _last_segment_of_act() -> int:
	return BraidTuning.SEGMENTS_PER_ACT if level.room.has_area() else level.segment_count() - 1


func _open_and_start() -> void:
	_start_segment(_open_next_round())


func _open_next_round() -> int:
	hide_waiting_campfire()
	hud.hide_notice()
	if segment == _last_segment_of_act():
		_build_act(act + 1)
		# Its progress is the old level's, and a squads game's countdown shows
		# the new level first: _start_segment puts it back.
		tide.visible = false
		_place_players(START_X)
		return 0
	level.open_gate(segment)
	var x := level.gate_x(segment) + BraidLevel.GATE_WIDTH + AFTER_GATE
	_place_players(x)
	return segment + 1


func _where() -> String:
	if is_boss_round():
		return "the act %d boss fight" % (act + 1)
	if acts > 1:
		return "chapter %d of act %d" % [segment + 1, act + 1]
	return "chapter %d of %d" % [segment + 1, level.segment_count()]


func _summary_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for player in all_players:
		var start: Dictionary = _segment_start_stats.get(player, {"kills": 0, "deaths": 0, "points": 0, "resources": 0})
		rows.append({
			"player": player,
			"kills": player.kills - start["kills"],
			"deaths": player.deaths - int(start.get("deaths", 0)),
			"points": player.points - start["points"],
			"resources": player.resources - start["resources"],
			"health": player.health,
		})
	return rows


func _clear_field() -> void:
	_clear_class_mods()
	if boss:
		boss.queue_free()
		boss = null
	if link:
		link.clear_wave()
	_remove_own_enemies()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		pickup.collect()
	for shot in get_tree().get_nodes_in_group("projectiles") + get_tree().get_nodes_in_group("enemy_bullets"):
		shot.queue_free()
	for deployed in get_tree().get_nodes_in_group("deployables"):
		deployed.remove_from_group("decoys")
		deployed.queue_free()


func _remove_own_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		# Not other squads' (mirrors), and not the boss: its bodies are in the
		# group so shots hit them, and it goes with the round.
		if (enemy is Enemy and enemy.is_mirror) or enemy is BossBody:
			continue
		enemy.remove_from_group("enemies")
		enemy.queue_free()


func _on_player_died(_hit_position: Vector2) -> void:
	if state != State.RUNNING or _local_down or not _living_players().is_empty():
		return
	if not squads_game:
		_game_over("Fell in %s  (seed %d)" % [_where(), run_seed])
		return
	# With team-mates still up, the lane squad goes on and the camera follows
	# them.
	_local_down = true
	Squads.report_squad_down(round_index())
	_update_team_out()
	_show_down_notice()


## Out, our enemies stay: they'd all vanish at once otherwise, mid-junction.
## Spawns missed meanwhile never come.
func _update_team_out() -> void:
	if not squads_game or state != State.RUNNING:
		return
	var out: bool = _local_down and (link == null or link.living_teammates().is_empty())
	if out == squad_out:
		return
	squad_out = out
	_watching = -1
	if out:
		if Squads.is_lane_host():
			_tell_squad_out()
	else:
		while _next_spawn < _schedule.size() and _schedule[_next_spawn]["time"] <= _clock:
			_next_spawn += 1
	_show_down_notice()


func _show_down_notice() -> void:
	var back := "after the boss" if is_boss_round() else "at the next checkpoint"
	if squad_out:
		hud.show_notice("Squad down! Back %s.  Left / Right: watch another squad" % back)
	elif _local_down:
		hud.show_notice("Down! Back %s, or when someone revives you" % back)
	else:
		hud.hide_notice()


func _squad_back_in() -> void:
	if not _local_down or state != State.RUNNING:
		return
	_local_down = false
	Squads.report_squad_up(round_index())
	_update_team_out()
	_show_down_notice()


## So it never holds its team-mates back on screen. It walks through walls.
func _follow_as_dummy(delta: float) -> void:
	if not Global.dummy_squad or link == null:
		return
	var mates: Array = link.living_teammates()
	if mates.is_empty():
		return
	var centre := Vector2.ZERO
	for mate: Node2D in mates:
		centre += mate.global_position
	centre /= mates.size()
	for p: Node2D in all_players:
		var to: Vector2 = centre + Vector2(-20.0, 12.0 * p.player_index)
		if p.global_position.distance_to(to) > 24.0:
			p.global_position = p.global_position.move_toward(to, 260.0 * delta)


func _read_spectate_input() -> void:
	var dir := 0
	if Input.is_action_just_pressed("ui_left"):
		dir = -1
	elif Input.is_action_just_pressed("ui_right"):
		dir = 1
	var others: Array = []
	if link:
		others = link.team_positions().keys()
	others.sort()
	if others.is_empty():
		_watching = -1
		return
	if _watching not in others:
		_watching = others[0]
	if dir != 0:
		_watching = others[posmod(others.find(_watching) + dir, others.size())]


func _game_over(subtitle: String) -> void:
	state = State.GAME_OVER
	braid_hud.hide_banner()
	hud.hide_notice()
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	var summary := _show_final_summary("GAME OVER", Color(1, 0.25, 0.25), subtitle + _modifiers_note(), 0,
		_end_prompt("{B}"), true)
	await summary.continued
	_leave()


## Tests don't go in the high scores.
func _records_high_scores() -> bool:
	return super() and _debug.is_empty()


func _end_prompt(button: String) -> String:
	if not squads_game:
		return "Press %s to return to character select" % button
	return "Press %s to return everyone to character select" % button if Squads.is_host() \
		else "Waiting for the host...     {B} leave game"


func _leave() -> void:
	if squads_game:
		if Squads.is_host():
			Squads.return_to_lobby()
		else:
			Global.go_to_title()  # A joiner pressing back leaves the game.
		return
	if _debug.is_empty():
		Global.go_to_character_select()
		return
	_write_debug_file(_debug)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_favour(plate: Node2D, caller: Node2D) -> void:
	if state != State.RUNNING:
		return
	if challenges:
		challenges.airstrike_called(caller, plate.crush_rect())
	if link:
		link.send_favour(plate, caller.player_index)
	else:
		BraidFavour.show_crush(self, plate.crush_rect())


func receive_heal(slot: int, amount: int) -> void:
	for player in all_players:
		if player.player_index == slot and not player.is_dead():
			player.heal(amount)


## Objectives call this when our squad fails one; bosses never do.
func squad_failed_objective(_reason: String) -> void:
	pass


## Its kills are theirs, as their shots' are: their points, and the drops come
## out in their lane.
func receive_favour(rect: Rect2, squad: int, slot: int) -> void:
	BraidFavour.show_crush(link if link else self, rect, _favour_column.bind({}, squad, slot))


func _favour_column(column: Rect2, already_hit: Dictionary, squad: int, slot: int) -> void:
	if not is_wave_running():
		return
	var damage := roundi(BraidTuning.FAVOUR_DAMAGE * segment_wave.enemy_health_multiplier)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not enemy.is_mirror and not already_hit.has(enemy) \
				and column.has_point(enemy.global_position):
			already_hit[enemy] = true
			enemy.take_remote_damage(damage, squad, slot)


func spawn_enemy_at(scene: PackedScene, at: Vector2, elite := false,
		knockback := Vector2.ZERO) -> Enemy:
	if not is_inside_tree() or state != State.RUNNING or segment_wave == null or squad_out \
			or not _runs_lane():
		return null
	# Pieces pushed out of a wall can land on the same cell centre: not stacked.
	at = level.nearest_open(at) + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(1.0, SPAWN_JITTER)
	var enemy := _add_enemy(scene, at, segment_wave.enemy_health_multiplier * _enemy_health_mult(),
		segment_wave.enemy_speed_multiplier, elite)
	enemy.apply_knockback(knockback)
	_calm_piece(enemy)
	return enemy


## So a melee player isn't hurt by the pieces of a splitter they killed up close.
func _calm_piece(enemy: Enemy) -> void:
	var damage := enemy.contact_damage
	enemy.contact_damage = 0
	enemy.modulate.a = 0.55
	enemy.steering = func(e: Node2D, target: Node2D) -> Vector2:
		var away := target.global_position.direction_to(e.global_position)
		var ahead: Vector2 = e.global_position + away * BraidTuning.FLOW_CELL * 2.0
		# Along a wall rather than into it.
		if not level.grid.is_free_at(ahead):
			away = away.orthogonal() if level.grid.is_free_at(e.global_position + away.orthogonal() * BraidTuning.FLOW_CELL * 2.0) \
				else -away.orthogonal()
		return away
	# A weak reference: a lambda holding a piece killed during the grace logs
	# "Lambda capture ... was freed" when the timer fires.
	var piece: WeakRef = weakref(enemy)
	get_tree().create_timer(BraidTuning.SPLIT_GRACE, false).timeout.connect(func() -> void:
		var alive: Enemy = piece.get_ref()
		if alive != null and not alive.is_queued_for_deletion():
			alive.contact_damage = damage
			alive.modulate.a = 1.0
			alive.steering = _steer)


## Braid's own table, not the wave set's.
func _enemy_scaling() -> PlayerScaling:
	return player_scaling


func _prepare_enemy(enemy: Enemy) -> void:
	enemy.collision_mask |= BraidTuning.WALL_LAYER | BraidTuning.FENCE_LAYER
	enemy.steering = _steer
	enemy.confine = _confine


## Bodies overlapping each other (a crowd squeezed against a wall, a group just
## out of a vent) are pushed apart by the physics without regard to walls,
## sometimes hard enough to shove one right through a lane's thin wall: into the
## void, where it's stuck for good, or the next lane.
func _confine(enemy: Enemy, from: Vector2) -> void:
	var at := enemy.global_position
	var grid := level.grid
	# A short move ending a cell clear of every wall can't have crossed one
	# (most moves: one cached lookup).
	if from.distance_squared_to(at) < grid.cell * grid.cell and grid.clearance(grid.cell_of(at)) >= 2:
		return
	if not grid.is_outside_at(at) and not _wall_between(enemy, from, at):
		return
	if not grid.is_outside_at(from) and not _in_wall(from):
		enemy.global_position = from
	else:
		# Already somewhere it shouldn't be (a seal shut on it, say).
		var back := level.nearest_open(at)
		enemy.global_position = back if grid.is_free_at(back) else level.nearest_open(from)


func _wall_between(enemy: Enemy, from: Vector2, to: Vector2) -> bool:
	if from.is_equal_approx(to):
		return _in_wall(to)
	var query := PhysicsRayQueryParameters2D.create(from, to, BODY_BLOCKERS, [enemy.get_rid()])
	query.hit_from_inside = true
	return not enemy.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _in_wall(at: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = at
	query.collision_mask = BODY_BLOCKERS
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _prepare_player(player: Player) -> void:
	player.collision_mask |= BraidTuning.WALL_LAYER | BraidTuning.FENCE_LAYER
	player.equipment_tuning = BraidTuning.EQUIPMENT_TUNING
	player.score_multiplier = score_multiplier()
	var hearts := 0
	if _mod("glass_heart"):
		hearts -= BraidModifiers.HEARTS_LOST
	if _mod("lionheart"):
		hearts += BraidModifiers.HEARTS_ADDED
	if hearts != 0:
		player.attributes["lives"] = CharacterClasses.clamp_attribute("lives",
			int(player.attributes["lives"]) + hearts)


func on_map(at: Vector2) -> bool:
	return level.is_ground_at(at) and not _in_wall(at)


func nearest_on_map(at: Vector2) -> Vector2:
	var back := level.nearest_open(at)
	return back if level.grid.is_free_at(back) else _lane_spot(level.progress(at))


func _home_spot(player: Player) -> Vector2:
	var from := level.room_start
	var to := level.room_start + BraidTuning.ROOM_LENGTH
	if not is_boss_round():
		from = maxf(level.segment_start(segment), tide.front)
		to = level.gate_x(segment)
	from += RESET_CLEAR
	return _lane_spot(clampf(level.progress(player.global_position), from, maxf(to - RESET_CLEAR, from)))


func _lane_spot(s: float) -> Vector2:
	var lane := level.lane_at(act_lane(), s)
	for i in 40:
		var off := ceilf(i / 2.0) * BraidTuning.FLOW_CELL * (1.0 if i % 2 == 1 else -1.0)
		var at := level.nearest_open(level.lane_point(lane, s + off))
		if level.grid.is_free_at(at):
			return at
	return level.lane_point(lane, s)


## The tide counts from further off, since it's coming.
func _danger_gap(at: Vector2) -> float:
	var gap := super(at)
	if not is_boss_round():
		gap = minf(gap, level.progress(at) - tide.front - (RESET_CLEAR - RESET_DANGER_GAP))
	return gap


func _mod(id: String) -> bool:
	return id in mods


func score_multiplier() -> float:
	return BraidModifiers.score_multiplier(mods)


func _door_warning() -> float:
	return BraidModifiers.AMBUSH_DOOR_WARNING if _mod("ambush") else BraidTuning.DOOR_WARNING


func _enemy_health_mult() -> float:
	return BraidModifiers.ENEMY_HEALTH_MULT if _mod("ironhide") else 1.0


func _on_tide_pickups(pickups: Array[Node2D]) -> void:
	if link:
		link.pickups_swallowed(pickups)
	salvage_from_tide(pickups.size())


func salvage_from_tide(count: int) -> void:
	if class_mod_fx:
		class_mod_fx.on_tide_pickups(count)


func _boss_fight_running() -> bool:
	return state == State.RUNNING and boss != null


func _pickup_blocked_by() -> int:
	return PhysicsLayers.WALLS | PhysicsLayers.FENCES


func _drop_resources(at: Vector2, count: int) -> void:
	if _mod("bounty"):
		count *= BraidModifiers.DROP_MULT
	if _mod("famine"):
		var kept := 0
		for i in count:
			if randf() < BraidModifiers.DROP_KEEP_CHANCE:
				kept += 1
		count = kept
	super(at, count)


func _modifiers_note() -> String:
	if mods.is_empty():
		return ""
	return "\n%s:  score %s" % [BraidModifiers.names(mods),
		BraidModifiers.multiplier_text(score_multiplier())]


## Games sharing a lane put their players in one formation.
func _place_players(x: float) -> void:
	var lane := level.lane_at(act_lane(), x)
	var at := level.lane_point(lane, x)
	var together := _lane_player_count() > 1
	for i in all_players.size():
		var player := all_players[i]
		var offset: Vector2 = SPAWN_OFFSETS[_team_slot(i)] if together else Vector2.ZERO
		player.place_at(level.nearest_open(at + offset))
	_update_camera(1.0)


func _campfire_figures() -> Array[Node]:
	var out := super()
	out.append_array(_sorted_teammates())
	return out


func _sorted_teammates() -> Array:
	if link == null:
		return []
	var mates: Array = link.teammates()
	mates.sort_custom(func(a: Node, b: Node) -> bool:
		return a.squad * 16 + a.slot < b.squad * 16 + b.slot)
	return mates


func _team_slot(i: int) -> int:
	var before := 0
	if squads_game:
		for squad in Squads.team_mates():
			if squad < my_squad:
				before += int(Squads.squad_entry(squad).get("joined", 0))
	return clampi(before + i, 0, SPAWN_OFFSETS.size() - 1)


## Whatever the place, it always shows every living player in our lane squad: it
## moves off its target, and won't zoom in, as far as that takes.
func _update_camera(weight: float) -> void:
	var x := _squad_s()
	var lane := my_lane()
	var watched := false
	var squad_y := _squad_y()
	if squad_out and link:
		var positions: Dictionary = link.team_positions()
		if positions.has(_watching):
			watched = true
			var watched_pos: Vector2 = positions[_watching]["pos"]
			x = level.progress(watched_pos)
			lane = level.lane_of(watched_pos)
			squad_y = watched_pos.y
	var zoom := 1.0
	var target := level.lane_point(lane, x)
	var along := level.dir_at(lane, x)
	if absf(along.y) > 0.5:
		target += along * BraidTuning.VERTICAL_CAMERA_LEAD
	for sl in level.slices:
		if x >= sl["from"] - ZOOM_LEAD and x < sl["to"] + ZOOM_LEAD / 2.0:
			zoom = BraidTuning.VERTICAL_ZOOM
			break
	var pair := -1
	# A fence in a vertical slice: lane pair + 1's progress runs ahead of it
	# there.
	var pair_x := x
	for j in level.junctions:
		if x < j["x0"] - ZOOM_LEAD or x >= j["x1"] + ZOOM_LEAD / 2.0:
			continue
		var entry := lane if watched else level.lane_at(act_lane(), j["x0"])
		if entry == j["pair"] or entry == j["pair"] + 1:
			pair = j["pair"]
			break
	if pair < 0:
		var w := level.fence_at(lane, x)
		if not w.is_empty():
			pair = w["pair"]
			if lane == pair + 1:
				pair_x = x - float(w["shift"])
	if pair >= 0:
		zoom = BraidTuning.ZOOM_OUT
		target = level.point_at(pair, pair_x, BraidTuning.BAND_HEIGHT)
	elif not watched and _anyone_mounted():
		# Zoomed out to show the lane it fires into too, but with no lead:
		# nobody's moving.
		zoom = BraidTuning.ZOOM_OUT
		target = _squad_centre()
	if level.room.has_area() and x >= level.room_start - ZOOM_LEAD:
		zoom = BraidTuning.ROOM_ZOOM
		target.y = squad_y

	var frame := Rect2()
	var framing := false
	if not watched:
		for at: Vector2 in _living_team_points():
			if framing:
				frame = frame.expand(at)
			else:
				frame = Rect2(at, Vector2.ZERO)
				framing = true
		frame = frame.grow(BraidTuning.SCREEN_MARGIN)

	var view := view_size()
	var new_zoom := lerpf(world_zoom().x, zoom, weight)
	if framing:
		# Never zoomed in so far that the box doesn't fit.
		new_zoom = minf(new_zoom, minf(view.x / frame.size.x, view.y / frame.size.y))
	camera.zoom = Vector2.ONE * new_zoom * render_scale
	var half := view / new_zoom / 2.0
	var pos := camera.global_position.lerp(_in_bounds(target, half), weight)
	if framing:
		# However the camera lags or leads, it keeps the box on screen.
		pos = Vector2(_frame_axis(pos.x, frame.position.x, frame.end.x, half.x),
			_frame_axis(pos.y, frame.position.y, frame.end.y, half.y))
	camera.global_position = _in_bounds(pos, half)


func _anyone_mounted() -> bool:
	for p: Node2D in _living_players():
		if p.is_mounted():
			return true
	return false


func _squad_centre() -> Vector2:
	var sum := Vector2.ZERO
	var living := _living_team_points()
	for at: Vector2 in living:
		sum += at
	return sum / maxf(living.size(), 1)


func _in_bounds(c: Vector2, half: Vector2) -> Vector2:
	var b := level.bounds
	return Vector2(
		clampf(c.x, b.position.x + half.x, maxf(b.end.x - half.x, b.position.x + half.x)),
		clampf(c.y, b.position.y + half.y, maxf(b.end.y - half.y, b.position.y + half.y)))


static func _frame_axis(c: float, lo: float, hi: float, half: float) -> float:
	if hi - lo >= half * 2.0:
		return (lo + hi) / 2.0
	return clampf(c, hi - half, lo + half)


static func _read_debug_file() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(DEBUG_FILE) != OK:
		return {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DEBUG_FILE))
	var age := Time.get_unix_time_from_system() - float(cfg.get_value("test", "written", 0.0))
	if age > DEBUG_FILE_MAX_AGE:
		return {}
	var out := {}
	var strip: String = cfg.get_value("test", "strip", "")
	if not strip.is_empty():
		out["strip"] = strip
	if cfg.has_section_key("test", "seed"):
		out["seed"] = int(cfg.get_value("test", "seed"))
	if cfg.has_section_key("test", "act"):
		out["act"] = int(cfg.get_value("test", "act"))
	return out


static func _write_debug_file(test: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in test:
		cfg.set_value("test", key, test[key])
	cfg.set_value("test", "written", Time.get_unix_time_from_system())
	cfg.save(DEBUG_FILE)


func _one_act_test() -> bool:
	return not str(_debug.get("strip", "")).is_empty() or _debug.has("junction")


func _debug_layout(strip: String) -> Dictionary:
	if strip.is_empty():
		return {}
	var info := {}
	var starter := ""
	for s in BraidGenerator.catalog():
		if s["name"] == strip:
			info = s
		if s["zone"] == "start" and starter.is_empty():
			starter = s["name"]
	if info.is_empty():
		push_warning("Braid strip test: no strip called %s" % strip)
		return {}
	var segments := []
	for i in BraidTuning.SEGMENTS_PER_ACT:
		var names := []
		var length := 0.0
		if i == 0 and not starter.is_empty() and starter != strip:
			names.append(starter)
		while length < DEBUG_SEGMENT_LENGTH:
			names.append(strip)
			length += info["length"]
		segments.append(names)
	return BraidGenerator.single_lane(segments)
