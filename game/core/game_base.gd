class_name GameBase
extends Node2D

const PLAYER_SCENE := preload("res://game/player/player.tscn")
const PlayerBot := preload("res://game/player/player_bot.gd")
const PauseMenu := preload("res://game/ui/pause_menu.gd")
const ReconnectPrompt := preload("res://game/profiles/reconnect_prompt.gd")
const PlayerStats := preload("res://game/ui/player_stats.gd")
const WaveSummary := preload("res://game/ui/wave_summary.gd")
const HighScores := preload("res://game/core/high_scores.gd")
const CampfireWait := preload("res://game/ui/campfire_wait.gd")
const SquadsCountdown := preload("res://game/ui/squads_countdown.gd")
const DeathTicker := preload("res://game/ui/death_ticker.gd")
const Revives := preload("res://game/player/revives.gd")
const MapGuard := preload("res://game/player/map_guard.gd")
const ResourcePickup := preload("res://game/items/resource_pickup.gd")
const DifficultyCurve := preload("res://game/waves/difficulty_curve.gd")
const ClassModFx := preload("res://game/class_mods/class_mod_fx.gd")
const ClassModPicker := preload("res://game/class_mods/class_mod_picker.gd")
const DEFAULT_WAVE_SET := "res://balance/waves/standard_run.tres"
const SPAWN_OFFSETS := [Vector2(-24, -24), Vector2(24, -24), Vector2(-24, 24), Vector2(24, 24)]
const CAMERA_SPEED := 5.0
const CLUSTER_SPACING := 12.0
const DROP_SCATTER := 8.0
const RESET_RINGS: Array[float] = [0.0, 28.0, 48.0, 72.0, 96.0, 128.0]
const RESET_ROOM := 36.0
const RESET_SPACE := 20.0
const RESET_DANGER_GAP := 40.0
const POINTS_PER_LEFTOVER_RESOURCE := 5
const CLOCK_SYNC_INTERVAL := 0.25
## The main viewport skips this layer, so the world is only drawn by the
## pixel-art viewport while the UI stays at full resolution.
const WORLD_VISIBILITY_LAYER := 1 << 1

@export var wave_set: WaveSet

@onready var camera: Camera2D = $Camera2D
@onready var players_root: Node2D = $Players
@onready var hud: CanvasLayer = $HUD
@onready var pixel_container: SubViewportContainer = $PixelView/Container
@onready var pixel_viewport: SubViewport = $PixelView/Container/Viewport

var pause_menu: PauseMenu
var all_players: Array[Node] = []
var players_safe := false
var squads_game := false
var link: Node
var class_mod_fx: ClassModFx
var render_scale := 1.0
var _squad_results := {}
var _final_summary: WaveSummary
var _last_run := {}
var _campfire: CampfireWait
var death_ticker: DeathTicker
var _counting_down := false
var challenges: ChallengeTracker


func _exit_tree() -> void:
	get_viewport().canvas_cull_mask |= WORLD_VISIBILITY_LAYER


func show_waiting_campfire(text: String) -> void:
	if _campfire:
		_campfire.set_text(text)
		return
	_campfire = CampfireWait.new()
	add_child(_campfire)
	_campfire.open(_campfire_figures(), text)


func _campfire_figures() -> Array[Node]:
	var out: Array[Node] = all_players.filter(func(p: Node) -> bool: return is_instance_valid(p))
	out.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	return out


func hide_waiting_campfire() -> void:
	if _campfire:
		_campfire.close()
		_campfire = null


func _squads_countdown() -> void:
	hide_waiting_campfire()
	_counting_down = true
	var countdown := SquadsCountdown.new()
	add_child(countdown)
	await countdown.finished
	_counting_down = false


func _boss_points_text(points: int) -> String:
	var mult: float = all_players[0].score_multiplier if not all_players.is_empty() else 1.0
	return "+%d points each" % roundi(points * mult)


