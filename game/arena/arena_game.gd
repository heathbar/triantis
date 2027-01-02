extends GameBase

enum State { WAVE, SUMMARY, SHOP, WAITING, BRIEFING, GAME_OVER, VICTORY }

var _squad_fail_reason := ""

const WaveDirector := preload("res://game/waves/wave_director.gd")
const Shop := preload("res://game/ui/shop.gd")
const ENEMY_SPAWN_MARGIN := 50.0
const CAMERA_MARGIN := Vector2(180, 140)
const MIN_ZOOM := 0.35
const SquadLink := preload("res://game/net/squad_link.gd")
const SPAWN_ATTEMPTS := 16
const SPAWN_RING_ATTEMPTS := 8
const SPAWN_EDGE_INSET := 24.0
const SPAWN_OK_TRIES := 24
const CustomRun := preload("res://game/waves/custom_run.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const WAVES_PER_THEME := 5
const GROUND_TEXTURE := preload("res://assets/meadow/environment/background-1.png")
const ObjectiveTutorial := preload("res://game/objectives/objective_tutorial.gd")
const BossIntro := preload("res://game/bosses/boss_intro.gd")
const BossRush := preload("res://game/waves/boss_rush.gd")
const BossTest := preload("res://game/waves/boss_test.gd")

@onready var grass: Sprite2D = $Grass

var grass_bounds := Rect2()

var state := State.WAVE
var director: WaveDirector
var _wave_start_stats := {}
var _clock_sync_timer := 0.0
var objective_every := 0
var _boss_time := 0.0
var boss_test := false
var objective: Node2D


func _ready() -> void:
	if Global.players.is_empty():
		Global.players = _default_players()

	_setup_pixel_view()
	# From the tiled region, not the texture, so a missing texture can't shrink the map.
	var grass_rect := Rect2(Vector2.ZERO, grass.region_rect.size)
	if grass.centered:
		grass_rect.position = -grass_rect.size / 2.0
	grass_bounds = grass.get_global_transform() * grass_rect

	squads_game = Squads.in_game()
	objective_every = Global.objective_every()
	boss_test = BossTest.is_active()

	# Backstop: Camera2D's own limits also stop it rendering past the grass.
	camera.limit_left = floori(grass_bounds.position.x)
	camera.limit_top = floori(grass_bounds.position.y)
	camera.limit_right = ceili(grass_bounds.end.x)
	camera.limit_bottom = ceili(grass_bounds.end.y)

	_spawn_players(grass_bounds)
	_add_pause_menu(boss_test)

	_update_camera(1.0)

	# Enemies placed in the scene by hand would bypass the waves.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()

	if wave_set == null:
		wave_set = load(DEFAULT_WAVE_SET)
	DifficultyCurve.apply(wave_set)
	var test_kit := {}
	if boss_test:
		var test := BossTest.settings()
		var at := BossTest.wave_index(wave_set, test)
		test_kit = {
			"resources": BossTest.estimated_resources(wave_set, at, all_players.size(), test),
			"hearts": BossTest.bonus_hearts(wave_set, at),
			"mod_picks": BossTest.class_mod_picks(wave_set, at),
		}
		wave_set = BossTest.build(wave_set, test)
	elif Global.current_mode() == Global.MODE_CUSTOM:
		wave_set = CustomRun.build(wave_set, Global.current_custom_settings())
	elif Global.current_mode() == Global.MODE_BOSS_RUSH:
		wave_set = BossRush.build(wave_set)
	director = WaveDirector.new()
	director.wave_set = wave_set
	director.spawn_requested.connect(_spawn_enemy)
	director.wave_finished.connect(_on_wave_finished)
	add_child(director)

	if squads_game:
		director.authoritative = Squads.is_host()
		Squads.wave_clock.connect(_on_host_wave_clock)
		Squads.wave_ended.connect(_on_host_wave_ended)
		Squads.wave_begin.connect(_on_squads_wave_begin)
		Squads.all_squads_down.connect(_on_all_squads_down)
		Squads.final_results.connect(_on_squad_final_results)
		var squad_link := SquadLink.new()
		squad_link.setup(self)
		add_child(squad_link)
		link = squad_link
		for player in all_players:
			player.shot_fired.connect(link.report_shot)

	if boss_test:
		for player in all_players:
			if test_kit["hearts"] > 0:
				player.change_attribute("lives", test_kit["hearts"])
				player.restore_all_lives()
			player.add_resources(test_kit["resources"])
		var picks: int = test_kit["mod_picks"]
		if picks > 0:
			state = State.SHOP
			pause_menu.enabled = false
			get_tree().paused = true
		for i in picks:
			await _pick_class_mods(Global.run_seed + i * 7,
				"BOSS TEST: CLASS MOD %d OF %d" % [i + 1, picks])
		if test_kit["resources"] > 0:
			_go_shopping(0)
		else:
			_prepare_wave(0)
	elif Global.current_mode() == Global.MODE_BOSS_RUSH:
		for player in all_players:
			player.add_resources(BossRush.START_RESOURCES)
		_go_shopping(0)
	else:
		_prepare_wave(0)


func _exit_tree() -> void:
	super()
	ActTheme.reset()


func is_wave_running() -> bool:
	return state == State.WAVE


func has_objective(index: int) -> bool:
	if objective_every <= 0 or wave_set.waves[index].is_boss_wave():
		return false
	return (index + 1) % objective_every == 0


func objective_type(index: int) -> Dictionary:
	@warning_ignore("integer_division")
	index = (index + 1) / maxi(1, objective_every) - 1
	return Objective.type_for_wave(Global.run_seed, index, Global.allowed_objectives())


func _prepare_wave(index: int) -> void:
	_apply_theme(index)
	var wave := wave_set.waves[index]
	if _is_boss(index):
		if not squads_game:
			state = State.BRIEFING
			pause_menu.enabled = false
			get_tree().paused = true
			await _boss_intro(index)
	elif has_objective(index) and Global.show_objective_tutorials:
		state = State.BRIEFING
		pause_menu.enabled = false
		get_tree().paused = true
		var tutorial := ObjectiveTutorial.new()
		add_child(tutorial)
		tutorial.play(objective_type(index), squads_game)
		await tutorial.finished
	if squads_game and (index > 0 or has_objective(index) or wave.is_boss_wave()):
		state = State.WAITING
		get_tree().paused = true
		show_waiting_campfire("Waiting for the other squads...")
		Squads.report_ready_for_wave(index)
		return
	_start_wave(index)


func _boss_fight_running() -> bool:
	return state == State.WAVE and objective is Boss


func _is_boss(index: int) -> bool:
	var wave := wave_set.waves[index]
	return wave.is_boss_wave() and Boss.exists(wave.boss_id)


func _boss_intro(index: int) -> void:
	var intro := BossIntro.new()
	intro.skippable = not squads_game
	add_child(intro)
	intro.play(self, camera, wave_set.waves[index].boss_id, Boss.boss_centre(self),
		"Boss Test" if boss_test else "Wave %d" % (index + 1))
	await intro.finished


func _start_wave(index: int) -> void:
	state = State.WAVE
	_squad_fail_reason = ""
	set_players_safe(false)
	get_tree().paused = false
	pause_menu.enabled = true
	_wave_start_stats.clear()
	for player in all_players:
		_wave_start_stats[player] = {
			"kills": player.kills, "deaths": player.deaths, "points": player.points,
			"resources": player.resources,
		}
		player.recharge_equipment()
	challenges.round_started(index + 1 >= ChallengeTracker.UNTOUCHABLE_FROM_WAVE)
	var wave := wave_set.waves[index]
	_set_equipment_wave(wave)
	director.objective = null
	hud.hide_boss()
	if wave.is_boss_wave() and Boss.exists(wave.boss_id):
		objective = Boss.create_boss(wave.boss_id)
		objective.setup(self, index, wave)
		add_child(objective)
		director.objective = objective
		hud.hide_objective()
		hud.show_boss(objective)
		challenges.watch_boss(objective)
	elif has_objective(index):
		var type := objective_type(index)
		objective = Objective.create(type)
		objective.setup(self, index, wave)
		add_child(objective)
		director.objective = objective
		hud.show_objective(type["name"], type["color"])
	else:
		hud.hide_objective()
	director.start_wave(index, all_players.size())
	var subtitle := wave.display_name
	if objective and wave.is_boss_wave():
		subtitle = objective.info["summary"]
	elif objective:
		subtitle = "%s: %s" % [objective.info["name"], objective.info["summary"]]
	hud.show_wave_start(index, wave_set.wave_count(), subtitle,
		"FIGHT!" if objective and wave.is_boss_wave() else "")
	_update_wave_hud()


func _on_wave_finished(index: int, failed := false) -> void:
	if state != State.WAVE:
		return
	if squads_game:
		Squads.end_wave(index, failed)
	var wave := wave_set.waves[index]
	var fail_reason := _objective_fail_reason() if failed else ""
	var boss_points := 0
	var boss_note := ""
	if objective and wave.is_boss_wave() and objective.is_defeated():
		boss_points = objective.kill_points()
		boss_note = "%s defeated in %s     %s" % [objective.info["name"],
			_clock_text(objective.clear_time()), _boss_points_text(boss_points)]
		_boss_time += objective.clear_time()
	_clear_field()
	hud.hide_boss()
	hud.hide_wave_banner()
	hud.hide_notice()
	hud.set_wave_time(0.0)
	hud.hide_objective()

	state = State.SUMMARY
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true
	await EndingNote.wait_for(get_tree())

	if failed:
		_game_over("Wave %d of %d failed: %s" % [index + 1, wave_set.wave_count(), fail_reason],
			_game_over_prompt())
		return

	challenges.round_ended()
	var bonus := _wave_reward(index)
	for player in all_players:
		player.add_points(boss_points)
	var rows := _wave_summary_rows()
	for player in all_players:
		player.add_resources(bonus)
		if wave.bonus_hearts > 0:
			player.change_attribute("lives", wave.bonus_hearts)
		player.restore_all_lives()

	if wave_set.is_final_wave(index):
		state = State.VICTORY
		challenges.game_won(not boss_test and Global.current_mode() == Global.MODE_STANDARD)
		var won := "All %d waves survived" % wave_set.wave_count()
		if boss_test:
			won = boss_note
		elif Global.current_mode() == Global.MODE_BOSS_RUSH:
			won = "All %d bosses defeated in %s" % [wave_set.wave_count(), _clock_text(_boss_time)]
		var final_summary := _show_final_summary("VICTORY!", Color(1, 0.85, 0.3),
			won, bonus, "Press {A} to return to character select")
		await final_summary.continued
		if boss_test or not squads_game:
			Global.go_to_character_select()
		elif Squads.is_host():
			Squads.return_to_lobby()
		else:
			hud.show_notice("Waiting for the host...")
		return

	var summary := WaveSummary.new()
	summary.earned = challenges.take_earned()
	add_child(summary)
	if not boss_note.is_empty():
		summary.show_summary("BOSS DEFEATED", Color(1.0, 0.85, 0.3),
			boss_note, rows, bonus, "Press {A} to continue to the shop", wave.bonus_hearts)
	elif _squad_fail_reason.is_empty():
		summary.show_summary("WAVE %d COMPLETE" % (index + 1), Color(0.45, 0.95, 0.45),
			wave.display_name, rows, bonus, "Press {A} to continue to the shop",
			wave.bonus_hearts)
	else:
		summary.show_summary("WAVE %d SURVIVED" % (index + 1), Color(1.0, 0.6, 0.3),
			"Your squad failed the objective: %s" % _squad_fail_reason, rows, bonus,
			"Press {A} to continue to the shop", wave.bonus_hearts)
	_squad_fail_reason = ""
	await summary.continued
	if wave.is_boss_wave():
		var squad := Squads.my_squad() if squads_game else 0
		await _pick_class_mods(Global.run_seed + index * 7 + squad * 101,
			"WAVE %d CLEARED: CLASS MOD" % (index + 1))
	_go_shopping(index + 1)


func _go_shopping(next_index: int) -> void:
	state = State.SHOP
	pause_menu.enabled = false
	get_tree().paused = true
	_apply_theme(next_index)
	var shop := Shop.new()
	add_child(shop)
	var price_waves := wave_set.price_waves
	var waves_done := price_waves[next_index] if next_index < price_waves.size() else -1
	var next_wave := wave_set.waves[next_index]
	_set_equipment_wave(next_wave)
	var label := ""
	if next_wave.is_boss_wave() and Boss.exists(next_wave.boss_id):
		label = "BOSS: %s" % Boss.boss_info(next_wave.boss_id)["name"]
	elif has_objective(next_index) and objective_every > 1:
		label = "OBJECTIVE: %s" % objective_type(next_index)["name"]
	shop.open(all_players, next_index, wave_set.wave_count(), waves_done, label)
	await shop.all_ready
	_prepare_wave(next_index)


## Before the wave's enemies spawn: they pick their look as they come in.
func _apply_theme(index: int) -> void:
	var theme := CustomRun.CAMPAIGN_THEME
	if Global.current_mode() == Global.MODE_CUSTOM:
		theme = str(Global.current_custom_settings().get("theme", CustomRun.DEFAULT_THEME))
	if theme == CustomRun.CAMPAIGN_THEME:
		var standard_index := wave_set.price_waves[index] if index < wave_set.price_waves.size() else index
		theme = ActTheme.act_theme(floori(standard_index / float(WAVES_PER_THEME)))
	ActTheme.set_theme(theme)
	var boss := wave_set.waves[index].is_boss_wave()
	Global.play_theme_music(ActTheme.current, boss,
		Global.ACT_MUSIC_FADE if index > 0 and not boss else 0.0)
	grass.texture = ActTheme.environment("background", GROUND_TEXTURE)


func _set_equipment_wave(wave: WaveDefinition) -> void:
	for player in all_players:
		player.wave_enemy_health = wave.enemy_health_multiplier


func _wave_reward(index: int) -> int:
	var bonus := wave_set.waves[index].reward()
	if Global.current_mode() == Global.MODE_BOSS_RUSH and not wave_set.is_final_wave(index):
		bonus += BossRush.STIPEND
	return bonus


func _objective_fail_reason() -> String:
	if objective == null:
		return "Objective failed"
	if objective.fail_reason.is_empty():
		objective.outcome()
	return objective.fail_reason if not objective.fail_reason.is_empty() else "Objective failed"


func _on_host_wave_clock(index: int, elapsed: float) -> void:
	if state == State.WAVE and index == director.index:
		director.sync_to(elapsed)


func _on_host_wave_ended(index: int, failed: bool) -> void:
	if state == State.WAVE and index == director.index:
		director.stop()
		_on_wave_finished(index, failed)


func _on_squads_wave_begin(index: int) -> void:
	if state != State.WAITING or _counting_down:
		return
	# The boss entrance goes here so every squad watches it together before the
	# countdown.
	if _is_boss(index):
		_counting_down = true
		hide_waiting_campfire()
		await _boss_intro(index)
		if state != State.WAITING:
			_counting_down = false
			return
	await _squads_countdown()
	if state == State.WAITING:
		_start_wave(index)


func _on_all_squads_down(index: int) -> void:
	if state != State.WAVE:
		return
	_game_over("Every squad fell on wave %d of %d" % [index + 1, wave_set.wave_count()],
		_game_over_prompt())


func _game_over_prompt() -> String:
	if boss_test or not squads_game:
		return "Press {B} to return to character select"
	return "Press {B} to return everyone to character select" if Squads.is_host() \
		else "Waiting for the host...     {B} leave game"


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
		})
	return rows


