extends GameBase
# Design doc: https://claude.ai/artifact/BY3fWUpdFhZiRXhS4CvirB

enum State { BUILD, WAVE, SUMMARY, SHOP, GAME_OVER, VICTORY }

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")
const SiegeMap := preload("res://game/siege/siege_map.gd")
const SiegeFlow := preload("res://game/siege/siege_flow.gd")
const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")
const SiegeCrowd := preload("res://game/siege/siege_crowd.gd")
const SiegePacks := preload("res://game/siege/siege_packs.gd")
const SiegeCrystal := preload("res://game/siege/siege_crystal.gd")
const SiegePlate := preload("res://game/siege/siege_plate.gd")
const SiegeBuilder := preload("res://game/siege/siege_builder.gd")
const SiegeSky := preload("res://game/siege/siege_sky.gd")
const BpIcon := preload("res://game/siege/bp_icon.gd")
const SiegeHud := preload("res://game/siege/siege_hud.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const BraidShotWalls := preload("res://game/braid/braid_shot_walls.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const Shop := preload("res://game/ui/shop.gd")

const CAMERA_MARGIN := Vector2(180, 140)
const MIN_ZOOM := 0.5
const PLAYER_START := Vector2(0, 72)
# Under everyone and everything built: those are sorted by how far down the
# screen they stand, and the map isn't one of them.
const MAP_Z := -4
# Over every tower and enemy, whoever stands further down the screen: players
# mustn't lose sight of themselves.
const PLAYERS_Z := 3
const UP_LANE_LOOKS := 16
const UP_LANE_REACH := 96.0
const CRYSTAL_COLOR := Color(0.45, 0.85, 1.0)
# One lane per squad, always: a squad sharing one screen can't hold two.
const SQUADS := 1

var state := State.BUILD
var map: Node2D
var flow: RefCounted
var targeting: RefCounted
var crowd: RefCounted
var crystal: Node2D
var builder: Node2D
var siege_hud: CanvasLayer
var plates: Array = []
var my_lane := 0
var siege_waves: WaveSet
var wave_index := 0
var act := 0
var theme := ""
var _wallets := {}
var _options := {}
var _xp_at_start := {}
var _build_left := 0.0
var _build_time := 1.0
var _schedule: Array = []
var _next_spawn := 0
var _waiting := 0
var _wave_size := 1
var _wave_done := 0.0
var _cleared_for := 0.0
var _elapsed := 0.0
var _last_progress := 0.0
var _flow_dirty := false
var _flow_building := false
var _flow_timer := 0.0
var _wave_start_stats := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if Global.players.is_empty():
		Global.players = _default_players()
	SiegeDefenses.read_numbers()
	_setup_pixel_view()
	squads_game = false
	_rng.seed = Global.run_seed
	theme = ActTheme.ACT_THEMES[_rng.randi() % ActTheme.ACT_THEMES.size()]
	ActTheme.set_theme(theme)
	Global.play_theme_music(ActTheme.current)

	_add_sky()
	y_sort_enabled = true
	players_root.y_sort_enabled = true
	players_root.z_index = PLAYERS_Z
	map = SiegeMap.new()
	map.z_index = MAP_Z
	add_child(map)
	map.setup(Global.run_seed, SQUADS)
	flow = SiegeFlow.new(map)

	crystal = SiegeCrystal.new()
	crystal.game = self
	crystal.position = Vector2.ZERO
	add_child(crystal)
	crystal.destroyed.connect(_on_crystal_destroyed)
	flow.set_occupied(crystal.rect(), crystal)
	_add_plates()

	crowd = SiegeCrowd.new(get_tree())
	targeting = SiegeTargeting.new()
	targeting.game = self
	targeting.map = map
	targeting.flow = flow
	targeting.crystal = crystal

	_spawn_players(map.bounds())
	for player in all_players:
		player.position += PLAYER_START
	_fit_to_map()
	_add_pause_menu()
	add_child(BraidShotWalls.new())

	builder = SiegeBuilder.new()
	builder.game = self
	add_child(builder)
	siege_hud = SiegeHud.new()
	siege_hud.game = self
	add_child(siege_hud)

	siege_waves = _build_waves()
	wave_set = siege_waves
	for player in all_players:
		_wallets[player] = {"bp": 0, "part": 0.0, "earned": 0.0}
		earn_bp(player, maxf(SiegeTuning.START_BP * _bp_each(), SiegeTuning.LEAST_START_BP))
		_xp_at_start[player] = SiegeProgress.xp_of(player.profile_id, player.player_index, player.class_id)
		_refresh_options(player)
	hud.show_objective("Crystal", CRYSTAL_COLOR)
	flow.rebuild(crystal.rect())
	_update_camera(1.0)
	_start_build_phase(SiegeTuning.FIRST_BUILD_TIME)
	if not SiegeDefenses.problems.is_empty():
		hud.show_notice(SiegeDefenses.problems[0], 15.0)


func _add_sky() -> void:
	var sky := SiegeSky.new()
	sky.camera = camera
	pixel_viewport.add_child(sky)


func _exit_tree() -> void:
	super()
	ActTheme.reset()


func _build_waves() -> WaveSet:
	var standard: WaveSet = load(DEFAULT_WAVE_SET)
	DifficultyCurve.apply(standard)
	var waves := WaveSet.new()
	waves.display_name = "Siege"
	waves.player_scaling = standard.get_player_scaling()
	var toughest := 0.0
	for i in mini(SiegeTuning.WAVES, standard.waves.size()):
		var source := standard.waves[i]
		var base := source
		var count_mult := SiegeTuning.ENEMY_COUNT
		var wave := WaveDefinition.new()
		if source.is_boss_wave() and i > 0:
			base = standard.waves[i - 1]
			count_mult *= SiegeTuning.BIG_WAVE_COUNT
			wave.display_name = "Big Wave"
		else:
			wave.display_name = source.display_name
		wave.duration = base.duration
		wave.spawn_window = base.spawn_window
		# The standard run gives a wave with more enemies weaker ones; here
		# they never get weaker.
		toughest = maxf(toughest, source.enemy_health_multiplier)
		wave.enemy_health_multiplier = toughest
		wave.enemy_speed_multiplier = base.enemy_speed_multiplier
		wave.base_elite_chance = base.base_elite_chance
		wave.completion_bonus = source.reward()
		wave.bonus_hearts = source.bonus_hearts
		var groups: Array[WaveEnemyGroup] = []
		for group in base.enemy_groups:
			if group == null:
				continue
			var copy: WaveEnemyGroup = group.duplicate()
			copy.count = maxi(roundi(group.count * count_mult), 1)
			groups.append(copy)
		wave.enemy_groups = groups
		waves.waves.append(wave)
	return waves


func is_wave_running() -> bool:
	return state == State.WAVE


func is_build_phase() -> bool:
	return state == State.BUILD


func wave_seconds() -> float:
	return _elapsed


func is_wave_cleared() -> bool:
	return _cleared_for > 0.0


func wave_share_done() -> float:
	return _wave_done


func build_seconds_left() -> float:
	return _build_left


func build_share_left() -> float:
	return _build_left / _build_time


func can_build() -> bool:
	return state == State.BUILD or state == State.WAVE


func current_wave() -> WaveDefinition:
	return siege_waves.waves[mini(wave_index, siege_waves.waves.size() - 1)]


func wave_enemy_health() -> float:
	return current_wave().enemy_health_multiplier


func health_rise() -> float:
	return 1.0 + SiegeTuning.HEALTH_RISE * wave_index


func enemy_damage_mult() -> float:
	return 1.0 + SiegeTuning.ENEMY_DAMAGE_SCALING * maxf(wave_enemy_health() - 1.0, 0.0)


func _start_build_phase(seconds: float) -> void:
	state = State.BUILD
	_build_left = seconds
	_build_time = seconds
	crystal.invulnerable = false
	get_tree().paused = false
	pause_menu.enabled = true
	builder.clear_ready()
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		defense.start_build_phase()
	_flow_dirty = true
	hud.hide_notice()
	_set_equipment_wave(current_wave())
	_update_wave_hud()


func player_ready_changed() -> void:
	if state != State.BUILD:
		return
	for player in all_players:
		if not player.is_dead() and not builder.is_ready(player):
			return
	_build_left = 0.0


func _start_wave() -> void:
	state = State.WAVE
	builder.clear_ready()
	var wave := current_wave()
	_wave_start_stats.clear()
	for player in all_players:
		_wave_start_stats[player] = {"kills": player.kills, "deaths": player.deaths,
			"points": player.points, "resources": player.resources, "bp": _wallets[player]["earned"]}
		player.recharge_equipment()
	_set_equipment_wave(wave)
	_schedule = SiegePacks.schedule(wave, all_players.size(), siege_waves.get_player_scaling())
	_next_spawn = 0
	_waiting = 0
	for entry in _schedule:
		_waiting += int(entry["count"])
	_wave_size = maxi(_waiting, 1)
	_wave_done = 0.0
	_cleared_for = 0.0
	_elapsed = 0.0
	_last_progress = 0.0
	hud.show_wave_start(wave_index, siege_waves.wave_count(), wave.display_name)
	_update_wave_hud()


func _physics_process(delta: float) -> void:
	# The camera follows at the rate the players move (see arena_game.gd).
	_update_camera(1.0 - exp(-CAMERA_SPEED * delta))
	targeting.advance(delta)
	if _flow_building:
		_flow_building = not flow.step()
	elif _flow_dirty:
		_flow_timer -= delta
		if _flow_timer <= 0.0:
			_rebuild_flow()
	match state:
		State.BUILD:
			_build_left -= delta
			if _build_left <= 0.0:
				_start_wave()
		State.WAVE:
			_elapsed += delta
			var alive := _enemies_left()
			while _next_spawn < _schedule.size() and _schedule[_next_spawn]["time"] <= _elapsed \
					and alive < SiegeTuning.MOST_ALIVE:
				_spawn_entry(_schedule[_next_spawn])
				alive += int(_schedule[_next_spawn]["count"])
				_next_spawn += 1
			_wave_done = maxf(_wave_done, 1.0 - float(alive + _waiting) / _wave_size)
			if _next_spawn < _schedule.size() or alive > 0:
				_cleared_for = 0.0
				if _next_spawn >= _schedule.size() and _elapsed - _last_progress > SiegeTuning.STRAGGLER_TIME:
					_pull_stragglers()
			else:
				_cleared_for += delta
				if _cleared_for >= SiegeTuning.LOOT_TIME:
					_finish_wave()
			_check_everyone_down()
			# A shot still in the air mustn't end a run whose wave is won.
			crystal.invulnerable = is_wave_cleared()


func _spawn_entry(entry: Dictionary) -> void:
	_waiting -= int(entry["count"])
	var group: WaveEnemyGroup = entry["group"]
	var wave := current_wave()
	var at: Vector2 = map.spawn_point(my_lane, _rng)
	var spread := CLUSTER_SPACING * sqrt(float(entry["count"]))
	for i in entry["count"]:
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.0) * spread
		var enemy := _add_enemy(group.enemy_scene, map.nearest_floor(at + offset),
			wave.enemy_health_multiplier * group.health_multiplier,
			wave.enemy_speed_multiplier * group.speed_multiplier, i < entry["elites"])
		enemy.set_meta("siege_lane", my_lane)