func _tell_squad_out() -> void:
	if death_ticker:
		death_ticker.squad_out()


func is_wave_running() -> bool:
	return false


func max_player_spread() -> Vector2:
	return view_size()


func spread_anchors() -> Array:
	return []


func spawn_enemy_at(_scene: PackedScene, _at: Vector2, _elite := false,
		_knockback := Vector2.ZERO) -> Enemy:
	return null


func squad_failed_objective(_reason: String) -> void:
	pass


func _on_player_died(_hit_position: Vector2) -> void:
	pass


func _prepare_player(_player: Player) -> void:
	pass


func on_map(_at: Vector2) -> bool:
	return true


func nearest_on_map(at: Vector2) -> Vector2:
	return at


func _home_spot(player: Player) -> Vector2:
	return player.move_bounds.get_center()


func _danger_gap(at: Vector2) -> float:
	var gap := INF
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		gap = minf(gap, enemy.global_position.distance_to(at) - Deployable.half_extent(enemy))
	return gap


func _enemy_scaling() -> PlayerScaling:
	return wave_set.get_player_scaling()


func _enemy_scaling_count() -> int:
	return _lane_player_count()


func _lane_player_count() -> int:
	return all_players.size()


func _prepare_enemy(_enemy: Enemy) -> void:
	pass


func _prepare_pause_menu() -> void:
	pass


func score_multiplier() -> float:
	return 1.0


func _records_high_scores() -> bool:
	return not Global.dummy_squad \
		and not Global.players.any(func(p: Dictionary) -> bool: return p.get("bot", false))


func _after_enemy_killed(killer: Node, at: Vector2, enemy: Enemy) -> void:
	if class_mod_fx:
		class_mod_fx.on_enemy_died(killer, at, enemy)


func shot_bounds() -> Rect2:
	return Rect2()


func _pick_class_mods(rng_seed: int, title: String) -> void:
	var picker := ClassModPicker.new()
	add_child(picker)
	picker.open(all_players, rng_seed, title)
	await picker.all_ready


func _clear_class_mods() -> void:
	if class_mod_fx:
		class_mod_fx.clear()


## In Braid the spot can be across a fence, in another lane; leftovers are handed
## out when the wave ends anyway.
func _remote_drop_point(at: Vector2) -> Vector2:
	return at


func _spawn_players(bounds: Rect2) -> void:
	if squads_game:
		death_ticker = DeathTicker.new()
		add_child(death_ticker)
		Squads.mode_message.connect(_on_squads_mode_message)
	for p in Global.players:
		var player: Player = PLAYER_SCENE.instantiate()
		player.game = self
		player.move_bounds = bounds
		player.player_index = p["slot"]
		player.player_name = p.get("name", "")
		player.profile_id = p.get("profile", "")
		player.device = p["device"]
		player.dummy = Global.dummy_squad
		if p.get("bot", false):
			player.bot = PlayerBot.new()
			player.add_child(player.bot)
		var character: Dictionary = Global.CHARACTERS[p["character"]]
		player.color = character["color"]
		player.skin = p.get("skin", 0)
		player.class_id = character["class"]
		player.kit = p.get("kit", "")
		if p.get("raised_cap", false):
			player.raised_caps = Player.CharacterClasses.raised_caps(player.class_id)
		var loadout := Global.loadout_for_character(p["character"], player.kit)
		player.attributes = loadout["attributes"]
		player.gun_id = loadout["gun"]
		player.gun_level = loadout["gun_level"]
		player.melee_id = loadout["melee"]
		player.melee_level = loadout["melee_level"]
		player.equipment_id = loadout["equipment"]
		player.position = SPAWN_OFFSETS[p["slot"]] if Global.players.size() > 1 else Vector2.ZERO
		_prepare_player(player)
		players_root.add_child(player)
		all_players.append(player)
		hud.add_player(player)
		if loadout["resources"] > 0:
			player.add_resources(loadout["resources"])
		# The ticker first, so a squad's last player is listed before the squad
		# is out.
		if death_ticker:
			player.died.connect(func(_at: Vector2) -> void: death_ticker.player_down(player))
		player.died.connect(_on_player_died)
		player.equipment_used.connect(_on_equipment_used)
	class_mod_fx = ClassModFx.new()
	class_mod_fx.setup(self)
	add_child(class_mod_fx)
	for player in all_players:
		class_mod_fx.watch(player)
	var revives := Revives.new()
	revives.game = self
	add_child(revives)
	var guard := MapGuard.new()
	guard.name = "MapGuard"
	guard.game = self
	add_child(guard)
	challenges = ChallengeTracker.new()
	add_child(challenges)
	challenges.setup(self)