func shot_bounds() -> Rect2:
	return grass_bounds


## Enemies vanish rather than die, so nobody is paid for them.
func _clear_field() -> void:
	_clear_class_mods()
	if objective:
		objective.queue_free()
		objective = null
	director.objective = null
	if link:
		link.clear_wave()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.remove_from_group("enemies")
		enemy.queue_free()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		pickup.collect()
	for shot in get_tree().get_nodes_in_group("projectiles") + get_tree().get_nodes_in_group("enemy_bullets"):
		shot.queue_free()
	for deployed in get_tree().get_nodes_in_group("deployables"):
		deployed.remove_from_group("decoys")
		deployed.queue_free()


## Another squad's enemy may have died just off our map (shots reach a little
## past the edge).
func _remote_drop_point(at: Vector2) -> Vector2:
	var inset := Vector2(ResourcePickup.RADIUS, ResourcePickup.RADIUS) * 2.0
	return at.clamp(grass_bounds.position + inset, grass_bounds.end - inset)


## Enemies are scaled for the player count the director's wave was set up for.
func _enemy_scaling_count() -> int:
	return director.player_count


func _spawn_enemy(group: WaveEnemyGroup, wave: WaveDefinition, elite: bool, count := 1) -> void:
	if not is_inside_tree():
		return
	var at := _offscreen_spawn_point()
	if objective:
		var from: Vector2 = objective.spawn_point()
		if from != Vector2.INF:
			at = from
	var spread := CLUSTER_SPACING * sqrt(float(count))
	for i in count:
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.3, 1.0) * spread
		_add_enemy(group.enemy_scene, at + offset,
			wave.enemy_health_multiplier * group.health_multiplier,
			wave.enemy_speed_multiplier * group.speed_multiplier, elite)