func spawn_enemy_at(scene: PackedScene, at: Vector2, elite := false,
		knockback := Vector2.ZERO) -> Enemy:
	if not is_inside_tree() or state != State.WAVE:
		return null
	var wave := current_wave()
	var enemy := _add_enemy(scene, at, wave.enemy_health_multiplier, wave.enemy_speed_multiplier, elite)
	enemy.set_meta("siege_lane", my_lane)
	enemy.apply_knockback(knockback)
	return enemy


func _add_enemy(scene: PackedScene, at: Vector2, health_mult: float, speed_mult: float,
		elite: bool) -> Enemy:
	return super(scene, at, health_mult * SiegeTuning.ENEMY_HEALTH * health_rise(),
		speed_mult * SiegeTuning.ENEMY_SPEED, elite)


func _enemies_left() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not enemy.is_mirror and not enemy.is_dead():
			count += 1
	return count


# One enemy lost out in the lane would keep the wave from ever ending.
func _pull_stragglers() -> void:
	_last_progress = _elapsed
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Enemy or enemy.is_mirror or enemy.is_dead():
			continue
		var lane: int = enemy.get_meta("siege_lane", 0)
		if map.lane_at(enemy.global_position) != lane:
			continue
		var xform: Transform2D = map.lanes[lane]["xform"]
		enemy.global_position = map.nearest_floor(xform * Vector2(SiegeMap.NECK_LENGTH * 0.6, 0.0))