## One who's down stays where they fell, unless that's off the map: being carried
## to a teammate would beat being revived.
func reset_player(player: Player) -> void:
	var by := player.global_position
	if not player.is_dead() or not on_map(by):
		by = _nearest_up(player)
	player.place_at(_clear_spot(by, player))


func _nearest_up(player: Player) -> Vector2:
	var best := Vector2.INF
	for at in _others_up(player):
		if best == Vector2.INF or at.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = at
	return best if best != Vector2.INF else _home_spot(player)


func _others_up(player: Player) -> Array[Vector2]:
	var spots := spread_anchors()
	for other: Player in all_players:
		if other != player and not other.is_dead() and not other.dummy:
			spots.append(other.global_position)
	var out: Array[Vector2] = []
	out.assign(spots.filter(on_map))
	return out


func _clear_spot(by: Vector2, player: Player) -> Vector2:
	var others := _others_up(player)
	var best := by
	var best_gap := -INF
	for ring in RESET_RINGS:
		for k in (12 if ring > 0.0 else 1):
			var at := by + Vector2.RIGHT.rotated(TAU * k / 12.0) * ring
			if not _fits(at, player) or MapGuard.wall_between(get_world_2d(), by, at) \
					or others.any(func(o: Vector2) -> bool: return o.distance_to(at) < RESET_SPACE):
				continue
			var gap := INF if player.is_dead() else _danger_gap(at)
			if gap >= RESET_DANGER_GAP:
				return at
			if gap > best_gap:
				best = at
				best_gap = gap
	return best


func _fits(at: Vector2, player: Player) -> bool:
	if not on_map(at) or not player.move_bounds.grow(-RESET_ROOM / 2.0).has_point(at):
		return false
	var box := RectangleShape2D.new()
	box.size = Vector2.ONE * RESET_ROOM
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, at)
	query.collision_mask = MapGuard.WALLS
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func revivable_players() -> Array[Node]:
	return all_players


func can_revive(player: Node) -> bool:
	return is_wave_running() and player.is_dead() and not player.dummy


func revive_player(player: Node, by: String, reviver: Node = null) -> void:
	if not can_revive(player):
		return
	player.revive()
	if challenges:
		challenges.revived(player, reviver)
	if death_ticker:
		death_ticker.player_up(player, by)
	_squad_back_in()


func _squad_back_in() -> void:
	pass


func _on_squads_mode_message(squad: int, data: Array) -> void:
	if squad == Squads.my_squad() or data.size() < 3 or str(data[0]) != "gift":
		return
	var amount := maxi(int(data[1]), 0)
	for player in all_players:
		player.receive_gift(amount, str(data[2]))


func _on_equipment_used(deployed: Node) -> void:
	if link and link.has_method("share_equipment"):
		link.share_equipment(deployed)


func _add_pause_menu(boss_test := false) -> void:
	pause_menu = PauseMenu.new()
	pause_menu.squads_game = squads_game
	pause_menu.boss_test = boss_test
	pause_menu.players = all_players
	pause_menu.reset_asked.connect(reset_player)
	_prepare_pause_menu()
	add_child(pause_menu)
	var reconnect := ReconnectPrompt.new()
	reconnect.squads_game = squads_game
	reconnect.players = all_players
	add_child(reconnect)


