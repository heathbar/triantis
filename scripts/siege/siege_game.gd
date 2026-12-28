extends GameBase
## Siege mode (Global.MODE_SIEGE): hold a crystal in a hub against enemies
## coming down lanes, building defenses in between. Design doc (2026-12-12):
## https://claude.ai/artifact/BY3fWUpdFhZiRXhS4CvirB
##
## The run (SiegeTuning.WAVES waves, in acts of WAVES_PER_ACT):
##   build phase -> wave -> summary -> (end of an act: Class Mod pick, the
##   lanes grow) -> shop -> build phase -> ...
## A build phase lasts BUILD_TIME (the first, FIRST_BUILD_TIME) or until
## every player has held Y to say they're ready. A wave lasts until every
## enemy in it is dead. Losing the crystal ends the run; surviving the last
## wave wins. Players who go down stay down until the wave ends (the
## defenses fight on without them).
##
## Local games only for now: one squad, LOCAL_LANES lanes (east and west).
## The map: siege_map.gd. Pathing: siege_flow.gd. What enemies go for:
## siege_targeting.gd. Defenses: siege_defenses.gd / siege_defense.gd.
## Building: siege_builder.gd. Numbers: siege_tuning.gd.
##
## Build points (BP) pay for defenses: START_BP, income every wave, and a
## little for every enemy killed. The squad's defenses can't take more than
## its build cap (defense units, DU).

enum State { BUILD, WAVE, SUMMARY, SHOP, GAME_OVER, VICTORY }

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const SiegeDefenses := preload("res://scripts/siege/siege_defenses.gd")
const SiegeMap := preload("res://scripts/siege/siege_map.gd")
const SiegeFlow := preload("res://scripts/siege/siege_flow.gd")
const SiegeTargeting := preload("res://scripts/siege/siege_targeting.gd")
const SiegeCrystal := preload("res://scripts/siege/siege_crystal.gd")
const SiegeGate := preload("res://scripts/siege/siege_gate.gd")
const SiegeDefense := preload("res://scripts/siege/siege_defense.gd")
const SiegeBuilder := preload("res://scripts/siege/siege_builder.gd")
const SiegeHud := preload("res://scripts/siege/siege_hud.gd")
const BraidShotWalls := preload("res://scripts/braid/braid_shot_walls.gd")
const ActTheme := preload("res://scripts/act_theme.gd")
const Shop := preload("res://scripts/ui/shop.gd")

const CAMERA_MARGIN := Vector2(180, 140)
const MIN_ZOOM := 0.5
## Where players start: just below the crystal.
const PLAYER_START := Vector2(0, 72)
const CRYSTAL_COLOR := Color(0.45, 0.85, 1.0)
const LANE_NAMES := ["EAST", "WEST", "NORTH", "SOUTH"]
## Squad colours for gates (a local game is squad 0).
const GATE_TINT := Color(0.95, 0.75, 0.3)

var state := State.BUILD
var map: Node2D
var flow: RefCounted
var targeting: RefCounted
var crystal: Node2D
var builder: Node2D
var siege_hud: CanvasLayer
var gates: Array = []
## The run's waves (built from the standard run: _build_waves).
var siege_waves: WaveSet
var wave_index := 0
var act := 0
var theme := ""
## The squad's build points.
var bp := 0
var _build_left := 0.0
## This wave's spawns: [{"time", "group", "elite", "count", "lane"}].
var _schedule: Array = []
var _next_spawn := 0
var _elapsed := 0.0
var _last_progress := 0.0
var _flow_dirty := true
var _flow_timer := 0.0
var _wave_start_stats := {}
var _gate_warned := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if Global.players.is_empty():
		Global.players = _default_players()
	_setup_pixel_view()
	squads_game = false
	_rng.seed = Global.run_seed
	theme = ActTheme.ACT_THEMES[_rng.randi() % ActTheme.ACT_THEMES.size()]
	ActTheme.set_theme(theme)
	Global.play_theme_music(ActTheme.current)

	map = SiegeMap.new()
	add_child(map)
	map.setup(Global.run_seed, SiegeTuning.LOCAL_LANES)
	flow = SiegeFlow.new(map)

	crystal = SiegeCrystal.new()
	crystal.game = self
	crystal.position = Vector2.ZERO
	add_child(crystal)
	crystal.destroyed.connect(_on_crystal_destroyed)
	flow.set_occupied(crystal.rect(), crystal)
	for i in map.lanes.size():
		var gate := SiegeGate.new()
		var r: Rect2 = map.lanes[i]["gate"]
		gate.size = r.size
		gate.position = r.get_center()
		gate.lane = i
		gate.tint = GATE_TINT
		gate.game = self
		add_child(gate)
		gate.destroyed.connect(_on_gate_destroyed.bind(gate))
		flow.set_occupied(gate.rect(), gate)
		gates.append(gate)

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
	bp = SiegeTuning.START_BP
	hud.show_objective("Crystal", CRYSTAL_COLOR)
	_rebuild_flow()
	_update_camera(1.0)
	_start_build_phase(SiegeTuning.FIRST_BUILD_TIME)