func spawn_enemy_at(scene: PackedScene, at: Vector2, elite := false,
		knockback := Vector2.ZERO) -> Enemy:
	if not is_inside_tree() or state != State.WAVE or director.wave == null:
		return null
	var enemy := _add_enemy(scene, at, director.wave.enemy_health_multiplier,
		director.wave.enemy_speed_multiplier, elite)
	enemy.apply_knockback(knockback)
	return enemy


## Off screen, so enemies walk in instead of popping in on top of players.
func _offscreen_spawn_point() -> Vector2:
	var p := _offscreen_spawn_try()
	if objective == null or objective.spawn_ok(p):
		return p
	for i in SPAWN_OK_TRIES:
		p = _offscreen_spawn_try()
		if objective.spawn_ok(p):
			return p
	return objective.spawn_fallback(p)


func _offscreen_spawn_try() -> Vector2:
	var half_view := view_size() / world_zoom() / 2.0
	var radius := half_view.length() + ENEMY_SPAWN_MARGIN
	if link:
		return _spawn_point_on_map(half_view, radius)
	return camera.global_position + Vector2.RIGHT.rotated(randf() * TAU) * radius


## Our enemies can't leave our map, so they must spawn on it, and preferably not
## in a strip another squad's map overlaps, or they'd pop in on that squad's
## screen. Points just off screen are tried first, to keep them close to the
## action.
func _spawn_point_on_map(half_view: Vector2, radius: float) -> Vector2:
	var view := Rect2(camera.global_position - half_view, half_view * 2.0).grow(ENEMY_SPAWN_MARGIN)
	var area := grass_bounds.grow(-SPAWN_EDGE_INSET)
	var off_screen: Array[Vector2] = []
	for i in SPAWN_ATTEMPTS:
		var p: Vector2
		if i < SPAWN_RING_ATTEMPTS:
			p = camera.global_position + Vector2.RIGHT.rotated(randf() * TAU) * radius
		else:
			p = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		p = p.clamp(area.position, area.end)
		if not view.has_point(p):
			off_screen.append(p)
	for p in off_screen:
		if not link.is_shared(p):
			return p
	if not off_screen.is_empty():
		return off_screen[0]
	var corners := [area.position, Vector2(area.end.x, area.position.y),
		Vector2(area.position.x, area.end.y), area.end]
	var furthest: Vector2 = corners[0]
	for c: Vector2 in corners:
		if c.distance_squared_to(camera.global_position) > furthest.distance_squared_to(camera.global_position):
			furthest = c
	return furthest