func _on_defense_destroyed(defense: Node) -> void:
	defense.set_rubble(true)
	if defense.solid:
		flow.set_occupied(defense.rect(), null)
		_flow_dirty = true


func _on_crystal_destroyed() -> void:
	if state != State.WAVE:
		return
	_game_over("The crystal fell on wave %d of %d" % [wave_index + 1, siege_waves.wave_count()])


func _on_enemy_died(killer: Node, at: Vector2, enemy: Enemy) -> void:
	super(killer, at, enemy)
	_pay_for_kill(enemy)
	for watcher in get_tree().get_nodes_in_group("siege_death_watch"):
		watcher.enemy_fell(at)
	targeting.forget(enemy)
	_last_progress = _elapsed


# The shop's prices are made for one standard run's drops, so tripling the
# enemies mustn't triple what they leave.
func _drop_resources(at: Vector2, count: int) -> void:
	var kept := 0
	for i in count:
		if _keeps_drop():
			kept += 1
	super(at, kept)


func drop_mined(at: Vector2) -> void:
	if _keeps_drop():
		super(at)


func _keeps_drop() -> bool:
	return randf() * SiegeTuning.ENEMY_COUNT < SiegeTuning.DROPS


func drop_extra(at: Vector2, count: int) -> void:
	super._drop_resources(at, count)