func _exit_tree() -> void:
	super()
	ActTheme.reset()


# --- Waves --------------------------------------------------------------------

## The standard run's waves with the same difficulty curve; its boss slots
## become big waves (the wave before's enemies, BIG_WAVE_COUNT times over).
func _build_waves() -> WaveSet:
	var standard: WaveSet = load(DEFAULT_WAVE_SET)
	DifficultyCurve.apply(standard)
	var waves := WaveSet.new()
	waves.display_name = "Siege"
	waves.player_scaling = standard.get_player_scaling()
	for i in mini(SiegeTuning.WAVES, standard.waves.size()):
		var source := standard.waves[i]
		var base := source
		var count_mult := 1.0
		var wave := WaveDefinition.new()
		if source.is_boss_wave() and i > 0:
			base = standard.waves[i - 1]
			count_mult = SiegeTuning.BIG_WAVE_COUNT
			wave.display_name = "Big Wave"
		else:
			wave.display_name = source.display_name
		wave.duration = base.duration
		wave.opening_spawn = base.opening_spawn
		wave.spawn_window = base.spawn_window
		wave.enemy_health_multiplier = source.enemy_health_multiplier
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


## Building is allowed in the build phase and during waves.
func can_build() -> bool:
	return state == State.BUILD or state == State.WAVE


func current_wave() -> WaveDefinition:
	return siege_waves.waves[mini(wave_index, siege_waves.waves.size() - 1)]


## The current (or next) wave's enemy health multiplier.
func wave_enemy_health() -> float:
	return current_wave().enemy_health_multiplier


## How much harder enemies hit structures this wave.
func enemy_damage_mult() -> float:
	return 1.0 + SiegeTuning.ENEMY_DAMAGE_SCALING * maxf(wave_enemy_health() - 1.0, 0.0)


func _start_build_phase(seconds: float) -> void:
	state = State.BUILD
	_build_left = seconds
	get_tree().paused = false
	pause_menu.enabled = true
	builder.clear_ready()
	# Everything standing is mended; gates stand again.
	for gate: Node in gates:
		gate.set_broken(false)
		gate.restore()
		flow.set_occupied(gate.rect(), gate)
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		defense.phase_spent = 0
		if not defense.rubble:
			defense.restore()
	_flow_dirty = true
	_gate_warned.clear()
	hud.hide_notice()
	_set_equipment_wave(current_wave())
	_update_wave_hud()


## A player said they're ready: if everyone up is, the wave starts.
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
			"points": player.points, "resources": player.resources}
		player.recharge_equipment()
	_set_equipment_wave(wave)
	# The wave's spawns, a share more per extra lane, dealt out across the lanes.
	var lanes: int = map.lanes.size()
	var base: Array[Dictionary] = wave.build_spawn_schedule(all_players.size(), siege_waves.get_player_scaling())
	var extra := roundi(base.size() * SiegeTuning.EXTRA_LANE_COUNT * (lanes - 1))
	var window := wave.duration * wave.spawn_window
	var entries: Array = []
	for entry in base:
		entries.append(entry.duplicate())
	for i in extra:
		var copy: Dictionary = base[_rng.randi() % base.size()].duplicate() if not base.is_empty() else {}
		if copy.is_empty():
			break
		copy["time"] = _rng.randf() * window
		entries.append(copy)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
	var order := []
	for i in entries.size():
		order.append(i % lanes)
	order.shuffle()
	for i in entries.size():
		entries[i]["lane"] = order[i]
	_schedule = entries
	_next_spawn = 0
	_elapsed = 0.0
	_last_progress = 0.0
	hud.show_wave_start(wave_index, siege_waves.wave_count(), wave.display_name)
	_update_wave_hud()


func _physics_process(delta: float) -> void:
	# The camera follows at the rate the players move (see game.gd).
	_update_camera(1.0 - exp(-CAMERA_SPEED * delta))
	targeting.advance(delta)
	if _flow_dirty:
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
			while _next_spawn < _schedule.size() and _schedule[_next_spawn]["time"] <= _elapsed:
				_spawn_entry(_schedule[_next_spawn])
				_next_spawn += 1
			_check_gates()
			if _next_spawn >= _schedule.size():
				var left := _enemies_left()
				if left == 0:
					_finish_wave()
				elif _elapsed - _last_progress > SiegeTuning.STRAGGLER_TIME:
					_pull_stragglers()