func _default_players() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"slot": 0, "device": Global.KEYBOARD, "character": 0}]
	for joy in Input.get_connected_joypads():
		if result.size() >= Global.MAX_PLAYERS:
			break
		var i := result.size()
		result.append({"slot": i, "device": joy, "character": i})
	return result


func _setup_pixel_view() -> void:
	pixel_viewport.size = Global.PIXEL_ART_RESOLUTION
	pixel_container.size = Vector2(Global.PIXEL_ART_RESOLUTION)
	pixel_viewport.world_2d = get_viewport().world_2d
	camera.custom_viewport = pixel_viewport
	camera.make_current()
	visibility_layer = WORLD_VISIBILITY_LAYER
	get_viewport().canvas_cull_mask &= ~WORLD_VISIBILITY_LAYER
	get_viewport().canvas_transform = Transform2D.IDENTITY
	get_viewport().size_changed.connect(_fit_pixel_view)
	_fit_pixel_view()


func _fit_pixel_view() -> void:
	var res := Vector2(Global.PIXEL_ART_RESOLUTION)
	var screen := Vector2(get_window().size)
	var ui_rect := get_viewport().get_visible_rect()
	if screen.x <= 0.0 or ui_rect.size.x <= 0.0:
		return
	var k := maxf(floorf(minf(screen.x / res.x, screen.y / res.y)), 1.0)
	# The UI is laid out in its own units (Global.BASE_RESOLUTION, scaled to
	# the window), so convert window pixels to those.
	var ui_per_pixel := ui_rect.size.x / screen.x
	var zoom_now := camera.zoom / render_scale
	render_scale = k if Global.SMOOTH_PIXEL_MOTION else 1.0
	pixel_viewport.size = Vector2i(res * render_scale)
	pixel_container.size = res * render_scale
	pixel_container.scale = Vector2.ONE * (k / render_scale) * ui_per_pixel
	camera.zoom = zoom_now * render_scale
	pixel_container.position = ui_rect.position + ((screen - res * k) / 2.0).floor() * ui_per_pixel


func view_size() -> Vector2:
	return Vector2(Global.PIXEL_ART_RESOLUTION)


func world_zoom() -> Vector2:
	return camera.zoom / render_scale


func world_mouse_position() -> Vector2:
	return pixel_viewport.canvas_transform.affine_inverse() * pixel_container.get_local_mouse_position()


func world_to_ui() -> Transform2D:
	return pixel_container.get_global_transform() * pixel_viewport.canvas_transform


func world_view_rect() -> Rect2:
	return Rect2(pixel_container.position, Vector2(pixel_viewport.size) * pixel_container.scale)


func _add_enemy(scene: PackedScene, at: Vector2, health_mult: float, speed_mult: float,
		elite: bool) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	var scaling := _enemy_scaling()
	var count := _enemy_scaling_count()
	enemy.apply_modifiers(health_mult * scaling.health_multiplier(count),
		speed_mult * scaling.speed_multiplier(count))
	if elite:
		enemy.make_elite(scaling)
	_prepare_enemy(enemy)
	if link:
		link.register_enemy(enemy, scene.resource_path)
	enemy.died.connect(_on_enemy_died.bind(enemy))
	# Position before adding to the tree: if it's added first, it briefly exists
	# at the world origin and players there register it as touching them.
	enemy.position = at
	add_child(enemy)
	return enemy


func _on_enemy_died(killer: Node, at: Vector2, enemy: Enemy) -> void:
	pay_point_shares(enemy.point_shares(), Enemy.OUR_SQUAD)
	# Squads game: if another squad's player finished it off, the kill and the
	# drops are theirs (the link tells their game).
	if link and link.owned_enemy_died(enemy, at):
		if challenges:
			challenges.enemy_killed(null, enemy)
		return
	if challenges:
		challenges.enemy_killed(killer if is_instance_valid(killer) else null, enemy)
	if is_instance_valid(killer) and killer is Player:
		killer.record_kill()
	_drop_resources(at, enemy.resource_drops)
	_after_enemy_killed(killer, at, enemy)