func _finish_wave() -> void:
	state = State.SUMMARY
	var index := wave_index
	var wave := current_wave()
	builder.stop_building()
	_clear_field()
	hud.hide_wave_banner()
	hud.hide_notice()
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true

	var income := (SiegeTuning.BP_PER_WAVE + SiegeTuning.BP_PER_WAVE_STEP * (index + 1)) * _bp_each()
	for player in all_players:
		earn_bp(player, income)
	_pay_catch_up()
	var xp_before := _xp_now()
	_earn_xp(SiegeProgress.wave_xp(index + 1))
	var end_of_act := (index + 1) % SiegeTuning.WAVES_PER_ACT == 0
	if end_of_act:
		crystal.restore()
	else:
		crystal.mend(crystal.max_hp * SiegeTuning.CRYSTAL_WAVE_HEAL)
	var bonus := wave.reward()
	var rows := _wave_summary_rows()
	for player in all_players:
		player.add_resources(bonus)
		if wave.bonus_hearts > 0:
			player.change_attribute("lives", wave.bonus_hearts)
		player.restore_all_lives()

	if siege_waves.is_final_wave(index):
		state = State.VICTORY
		_earn_xp(SiegeProgress.WIN_XP)
		var final_summary := _show_final_summary("VICTORY!", Color(1, 0.85, 0.3),
			"The crystal held for all %d waves" % siege_waves.wave_count(), bonus,
			"Press {A} to return to character select")
		await final_summary.continued
		Global.go_to_character_select()
		return

	var summary := WaveSummary.new()
	summary.earned = challenges.take_earned()
	summary.subtitle_icon = BpIcon.new(52.0)
	summary.bp_icon = BpIcon.new(44.0)
	summary.defenses = _progress_rows(xp_before)
	add_child(summary)
	summary.show_summary("WAVE %d HELD" % (index + 1), Color(0.45, 0.95, 0.45),
		"+%d each     Crystal %d / %d" % [roundi(income), crystal.hp, crystal.max_hp], rows, bonus,
		"Press {A} to continue to the shop", wave.bonus_hearts)
	await summary.continued
	wave_index = index + 1
	if end_of_act:
		await _pick_class_mods(Global.run_seed + index * 7, "ACT %d HELD: CLASS MOD" % (act + 1))
		_grow_lanes()
	await _shop()
	_start_build_phase(SiegeTuning.BUILD_TIME)