func _on_player_died(_hit_position: Vector2) -> void:
	if state != State.WAVE or not get_tree().get_nodes_in_group("players").is_empty():
		return
	if squads_game:
		if _squad_fail_reason.is_empty():
			hud.show_notice("Squad down! Waiting for the wave to end...")
		else:
			hud.show_notice("Objective failed: %s. Waiting for the wave to end..." % _squad_fail_reason)
		_tell_squad_out()
		Squads.report_squad_down(director.index)
		return
	_game_over("Fell on wave %d of %d" % [director.index + 1, wave_set.wave_count()])


func can_revive(player: Node) -> bool:
	return super(player) and _squad_fail_reason.is_empty()


func _squad_back_in() -> void:
	if squads_game and state == State.WAVE \
			and get_tree().get_nodes_in_group("players").size() == 1:
		hud.hide_notice()
		Squads.report_squad_up(director.index)


func squad_failed_objective(reason: String) -> void:
	if state != State.WAVE:
		return
	_squad_fail_reason = reason
	for player in all_players:
		if not player.is_dead():
			player.take_hit(player.health, player.global_position)


func _records_high_scores() -> bool:
	return super() and not boss_test


func _game_over(subtitle: String, prompt: String = "Press {B} to return to character select") -> void:
	state = State.GAME_OVER
	director.stop()
	if objective:
		objective.queue_free()
		objective = null
		director.objective = null
	hud.hide_wave_banner()
	hud.hide_notice()
	hud.hide_boss()
	# Freeze the world, as between waves, so shots still in flight can't
	# change the scores once they're totted up.
	pause_menu.close()
	pause_menu.enabled = false
	get_tree().paused = true

	var summary := _show_final_summary("GAME OVER", Color(1, 0.25, 0.25), subtitle, 0,
		prompt, true)
	await summary.continued
	if boss_test or not squads_game:
		Global.go_to_character_select()
	elif Squads.is_host():
		Squads.return_to_lobby()
	else:
		Global.go_to_title()