func spawn_pieces(scene: PackedScene, spots: Array, kicks: Array, tag: int) -> void:
	for i in spots.size():
		var piece := spawn_enemy_at(scene, spots[i], false, kicks[i])
		if piece:
			piece.set_meta(&"split_from", tag)


func pay_point_shares(shares: Dictionary, squad: int) -> void:
	for player in all_players:
		var amount := float(shares.get(Vector2i(squad, player.player_index), 0.0))
		if amount > 0.0:
			player.add_kill_points(amount)


func credit_remote_kill(slot: int, drops: int, at: Vector2) -> void:
	for player in all_players:
		if player.player_index == slot:
			player.record_kill()
			if challenges:
				challenges.remote_kill(player, at)
	_drop_resources(_remote_drop_point(at), drops)


## Boss fights have few adds, so everything dropped during one comes out
## this many times over.
const BOSS_DROP_MULT := 2
const SQUAD_COPY_CHANCE := 0.75


func _boss_fight_running() -> bool:
	return false


func _drop_resources(at: Vector2, count: int) -> void:
	if _boss_fight_running():
		count *= BOSS_DROP_MULT
	for i in count:
		var offset := Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(randf() * TAU) * DROP_SCATTER
		_spawn_resource.call_deferred(at + offset)


# Not _drop_resources: a boss fight would double it.
func drop_mined(at: Vector2) -> void:
	_spawn_resource.call_deferred(at)


func _spawn_resource(at: Vector2) -> void:
	# Drops from an enemy killed in the round's final frame arrive after the
	# field was cleared: hand them straight out instead.
	if not is_inside_tree() or not is_wave_running():
		_on_resource_collected()
		return
	var pickup := new_pickup()
	pickup.position = at  # before add_child, so it never appears at the origin
	add_child(pickup)
	if link and link.has_method("share_pickup"):
		link.share_pickup(pickup)


func new_pickup() -> Area2D:
	var pickup := ResourcePickup.new()
	pickup.blocked_by = _pickup_blocked_by()
	pickup.collected.connect(_on_resource_collected)
	return pickup


func _pickup_blocked_by() -> int:
	return 0


func _on_resource_collected(collector: Node = null) -> void:
	if all_players.is_empty():
		return
	if collector == null or collector not in all_players:
		hand_out_leftover()
		return
	if class_mod_fx:
		class_mod_fx.on_resource_collected(collector)
	if challenges:
		challenges.pickup(collector)
	collector.harvest(1)
	copy_to_squad(collector)


func copy_to_squad(collector: Node = null) -> void:
	for player in all_players:
		if player != collector and randf() < SQUAD_COPY_CHANCE:
			player.harvest(1)


## Everyone gets the average of a collector's sure thing and the copies, rather
## than one player being drawn as collector: the screens of a shared lane each
## hand out their own part, and couldn't agree on who was drawn.
func hand_out_leftover() -> void:
	var count := _lane_player_count()
	var chance := (1.0 + SQUAD_COPY_CHANCE * (count - 1)) / count
	for player in all_players:
		if randf() < chance:
			player.harvest(1)


func _cash_in_resources() -> Dictionary:
	var players := []
	var stats := []
	var damage := []
	var earned := []
	for player in all_players:
		var entries: Array = challenges.earned_this_run(player)
		entries.reverse()
		earned.append(WaveSummary.challenge_row(player, entries))
		stats.append(PlayerStats.snapshot(player))
		damage.append(DamageStats.snapshot(player))
		var leftover: int = player.resources
		players.append({
			"label": player.display_name(),
			"slot": player.player_index,
			"color": player.color,
			"kills": player.kills,
			"deaths": player.deaths,
			"resources": leftover,
			"points_before": player.points,
		})
		player.spend_resources(leftover, false)
		player.add_points(leftover * POINTS_PER_LEFTOVER_RESOURCE)
	return {"players": players, "stats": stats, "damage": damage, "challenges": earned}