func _shop() -> void:
	state = State.SHOP
	var shop := Shop.new()
	add_child(shop)
	_set_equipment_wave(current_wave())
	shop.open(all_players, wave_index, siege_waves.wave_count(), -1,
		"BIG WAVE" if current_wave().display_name == "Big Wave" else "")
	await shop.all_ready
	get_tree().paused = false


func _grow_lanes() -> void:
	act += 1
	map.set_act(act)
	_fit_to_map()
	_add_plates()
	_flow_dirty = true


func _fit_to_map() -> void:
	var bounds: Rect2 = map.bounds()
	camera.limit_left = floori(bounds.position.x - 64)
	camera.limit_top = floori(bounds.position.y - 64)
	camera.limit_right = ceili(bounds.end.x + 64)
	camera.limit_bottom = ceili(bounds.end.y + 64)
	for player in all_players:
		player.move_bounds = bounds


func _set_equipment_wave(wave: WaveDefinition) -> void:
	for player in all_players:
		player.wave_enemy_health = wave.enemy_health_multiplier


func _clear_field() -> void:
	_clear_class_mods()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy:
			enemy.remove_from_group("enemies")
			enemy.queue_free()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		pickup.collect()
	for shot in get_tree().get_nodes_in_group("projectiles") + get_tree().get_nodes_in_group("enemy_bullets"):
		shot.queue_free()
	for deployed in get_tree().get_nodes_in_group("deployables"):
		deployed.remove_from_group("decoys")
		deployed.queue_free()


func _wave_summary_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for player in all_players:
		var start: Dictionary = _wave_start_stats.get(player, {"kills": 0, "deaths": 0, "points": 0, "resources": 0})
		rows.append({
			"player": player,
			"kills": player.kills - start["kills"],
			"deaths": player.deaths - int(start.get("deaths", 0)),
			"points": player.points - start["points"],
			"resources": player.resources - start["resources"],
			"health": player.health,
			"bp": roundi(_wallets[player]["earned"] - float(start.get("bp", 0.0))),
		})
	return rows


func _on_player_died(_hit_position: Vector2) -> void:
	_check_everyone_down()


# Every frame too: the Revive Beacon they were counting on may be broken.
func _check_everyone_down() -> void:
	if state != State.WAVE or is_wave_cleared() or not get_tree().get_nodes_in_group("players").is_empty():
		return
	for beacon in get_tree().get_nodes_in_group("siege_beacons"):
		if beacon.will_revive():
			return
	_game_over("Everyone fell on wave %d of %d" % [wave_index + 1, siege_waves.wave_count()])


func _game_over(subtitle: String) -> void:
	# The wave that got through still counts for as much of it as was beaten.
	_earn_xp(roundi(SiegeProgress.wave_xp(wave_index + 1) * _wave_done))
	state = State.GAME_OVER
	builder.stop_building()
	hud.hide_wave_banner()
	hud.hide_notice()
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	var summary := _show_final_summary("GAME OVER", Color(1, 0.25, 0.25), subtitle, 0,
		"Press {B} to return to character select", true)
	await summary.continued
	Global.go_to_character_select()


func bp_of(player: Node) -> int:
	return _wallets[player]["bp"]


func give_bp(player: Node, amount: int) -> void:
	_wallets[player]["bp"] += amount


func spend_bp(player: Node, amount: int) -> bool:
	if amount > bp_of(player):
		return false
	give_bp(player, -amount)
	return true