func _spawn_entry(entry: Dictionary) -> void:
	var group: WaveEnemyGroup = entry["group"]
	var wave := current_wave()
	var lane: int = entry["lane"]
	var at: Vector2 = map.spawn_point(lane, _rng)
	var spread := CLUSTER_SPACING * sqrt(float(entry["count"]))
	for i in entry["count"]:
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.0) * spread
		var p: Vector2 = at + offset
		if not map.is_floor_at(p):
			p = at
		var enemy := _add_enemy(group.enemy_scene, p,
			wave.enemy_health_multiplier * group.health_multiplier,
			wave.enemy_speed_multiplier * group.speed_multiplier, entry["elite"])
		enemy.set_meta("siege_lane", lane)


## Splitter pieces and the like, mid-wave.
func spawn_enemy_at(scene: PackedScene, at: Vector2, elite := false,
		knockback := Vector2.ZERO) -> Enemy:
	if not is_inside_tree() or state != State.WAVE:
		return null
	var wave := current_wave()
	var enemy := _add_enemy(scene, at, wave.enemy_health_multiplier, wave.enemy_speed_multiplier, elite)
	enemy.set_meta("siege_lane", maxi(map.lane_at(at), 0))
	enemy.apply_knockback(knockback)
	return enemy


func _enemies_left() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not enemy.is_mirror and not enemy.is_dead():
			count += 1
	return count


## Spawning finished long ago and nothing has died since: anything still
## out is pulled in front of its lane's gate.
func _pull_stragglers() -> void:
	_last_progress = _elapsed
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Enemy or enemy.is_mirror or enemy.is_dead():
			continue
		var lane: int = enemy.get_meta("siege_lane", 0)
		if map.lane_at(enemy.global_position) != lane:
			continue  # (already in the hub, or wandered: leave it)
		var xform: Transform2D = map.lanes[lane]["xform"]
		enemy.global_position = map.nearest_floor(xform * Vector2(SiegeMap.NECK_LENGTH * 0.6, 0.0))


func _check_gates() -> void:
	for gate: Node in gates:
		var low: bool = not gate.is_dead() and gate.hp < gate.max_hp * SiegeTuning.GATE_WARN
		if low and not _gate_warned.get(gate, false):
			_gate_warned[gate] = true
			hud.show_notice("%s GATE UNDER ATTACK" % LANE_NAMES[gate.lane], 3.0)


func _on_gate_destroyed(gate: Node) -> void:
	gate.set_broken(true)
	flow.set_occupied(gate.rect(), null)
	_flow_dirty = true
	hud.show_notice("%s GATE BROKEN!" % LANE_NAMES[gate.lane], 3.0)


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
	targeting.forget(enemy)
	_last_progress = _elapsed
	var big := enemy.is_elite or SiegeTargeting.role_name(enemy) == "brute"
	bp += SiegeTuning.BIG_KILL_BP if big else SiegeTuning.KILL_BP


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

	var income := SiegeTuning.BP_PER_WAVE + SiegeTuning.BP_PER_WAVE_STEP * (index + 1)
	bp += income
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
		var final_summary := _show_final_summary("VICTORY!", Color(1, 0.85, 0.3),
			"The crystal held for all %d waves" % siege_waves.wave_count(), bonus,
			"Press {A} to return to character select")
		await final_summary.continued
		Global.go_to_character_select()
		return

	var summary := WaveSummary.new()
	summary.earned = challenges.take_earned()
	add_child(summary)
	summary.show_summary("WAVE %d HELD" % (index + 1), Color(0.45, 0.95, 0.45),
		"+%d BP     Crystal %d / %d" % [income, crystal.hp, crystal.max_hp], rows, bonus,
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


## On to the next act: its lanes are longer. (A player whose ground is gone is
## moved off it by MapGuard: nearest_on_map.)
func _grow_lanes() -> void:
	act += 1
	map.set_act(act)
	_fit_to_map()
	_refund_buried_defenses()
	_flow_dirty = true


## Keeps the players and the camera to the map as big as it is now.
func _fit_to_map() -> void:
	var bounds: Rect2 = map.bounds()
	camera.limit_left = floori(bounds.position.x - 64)
	camera.limit_top = floori(bounds.position.y - 64)
	camera.limit_right = ceili(bounds.end.x + 64)
	camera.limit_bottom = ceili(bounds.end.y + 64)
	for player in all_players:
		player.move_bounds = bounds


## After the lanes grow: a defense whose ground is gone is refunded.
func _refund_buried_defenses() -> void:
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		var r: Rect2 = defense.rect()
		var ok := true
		for p: Vector2 in [r.position + Vector2(1, 1), r.end - Vector2(1, 1),
				Vector2(r.position.x + 1, r.end.y - 1), Vector2(r.end.x - 1, r.position.y + 1)]:
			if not map.is_floor_at(p):
				ok = false
		if not ok:
			bp += defense.spent
			_remove_defense(defense)


func _set_equipment_wave(wave: WaveDefinition) -> void:
	for player in all_players:
		player.wave_enemy_health = wave.enemy_health_multiplier


## Shots, pickups and equipment go when the wave ends (defenses stay).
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
		})
	return rows