func _show_final_summary(title: String, title_color: Color, subtitle: String,
		bonus: int, prompt: String, back_only := false) -> WaveSummary:
	# The world froze for this in the frame the run ended: the last hit's
	# sounds still play now, not once the menus are gone.
	Global.finish_sfx_while_paused()
	var results := _cash_in_resources()
	var pages: Array[Dictionary] = []
	if squads_game:
		Squads.send_final_results(results)
		var mine := Squads.my_squad()
		var my_team := Squads.my_team()
		# A team of several games (a shared Campaign lane) is one page, its
		# games' results merged as they come in.
		var teams := Squads.teams_present()
		teams.sort_custom(func(a: int, b: int) -> bool:
			return posmod(a - my_team, Squads.MAX_SQUADS) < posmod(b - my_team, Squads.MAX_SQUADS))
		for team: int in teams:
			var members := Squads.team_members(team)
			var page := {"squad": members[0], "name": Squads.team_name(team),
				"color": Squads.team_color(team), "results": {}}
			if members.size() > 1:
				page["squads"] = members
				page["have"] = []
				for squad: int in members:
					var got: Dictionary = results if squad == mine else _squad_results.get(squad, {})
					if not got.is_empty():
						page["results"] = WaveSummary.merge_results(page["results"], got, squad)
						page["have"].append(squad)
			else:
				page["results"] = results if members[0] == mine else _squad_results.get(members[0], {})
			pages.append(page)
	else:
		pages.append({"squad": -1, "name": "", "color": Color.WHITE, "results": results})

	var high_scores := _record_high_scores()
	var points_per_resource := POINTS_PER_LEFTOVER_RESOURCE * score_multiplier()
	_last_run = {"title": title, "title_color": title_color, "subtitle": subtitle,
		"bonus": bonus, "points_per_resource": points_per_resource,
		"squads": pages.duplicate(true), "high_scores": high_scores.duplicate(true)}
	Global.last_run = _last_run

	var summary := WaveSummary.new()
	summary.back_only = back_only
	add_child(summary)
	_final_summary = summary
	summary.show_final(title, title_color, subtitle, bonus, prompt,
		points_per_resource, pages, high_scores)
	return summary


## The sandbox character's hand-set kit never counts.
func _record_high_scores() -> Dictionary:
	if not _records_high_scores():
		return {}
	var entries := []
	for player in all_players:
		if player.class_id == "custom":
			continue
		entries.append({
			"name": player.display_name(),
			"profile": player.profile_id,
			"points": player.points,
			"class": player.class_id,
			"skin": player.skin,
			"color": player.color,
		})
	if entries.is_empty():
		return {}
	var mode := Global.current_mode()
	var new_ids := HighScores.record(mode, entries)
	var mode_name := Global.mode_name(mode)
	return {
		"subtitle": mode_name if mode in [Global.MODE_BRAID, Global.MODE_SIEGE] else "Arena: %s" % mode_name,
		"table": HighScores.load_table(mode),
		"new_ids": new_ids,
	}


func _on_squad_final_results(squad: int, results: Dictionary) -> void:
	_squad_results[squad] = results
	if not _last_run.is_empty():
		WaveSummary.add_results_to(_last_run["squads"], squad, results.duplicate(true))
	if is_instance_valid(_final_summary):
		_final_summary.add_results(squad, results)


static func _clock_text(seconds: float) -> String:
	var secs := floori(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [secs / 60, secs % 60]


func set_players_safe(on: bool) -> void:
	players_safe = on
	for player in all_players:
		if is_instance_valid(player) and player is Player:
			player.safe = on