func earn_bp(player: Node, amount: float) -> void:
	var wallet: Dictionary = _wallets[player]
	wallet["earned"] += amount
	var total: float = wallet["part"] + amount
	var whole := floori(total + 0.001)
	wallet["part"] = total - whole
	give_bp(player, whole)


func _squad_bp() -> float:
	return 1.0 + SiegeTuning.SQUAD_BP * (all_players.size() - 1)


func _bp_each() -> float:
	return _squad_bp() / all_players.size()


func _pay_for_kill(enemy: Enemy) -> void:
	var big := enemy.is_elite or SiegeTargeting.role_name(enemy) == "brute"
	var worth := (SiegeTuning.BIG_KILL_BP if big else SiegeTuning.KILL_BP) * _squad_bp() \
		/ siege_waves.get_player_scaling().count_multiplier(all_players.size())
	var shares := enemy.point_shares()
	var dealt := {}
	var rest := 1.0
	for player in all_players:
		var share := float(shares.get(Vector2i(Enemy.OUR_SQUAD, player.player_index), 0.0))
		dealt[player] = share / enemy.points_value if share > 0.0 else 0.0
		rest -= dealt[player]
	for player in all_players:
		earn_bp(player, worth * (dealt[player] + maxf(rest, 0.0) / all_players.size()))


func _pay_catch_up() -> void:
	var most := 0.0
	for player in all_players:
		most = maxf(most, _wallets[player]["earned"])
	for player in all_players:
		earn_bp(player, (most - _wallets[player]["earned"]) * SiegeTuning.CATCH_UP)


func _prepare_pause_menu() -> void:
	pause_menu.siege = true


func build_options(player: Node) -> Array:
	return _options[player]


func _refresh_options(player: Node) -> void:
	var xp := SiegeProgress.xp_of(player.profile_id, player.player_index, player.class_id)
	_options[player] = SiegeProgress.unlocked(player.class_id, SiegeProgress.rank_at(xp, player.class_id))


# The same for all: performance pays within a run, and mustn't also leave
# someone ranks behind the friends they play with.
func _earn_xp(amount: int) -> void:
	if amount <= 0 or not _records_high_scores():
		return
	for player in all_players:
		if not SiegeProgress.has_ranks(player.class_id):
			continue
		SiegeProgress.add_xp(player.profile_id, player.player_index, player.class_id, amount)
		_refresh_options(player)


func _xp_now() -> Dictionary:
	var out := {}
	for player in all_players:
		out[player] = SiegeProgress.xp_of(player.profile_id, player.player_index, player.class_id)
	return out


func _progress_rows(before: Dictionary) -> Array:
	var rows := []
	for player in all_players:
		if SiegeProgress.has_ranks(player.class_id):
			rows.append(SiegeProgress.row(player, before[player]))
	return rows


func _cash_in_resources() -> Dictionary:
	var results := super()
	results["defenses"] = _progress_rows(_xp_at_start)
	return results


func _add_plates() -> void:
	var down := {}
	for plate: Node in plates:
		down[plate.position] = true
	for spot: Dictionary in map.plates:
		if down.has(spot["at"]):
			continue
		var plate := SiegePlate.new()
		plate.position = spot["at"]
		plate.lane = spot["lane"]
		add_child(plate)
		plates.append(plate)


func plate_near(at: Vector2, player: Node) -> Node:
	var best: Node = null
	var best_d := INF
	for plate: Node in plates:
		if plate.edge_distance(at) > SiegeTuning.PLATE_REACH \
				or (plate.defense == null and plate.user != null and plate.user != player):
			continue
		var d := at.distance_squared_to(plate.global_position)
		if d < best_d:
			best_d = d
			best = plate
	return best


func place_problem(player: Node, item: Dictionary, plate: Node) -> String:
	if plate.defense != null:
		return "Plate taken"
	if bp_of(player) < int(item["cost"]):
		return "Need %s %d" % [BpIcon.MARK, item["cost"]]
	if item["solid"] and _enemy_on(plate.rect()):
		return "Enemy in the way"
	return ""