## The camera follows the players at the rate they move (the physics rate):
## moved every rendered frame instead, it glides on between their steps on a
## screen faster than that, and they judder against it.
func _physics_process(delta: float) -> void:
	_update_camera(1.0 - exp(-CAMERA_SPEED * delta))


func _process(delta: float) -> void:
	if state == State.WAVE:
		_update_wave_hud()
		if squads_game and Squads.is_host():
			_clock_sync_timer -= delta
			if _clock_sync_timer <= 0.0:
				_clock_sync_timer = CLOCK_SYNC_INTERVAL
				Squads.send_wave_clock(director.index, director.elapsed())


func _update_wave_hud() -> void:
	var counts_up: bool = objective != null and objective.clock_counts_up()
	hud.set_wave_time(director.time_left, not counts_up)
	if objective:
		hud.set_objective_status(objective.status_text())


func _update_camera(weight: float) -> void:
	var nodes := get_tree().get_nodes_in_group("players")
	if nodes.is_empty():
		return
	var rect := Rect2((nodes[0] as Node2D).global_position, Vector2.ZERO)
	for n: Node2D in nodes:
		rect = rect.expand(n.global_position)

	var view := view_size()
	var needed := rect.size + CAMERA_MARGIN
	var min_zoom := _min_zoom()
	var zoom := clampf(minf(view.x / needed.x, view.y / needed.y), min_zoom, maxf(1.0, min_zoom))

	var new_zoom := world_zoom().lerp(Vector2(zoom, zoom), weight)
	camera.zoom = new_zoom * render_scale
	var center := camera.global_position.lerp(rect.get_center(), weight)
	camera.global_position = _clamp_to_grass(center, view / new_zoom)


func _min_zoom() -> float:
	var view := view_size()
	return maxf(MIN_ZOOM, maxf(view.x / grass_bounds.size.x, view.y / grass_bounds.size.y))


func max_player_spread() -> Vector2:
	return view_size() / _min_zoom() - CAMERA_MARGIN


func place_players(at: Vector2) -> void:
	var area := grass_bounds.grow(-40.0)
	for player in all_players:
		var offset: Vector2 = SPAWN_OFFSETS[player.player_index] if all_players.size() > 1 else Vector2.ZERO
		player.place_at((at + offset).clamp(area.position, area.end))
	_update_camera(1.0)


## The view must never show past the grass.
func _clamp_to_grass(center: Vector2, view: Vector2) -> Vector2:
	var lo := grass_bounds.position + view / 2.0
	var hi := grass_bounds.end - view / 2.0
	return Vector2(
		clampf(center.x, lo.x, hi.x) if lo.x <= hi.x else grass_bounds.get_center().x,
		clampf(center.y, lo.y, hi.y) if lo.y <= hi.y else grass_bounds.get_center().y)