func _on_player_died(_hit_position: Vector2) -> void:
	if state != State.WAVE or not get_tree().get_nodes_in_group("players").is_empty():
		return
	hud.show_notice("Everyone's down! The defenses hold until the wave ends...")


func _game_over(subtitle: String) -> void:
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


# --- Build points, building, selling -------------------------------------------------

func bp_of(_player: Node) -> int:
	return bp


func spend_bp(_player: Node, amount: int) -> bool:
	if amount > bp:
		return false
	bp -= amount
	return true


func du_cap() -> int:
	return SiegeTuning.DU_START + SiegeTuning.DU_PER_ACT * act


func du_used_of(_player: Node) -> int:
	var used := 0
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		used += int(defense.item.get("du", 0))
	return used


## A defense whose footprint holds `at` (rubble too), or null.
func defense_at(at: Vector2) -> Node:
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		if defense.rect().has_point(at):
			return defense
	return null


## Why `item` can't be built at `at` by `player` ("" if it can).
func place_problem(player: Node, item: Dictionary, at: Vector2) -> String:
	if map.footprint_lane(at) == -2:
		return "Can't build here"
	var r := Rect2(at - Vector2.ONE * SiegeTuning.FOOTPRINT / 2.0, Vector2.ONE * SiegeTuning.FOOTPRINT)
	var inner := r.grow(-0.5)
	for defense in get_tree().get_nodes_in_group("siege_defenses"):
		if inner.intersects(defense.rect()):
			return "In the way"
	if item["solid"]:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Enemy and r.grow(enemy.half_extent()).has_point(enemy.global_position):
				return "Enemy in the way"
	if du_used_of(player) + int(item["du"]) > du_cap():
		return "Build cap full"
	if bp_of(player) < int(item["cost"]):
		return "Need %d BP" % item["cost"]
	return ""


func try_place(player: Node, item: Dictionary, at: Vector2) -> void:
	if not can_build() or place_problem(player, item, at) != "":
		return
	var price := int(item["cost"])
	if not spend_bp(player, price):
		return
	var defense := SiegeDefense.new()
	defense.setup(item, player, 0, player.get_attribute("engineering"))
	defense.game = self
	defense.position = at
	defense.spent = price
	defense.phase_spent = price if state == State.BUILD else 0
	add_child(defense)
	defense.destroyed.connect(_on_defense_destroyed.bind(defense))
	if defense.solid:
		flow.set_occupied(defense.rect(), defense)
		_flow_dirty = true


func try_upgrade(player: Node, defense: Node) -> void:
	if not can_build() or defense.rubble or defense.level >= SiegeDefenses.MAX_LEVEL:
		return
	var price := SiegeDefenses.price(defense.item, defense.level)
	if not spend_bp(player, price):
		return
	defense.upgrade(player, player.get_attribute("engineering"))
	defense.spent += price
	if state == State.BUILD:
		defense.phase_spent += price


## What selling `defense` would give back now.
func sell_value(defense: Node) -> int:
	if defense.rubble:
		return 0
	if state == State.BUILD:
		return defense.phase_spent + roundi((defense.spent - defense.phase_spent) * SiegeTuning.SELL_SHARE)
	return roundi(defense.spent * SiegeTuning.SELL_SHARE)


func try_sell(_player: Node, defense: Node) -> void:
	if not can_build():
		return
	bp += sell_value(defense)
	_remove_defense(defense)


func _remove_defense(defense: Node) -> void:
	if defense.solid and not defense.rubble:
		flow.set_occupied(defense.rect(), null)
		_flow_dirty = true
	defense.remove_from_group("siege_defenses")
	defense.remove_from_group("siege_structures")
	defense.queue_free()