func _enemy_on(r: Rect2) -> bool:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and r.grow(enemy.half_extent()).has_point(enemy.global_position):
			return true
	return false


func try_place(player: Node, item: Dictionary, plate: Node) -> bool:
	var price := int(item["cost"])
	if not can_build() or place_problem(player, item, plate) != "" or not spend_bp(player, price):
		return false
	var defense := SiegeDefenses.make(item)
	defense.setup(item, player, 0, player.get_attribute("engineering"))
	defense.game = self
	defense.position = plate.position
	defense.plate = plate
	defense.add_payment(player, price, price)
	add_child(defense)
	plate.defense = defense
	defense.destroyed.connect(_on_defense_destroyed.bind(defense))
	if defense.solid:
		flow.set_occupied(defense.rect(), defense)
		_flow_dirty = true
	return true


func try_upgrade(player: Node, defense: Node) -> bool:
	if not can_build() or defense.rubble or defense.level >= SiegeDefenses.MAX_LEVEL:
		return false
	var price := SiegeDefenses.price(defense.item, defense.level)
	# Upgrading repairs it too. If that part came back as well, upgrading,
	# selling and building afresh would undercut repairs.
	var fresh := maxi(price - repair_price(defense), 0)
	if not spend_bp(player, price):
		return false
	defense.upgrade(player.get_attribute("engineering"))
	defense.add_payment(player, price, fresh)
	return true


func refunds(defense: Node) -> Dictionary:
	var out := {}
	if defense.rubble:
		return out
	# Otherwise selling a wreck and building afresh would undercut repairs.
	var share: float = SiegeTuning.SELL_SHARE * (1.0 - defense.missing_share())
	for payer: Node in defense.paid:
		var fresh: int = defense.phase_paid.get(payer, 0) if state == State.BUILD else 0
		out[payer] = fresh + roundi((defense.paid[payer] - fresh) * share * defense.resale)
	return out


func try_sell(_player: Node, defense: Node) -> void:
	if not can_build():
		return
	var back := refunds(defense)
	for payer: Node in back:
		give_bp(payer, back[payer])
	if defense.solid and not defense.rubble:
		flow.set_occupied(defense.rect(), null)
		_flow_dirty = true
	defense.plate.defense = null
	defense.remove_from_group("siege_defenses")
	defense.remove_from_group("siege_structures")
	defense.remove_from_group("siege_rubble")
	defense.queue_free()


func repair_price(defense: Node) -> int:
	return ceili(defense.spent * defense.missing_share() * (1.0 - _bargain(defense)))


func _bargain(defense: Node) -> float:
	var best := 0.0
	if defense.rubble:
		for recycler in get_tree().get_nodes_in_group("siege_recyclers"):
			best = maxf(best, recycler.cheaper(defense))
	return best


func hp_after_repair(player: Node, defense: Node) -> int:
	var paid := minf(float(bp_of(player)) / maxi(repair_price(defense), 1), 1.0)
	return defense.hp + ceili((defense.max_hp - defense.hp) * paid)


func try_repair(player: Node, defense: Node) -> bool:
	var pay := mini(repair_price(defense), bp_of(player))
	if defense.rubble or not can_build() or pay == 0:
		return false
	var after := hp_after_repair(player, defense)
	spend_bp(player, pay)
	defense.hp = after
	return true


func try_rebuild(player: Node, defense: Node) -> bool:
	if not defense.rubble or not can_build() or (defense.solid and _enemy_on(defense.rect())):
		return false
	var bargain := _bargain(defense)
	if not spend_bp(player, repair_price(defense)):
		return false
	# Or rebuilding cheaply and selling would pay.
	defense.resale *= 1.0 - bargain
	defense.set_rubble(false)
	if defense.solid:
		flow.set_occupied(defense.rect(), defense)
		_flow_dirty = true
	return true


func _prepare_player(player: Player) -> void:
	player.collision_mask |= PhysicsLayers.WALLS | PhysicsLayers.FENCES


func on_map(at: Vector2) -> bool:
	return map.is_floor_at(at)