func try_rebuild(player: Node, defense: Node) -> void:
	if not defense.rubble or not can_build():
		return
	if defense.solid:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Enemy and defense.rect().grow(enemy.half_extent()).has_point(enemy.global_position):
				return
	if not spend_bp(player, roundi(defense.spent * SiegeTuning.REBUILD_SHARE)):
		return
	defense.set_rubble(false)
	if defense.solid:
		flow.set_occupied(defense.rect(), defense)
		_flow_dirty = true


func nearest_rubble(at: Vector2, reach: float) -> Node:
	var best: Node = null
	var best_d := reach
	for defense in get_tree().get_nodes_in_group("siege_rubble"):
		var d: float = defense.edge_distance(at)
		if d <= best_d:
			best_d = d
			best = defense
	return best


## The nearest damaged defense or standing gate within `reach` of `at`.
func nearest_damaged(at: Vector2, reach: float) -> Node:
	var best: Node = null
	var best_d := reach
	for node in get_tree().get_nodes_in_group("siege_structures"):
		if node == crystal or not node.solid or node.is_dead() or node.hp >= node.max_hp:
			continue
		var d: float = node.edge_distance(at)
		if d <= best_d:
			best_d = d
			best = node
	return best


# --- Enemies --------------------------------------------------------------------

func _prepare_player(player: Player) -> void:
	player.collision_mask |= PhysicsLayers.WALLS | PhysicsLayers.FENCES


func on_map(at: Vector2) -> bool:
	return map.is_floor_at(at)


## (The lanes change shape between acts: someone out in one can have a wall
## built on them.)
func nearest_on_map(at: Vector2) -> Vector2:
	var back: Vector2 = map.nearest_floor(at)
	return back if back != Vector2.ZERO else PLAYER_START


## By the crystal, where the run starts.
func _home_spot(_player: Player) -> Vector2:
	return PLAYER_START


func _prepare_enemy(enemy: Enemy) -> void:
	enemy.collision_mask |= PhysicsLayers.WALLS | PhysicsLayers.FENCES
	enemy.steering = targeting.steer
	enemy.target_picker = targeting.pick
	enemy.confine = _confine


## Undoes a move that left an enemy's middle off the floor (a crowd shoving
## it into a wall).
func _confine(enemy: Enemy, from: Vector2) -> void:
	if map.is_floor_at(enemy.global_position):
		return
	enemy.global_position = from if map.is_floor_at(from) else map.nearest_floor(enemy.global_position)


func structure_damage_mult(enemy: Node, structure: Node) -> float:
	return SiegeTargeting.damage_mult(enemy, structure)


func jams_traps(enemy: Node) -> bool:
	return SiegeTargeting.jams(enemy)


func flow_dist(at: Vector2) -> int:
	return flow.dist_at(at)


func _rebuild_flow() -> void:
	_flow_dirty = false
	_flow_timer = SiegeTuning.FLOW_REBUILD_DELAY
	flow.rebuild(crystal.rect())


## Pickup magnets don't pull through walls.
func _pickup_blocked_by() -> int:
	return PhysicsLayers.WALLS


# --- Camera and HUD -------------------------------------------------------------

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
			hud.set_wave_time(maxf(_build_left, 0.0))
		State.WAVE:
			var left := _enemies_left() + _scheduled_left()
			hud.set_wave_label("WAVE %d / %d · %d LEFT" % [wave_index + 1, siege_waves.wave_count(), left])
			hud.set_wave_time(_elapsed, false)
	hud.set_objective_status("%d / %d     BP %d     DU %d / %d" % [crystal.hp, crystal.max_hp, bp,
		du_used_of(null), du_cap()])


func _scheduled_left() -> int:
	var count := 0
	for i in range(_next_spawn, _schedule.size()):
		count += int(_schedule[i]["count"])
	return count


func _update_camera(weight: float) -> void:
	var nodes := get_tree().get_nodes_in_group("players")
	if nodes.is_empty():
		return
	var rect := Rect2((nodes[0] as Node2D).global_position, Vector2.ZERO)
	for n: Node2D in nodes:
		rect = rect.expand(n.global_position)
		# Building players' cursors stay in view too.
		if builder and builder.is_building(n):
			rect = rect.expand(builder.state(n)["cursor"])
	var view := view_size()
	var needed := rect.size + CAMERA_MARGIN
	var zoom := clampf(minf(view.x / needed.x, view.y / needed.y), MIN_ZOOM, 1.0)
	var new_zoom := world_zoom().lerp(Vector2(zoom, zoom), weight)
	camera.zoom = new_zoom * render_scale
	camera.global_position = camera.global_position.lerp(rect.get_center(), weight)


func max_player_spread() -> Vector2:
	return view_size() / MIN_ZOOM - CAMERA_MARGIN