# A lane that grows can put a wall where a player stands.
func nearest_on_map(at: Vector2) -> Vector2:
	var back: Vector2 = map.nearest_floor(at)
	return back if back != Vector2.ZERO else PLAYER_START


func _home_spot(_player: Player) -> Vector2:
	return PLAYER_START


func _prepare_enemy(enemy: Enemy) -> void:
	enemy.collision_mask |= PhysicsLayers.WALLS | PhysicsLayers.FENCES
	enemy.steering = targeting.steer
	enemy.target_picker = targeting.pick
	enemy.confine = _confine


# A crowd can shove one of its own into a wall.
func _confine(enemy: Enemy, from: Vector2) -> void:
	if map.is_floor_at(enemy.global_position):
		return
	enemy.global_position = from if map.is_floor_at(from) else map.nearest_floor(enemy.global_position)


func structure_damage_mult(enemy: Node, structure: Node) -> float:
	return SiegeTargeting.damage_mult(enemy, structure)


func is_attacking(enemy: Node, structure: Node) -> bool:
	return targeting.is_attacking(enemy, structure)


func jams_traps(enemy: Node) -> bool:
	return SiegeTargeting.jams(enemy)


func flow_dist(at: Vector2) -> int:
	return flow.dist_at(at)


# From all round, because right beside a defense the way itself turns aside.
func up_lane(at: Vector2) -> Vector2:
	var points: Array[Vector2] = []
	var mean := 0.0
	for i in UP_LANE_LOOKS:
		var point := at + Vector2.from_angle(TAU * i / UP_LANE_LOOKS) * UP_LANE_REACH
		if flow.dist_at(point) < SiegeTuning.BLOCKER_COST and flow.occupant_at(point) == null:
			points.append(point)
			mean += flow.dist_at(point)
	var up := Vector2.ZERO
	for point in points:
		up += at.direction_to(point) * (flow.dist_at(point) - mean / points.size())
	return up.normalized() if up != Vector2.ZERO else at.normalized()


func _rebuild_flow() -> void:
	_flow_dirty = false
	_flow_timer = SiegeTuning.FLOW_REBUILD_DELAY
	flow.begin(crystal.rect())
	_flow_building = true


func _pickup_blocked_by() -> int:
	return PhysicsLayers.WALLS


func _process(_delta: float) -> void:
	_update_wave_hud()


func _update_wave_hud() -> void:
	if hud == null or siege_waves == null:
		return
	match state:
		State.BUILD:
			var ready := 0
			var up := 0
			for player in all_players:
				if not player.is_dead():
					up += 1
					if builder.is_ready(player):
						ready += 1
			hud.set_wave_label("BUILD · NEXT: WAVE %d / %d%s" % [wave_index + 1, siege_waves.wave_count(),
				"  (%d/%d ready)" % [ready, up] if ready > 0 else ""])
		State.WAVE:
			hud.set_wave_label("WAVE %d / %d · %s" % [wave_index + 1, siege_waves.wave_count(),
				"CLEARED" if is_wave_cleared() else "%d LEFT" % (_enemies_left() + _waiting)])
	hud.set_objective_status("%d / %d" % [crystal.hp, crystal.max_hp])


func _update_camera(weight: float) -> void:
	var nodes := get_tree().get_nodes_in_group("players")
	if nodes.is_empty():
		return
	var rect := Rect2((nodes[0] as Node2D).global_position, Vector2.ZERO)
	for n: Node2D in nodes:
		rect = rect.expand(n.global_position)
	var view := view_size()
	var needed := rect.size + CAMERA_MARGIN
	var zoom := clampf(minf(view.x / needed.x, view.y / needed.y), MIN_ZOOM, 1.0)
	var new_zoom := world_zoom().lerp(Vector2(zoom, zoom), weight)
	camera.zoom = new_zoom * render_scale
	camera.global_position = camera.global_position.lerp(rect.get_center(), weight)


func max_player_spread() -> Vector2:
	return view_size() / MIN_ZOOM - CAMERA_MARGIN
