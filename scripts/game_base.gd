class_name GameBase
extends Node2D
## What the arena game (scripts/game.gd) and the Braid campaign
## (scripts/braid/braid_game.gd) share: spawning the players picked on
## character select, drawing the world through the pixel-art view, adding
## enemies and handing out their resource drops, and the end-of-run score
## summary. Each mode extends this and runs its own rounds (waves in the
## arena, segments and boss fights in Braid).
##
## Both scenes (main.tscn, braid/braid_game.tscn) have the Camera2D, Players,
## HUD and PixelView/Container/Viewport nodes this expects.
##
## Players (scripts/player/character_body.gd) and objectives reach the game
## through the methods here: max_player_spread(), world_mouse_position(),
## spawn_enemy_at(), squad_failed_objective().

const PLAYER_SCENE := preload("res://scenenodethings/player.tscn")
const PlayerBot := preload("res://scripts/player/player_bot.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const ReconnectPrompt := preload("res://scripts/profiles/reconnect_prompt.gd")
const PlayerStats := preload("res://scripts/ui/player_stats.gd")
const WaveSummary := preload("res://scripts/ui/wave_summary.gd")
const HighScores := preload("res://scripts/high_scores.gd")
const CampfireWait := preload("res://scripts/ui/campfire_wait.gd")
const SquadsCountdown := preload("res://scripts/ui/squads_countdown.gd")
const DeathTicker := preload("res://scripts/ui/death_ticker.gd")
const Revives := preload("res://scripts/player/revives.gd")
const MapGuard := preload("res://scripts/player/map_guard.gd")
const ResourcePickup := preload("res://scripts/resource_pickup.gd")
## The difficulty curve both modes share (sets each wave's enemy health).
const DifficultyCurve := preload("res://scripts/waves/difficulty_curve.gd")
## Class Mods, picked after every boss fight but a run's last (both modes).
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const ClassModPicker := preload("res://scripts/class_mods/class_mod_picker.gd")
const DEFAULT_WAVE_SET := "res://data/waves/standard_run.tres"
## Where each player (by slot) starts around the spawn point. A lone player
## starts on it.
const SPAWN_OFFSETS := [Vector2(-24, -24), Vector2(24, -24), Vector2(-24, 24), Vector2(24, 24)]
## How quickly the camera catches up (per second, exponential).
const CAMERA_SPEED := 5.0
## A pack of N enemies (WaveEnemyGroup.cluster) spreads out to about this x
## sqrt(N) pixels around its spawn point.
const CLUSTER_SPACING := 12.0
## Resource pickups from one enemy are scattered this far apart.
const DROP_SCATTER := 8.0
## Reset Position (reset_player): how far out from the spot it's after it
## looks for one with room (px), a spot's room (the side of a square clear of
## walls round it; a player is 26), how far apart it keeps players, and how far
## from danger (an enemy's edge) is far enough.
const RESET_RINGS: Array[float] = [0.0, 28.0, 48.0, 72.0, 96.0, 128.0]
const RESET_ROOM := 36.0
const RESET_SPACE := 20.0
const RESET_DANGER_GAP := 40.0
## Points each unspent resource is worth when the run ends (won or lost).
const POINTS_PER_LEFTOVER_RESOURCE := 5
## Squads game: seconds between the host's clock broadcasts.
const CLOCK_SYNC_INTERVAL := 0.25
## Visibility layer bit of the world (this node and everything under it). The
## main viewport skips it, so the world is only drawn by the pixel-art
## viewport ($PixelView), while the UI (CanvasLayers) stays full resolution.
const WORLD_VISIBILITY_LAYER := 1 << 1

## The waves for this run (Braid borrows each segment's enemies from them).
## Falls back to DEFAULT_WAVE_SET if left empty.
@export var wave_set: WaveSet

@onready var camera: Camera2D = $Camera2D
@onready var players_root: Node2D = $Players
@onready var hud: CanvasLayer = $HUD
## The world is drawn into this low-resolution viewport
## (Global.PIXEL_ART_RESOLUTION, sharing this scene's 2D world), which is
## shown scaled up by a whole number.
@onready var pixel_container: SubViewportContainer = $PixelView/Container
@onready var pixel_viewport: SubViewport = $PixelView/Container/Viewport

var pause_menu: PauseMenu
## Every player in this game, including knocked-out ones (the "players" group
## only holds the living).
var all_players: Array[Node] = []
## A beaten boss's death throes up to the next round's start: nothing hurts
## our players (Player.safe; see set_players_safe).
var players_safe := false
## True when playing a squads game over the LAN.
var squads_game := false
## Squads game: syncs the world with the other squads' games
## (scripts/net/squad_link.gd in the arena, scripts/braid/braid_link.gd in
## Braid), else null.
var link: Node
## Makes our players' Class Mods happen (scripts/class_mods/class_mod_fx.gd);
## added by _spawn_players.
var class_mod_fx: ClassModFx
## Screen pixels per world pixel in the pixel viewport itself: 1 when it
## renders at PIXEL_ART_RESOLUTION and is scaled up afterwards, or the
## whole-number scale when Global.SMOOTH_PIXEL_MOTION renders it at full size
## (the camera zooms in by this much, so the world looks the same size either
## way).
var render_scale := 1.0
## Squads game: other squads' end-of-run results, squad -> results (they can
## arrive before our own summary screen is up).
var _squad_results := {}
## The end-of-run summary while it's up (else null).
var _final_summary: WaveSummary
## Once the run's over: its end-of-run screen as plain data, also kept as
## Global.last_run (character select's {VIEW}). Other squads' results that
## come in later go in it too. {} until then.
var _last_run := {}
## Squads game: the campfire scene while we wait for the other squads (else
## null).
var _campfire: CampfireWait
## Squads game: who went down and which squads are out, in the lower left
## (scripts/ui/death_ticker.gd; else null).
var death_ticker: DeathTicker
## Squads game: true while _squads_countdown counts down.
var _counting_down := false
## Watches for challenges our players earn (scripts/challenges/
## challenge_tracker.gd); added by _spawn_players.
var challenges: ChallengeTracker


func _exit_tree() -> void:
	get_viewport().canvas_cull_mask |= WORLD_VISIBILITY_LAYER


# --- For subclasses to fill in ------------------------------------------------------

## Squads game: our squad round the campfire (scripts/ui/campfire_wait.gd)
## with `text` at the top, until hide_waiting_campfire().
func show_waiting_campfire(text: String) -> void:
	if _campfire:
		_campfire.set_text(text)
		return
	_campfire = CampfireWait.new()
	add_child(_campfire)
	_campfire.open(_campfire_figures(), text)


## Who stands round the waiting campfire: our players, in order.
func _campfire_figures() -> Array[Node]:
	var out: Array[Node] = all_players.filter(func(p: Node) -> bool: return is_instance_valid(p))
	out.sort_custom(func(a: Node, b: Node) -> bool: return a.player_index < b.player_index)
	return out


func hide_waiting_campfire() -> void:
	if _campfire:
		_campfire.close()
		_campfire = null


## Squads game: every squad is ready. Takes the campfire down and counts
## 3, 2, 1 over the (still paused) world (scripts/ui/squads_countdown.gd);
## returns when it's done. Callers ignore another start while
## _counting_down.
func _squads_countdown() -> void:
	hide_waiting_campfire()
	_counting_down = true
	var countdown := SquadsCountdown.new()
	add_child(countdown)
	await countdown.finished
	_counting_down = false


## "+1340 points each": what every player gets for a boss kill worth
## `points` (Boss.kill_points), after their score multiplier.
func _boss_points_text(points: int) -> String:
	var mult: float = all_players[0].score_multiplier if not all_players.is_empty() else 1.0
	return "+%d points each" % roundi(points * mult)


## Squads game: our whole squad is down. The death ticker says so, here and
## in the other squads' games.
func _tell_squad_out() -> void:
	if death_ticker:
		death_ticker.squad_out()


## True while a round is being fought (not between rounds or after the end).
func is_wave_running() -> bool:
	return false


## How far apart (centre to centre, on each axis) our living players can get
## and still all be on screen. Players can't walk further apart than this
## (character_body.gd _stay_on_screen).
func max_player_spread() -> Vector2:
	return view_size()


## Other players (positions) ours must stay on screen with, besides each
## other (character_body.gd _stay_on_screen): a Campaign lane squad's
## team-mates from other games. None by default.
func spread_anchors() -> Array:
	return []


## Spawns an enemy from `scene` at `at` mid-round (a splitter's pieces),
## scaled like the round's enemies and shoved by `knockback`. Returns null
## (and does nothing) between rounds.
func spawn_enemy_at(_scene: PackedScene, _at: Vector2, _elite := false,
		_knockback := Vector2.ZERO) -> Enemy:
	return null


## Squads game: objectives call this when our squad fails one.
func squad_failed_objective(_reason: String) -> void:
	pass


## One of our players was knocked out (connected to each player's `died`).
func _on_player_died(_hit_position: Vector2) -> void:
	pass


## A new player, set up from its character but not yet in the tree.
func _prepare_player(_player: Player) -> void:
	pass


## Whether a player's middle can be at `at`: on the map's ground and not in a
## wall. MapGuard (scripts/player/map_guard.gd) puts back anyone who's
## anywhere else. (The arena is all open ground: Player.move_bounds is its edge.)
func on_map(_at: Vector2) -> bool:
	return true


## The open floor nearest to `at`, which isn't on the map.
func nearest_on_map(at: Vector2) -> Vector2:
	return at


## Where Reset Position puts `player` when nobody else is up to put them by.
func _home_spot(player: Player) -> Vector2:
	return player.move_bounds.get_center()


## How far `at` is from what would hurt a player put there (px): the edge of
## the nearest enemy.
func _danger_gap(at: Vector2) -> float:
	var gap := INF
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		gap = minf(gap, enemy.global_position.distance_to(at) - Deployable.half_extent(enemy))
	return gap


## How enemies are scaled for the number of players (_add_enemy), and for how
## many.
func _enemy_scaling() -> PlayerScaling:
	return wave_set.get_player_scaling()


func _enemy_scaling_count() -> int:
	return _lane_player_count()


func _lane_player_count() -> int:
	return all_players.size()


## A new enemy, scaled (and made elite or not), just before it enters the tree.
func _prepare_enemy(_enemy: Enemy) -> void:
	pass


## `pause_menu`, set up but not yet in the tree (and so not built yet).
func _prepare_pause_menu() -> void:
	pass


## Every point earned this run is multiplied by this (each player's
## score_multiplier); the end-of-run cash-in shows leftover resources worth
## POINTS_PER_LEFTOVER_RESOURCE times it.
func score_multiplier() -> float:
	return 1.0


## Whether this run's scores go in the local high score tables
## (scripts/high_scores.gd). Test runs (Boss Test, strip tests) say no.
func _records_high_scores() -> bool:
	return not Global.dummy_squad \
		and not Global.players.any(func(p: Dictionary) -> bool: return p.get("bot", false))


## One of our players killed one of our enemies at `at` (after the points and
## drops were handed out).
func _after_enemy_killed(killer: Node, at: Vector2, enemy: Enemy) -> void:
	if class_mod_fx:
		class_mod_fx.on_enemy_died(killer, at, enemy)


# --- Class Mods ---------------------------------------------------------------

## Where a bouncing Class Mod shot (Ricochet) bounces in a game without walls:
## the playing field. Empty: walls only (the Campaign).
func shot_bounds() -> Rect2:
	return Rect2()


## Every player picks a Class Mod (scripts/class_mods/class_mod_picker.gd);
## returns once everyone is ready. Call after a boss fight, with the world
## paused. `rng_seed` deals the cards.
func _pick_class_mods(rng_seed: int, title: String) -> void:
	var picker := ClassModPicker.new()
	add_child(picker)
	picker.open(all_players, rng_seed, title)
	await picker.all_ready


## Ends every Class Mod effect left on the field (marks, traps, puddles...).
func _clear_class_mods() -> void:
	if class_mod_fx:
		class_mod_fx.clear()


## Where drops from another squad's enemy that one of our players killed at
## `at` land: where it died (in Braid that can be across a fence, in
## another lane; leftovers are handed out when the wave ends anyway).
func _remote_drop_point(at: Vector2) -> Vector2:
	return at


# --- Players ----------------------------------------------------------------------

## Spawns the players picked on character select (Global.players) under
## $Players, kept inside `bounds`, in formation around the origin. Each gets
## its character's colour, class and starting kit (or the sandbox
## character's hand-set kit). In a squads game, also the death ticker.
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
		var loadout := Global.loadout_for_character(p["character"])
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
		# (The ticker first, so a squad's last player is listed before the
		# squad is out.)
		if death_ticker:
			player.died.connect(func(_at: Vector2) -> void: death_ticker.player_down(player))
		player.died.connect(_on_player_died)
		player.equipment_used.connect(_on_equipment_used)
	class_mod_fx = ClassModFx.new()
	class_mod_fx.setup(self)
	add_child(class_mod_fx)
	for player in all_players:
		class_mod_fx.watch(player)
	# Holding X over a knocked-out player revives them (other squads' too).
	var revives := Revives.new()
	revives.game = self
	add_child(revives)
	# Nothing gets a player off the map.
	var guard := MapGuard.new()
	guard.name = "MapGuard"
	guard.game = self
	add_child(guard)
	challenges = ChallengeTracker.new()
	add_child(challenges)
	challenges.setup(self)


# --- Reset Position ------------------------------------------------------------------

## The pause menu's Reset Position, for a player who's stuck, or lost where
## MapGuard saw nothing wrong: puts `player` beside the nearest player who's up,
## or at _home_spot if nobody is. One who's down stays where they fell, unless
## that's off the map: being carried to a teammate would beat being revived.
func reset_player(player: Player) -> void:
	var by := player.global_position
	if not player.is_dead() or not on_map(by):
		by = _nearest_up(player)
	player.place_at(_clear_spot(by, player))


## Where the nearest other player who's up is, or _home_spot if there's nobody.
func _nearest_up(player: Player) -> Vector2:
	var best := Vector2.INF
	for at in _others_up(player):
		if best == Vector2.INF or at.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = at
	return best if best != Vector2.INF else _home_spot(player)


## Where every other player who's up is: ours, and our lane squad's in other
## games.
func _others_up(player: Player) -> Array[Vector2]:
	var spots := spread_anchors()
	for other: Player in all_players:
		if other != player and not other.is_dead() and not other.dummy:
			spots.append(other.global_position)
	var out: Array[Vector2] = []
	out.assign(spots.filter(on_map))
	return out


## The spot nearest to `by` where `player` has room to stand, out of danger,
## with no wall in between and nobody else on it. If it's dangerous all round,
## the least dangerous of them.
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
			# (Nothing hurts someone who's down.)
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


# --- Reviving -----------------------------------------------------------------------

## Everyone on our side who can be revived when they're down
## (scripts/player/revives.gd): our players (and the tutorial's practice
## teammates).
func revivable_players() -> Array[Node]:
	return all_players


## Whether `player` (one of ours, knocked out) may be revived right now, by a
## teammate or another squad's player (scripts/player/revives.gd).
func can_revive(player: Node) -> bool:
	return is_wave_running() and player.is_dead() and not player.dummy


## `by` (a player's name, from our squad or another) revived our `player`:
## back up with one full heart. If our whole squad was out, it's back in.
## `reviver`: the player who did it, if they're one of ours (challenges).
func revive_player(player: Node, by: String, reviver: Node = null) -> void:
	if not can_revive(player):
		return
	player.revive()  # (one full heart)
	if challenges:
		challenges.revived(player, reviver)
	if death_ticker:
		death_ticker.player_up(player, by)
	_squad_back_in()


## A player of ours was revived: subclasses undo their squad being out (if it
## was), and tell the host.
func _squad_back_in() -> void:
	pass


## Squads game: another squad's player bought a Gift (Items.give_gift):
## each of our players gets their share.
func _on_squads_mode_message(squad: int, data: Array) -> void:
	if squad == Squads.my_squad() or data.size() < 3 or str(data[0]) != "gift":
		return
	var amount := maxi(int(data[1]), 0)
	for player in all_players:
		player.receive_gift(amount, str(data[2]))


## One of our players used their equipment. Squads game: what it put down
## shows up in the other squads' games too (the link: scripts/net/
## equipment_share.gd).
func _on_equipment_used(deployed: Node) -> void:
	if link and link.has_method("share_equipment"):
		link.share_equipment(deployed)


## Adds the pause menu, with every player's stats card, and the "controller
## disconnected" stop (scripts/profiles/reconnect_prompt.gd). Call once the
## players are spawned.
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


## Running the scene straight from the editor: the keyboard and every
## connected controller, as the first characters.
func _default_players() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"slot": 0, "device": Global.KEYBOARD, "character": 0}]
	for joy in Input.get_connected_joypads():
		if result.size() >= Global.MAX_PLAYERS:
			break
		var i := result.size()
		result.append({"slot": i, "device": joy, "character": i})
	return result


# --- Pixel-art view -------------------------------------------------------------

## Renders the world at Global.PIXEL_ART_RESOLUTION: the pixel viewport shares
## this scene's 2D world and has the camera, and the main viewport stops
## drawing the world itself (it only draws the UI layers).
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


## Scales the pixel view up by the largest whole number that fits the window
## (so every world pixel is an even NxN block of screen pixels) and centres it.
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


## Size of the world view in world units (pixels at zoom 1).
func view_size() -> Vector2:
	return Vector2(Global.PIXEL_ART_RESOLUTION)


## The camera's zoom in world terms (1 = PIXEL_ART_RESOLUTION's worth of world
## on screen), leaving out render_scale.
func world_zoom() -> Vector2:
	return camera.zoom / render_scale


## Where the mouse points in the world (the keyboard player aims with it).
func world_mouse_position() -> Vector2:
	return pixel_viewport.canvas_transform.affine_inverse() * pixel_container.get_local_mouse_position()


## World position -> position in the UI layers' coordinates.
func world_to_ui() -> Transform2D:
	return pixel_container.get_global_transform() * pixel_viewport.canvas_transform


## The part of the UI's coordinates the world is shown in.
func world_view_rect() -> Rect2:
	return Rect2(pixel_container.position, Vector2(pixel_viewport.size) * pixel_container.scale)


# --- Enemies and drops ------------------------------------------------------------

## Adds an enemy from `scene` at `at`, scaled by `health_mult` / `speed_mult`
## (and for the number of players), made elite if `elite`.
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


## A splitter's pieces (scripts/enemyai/splitter.gd): one enemy from `scene`
## at each of `spots`, flung along the matching `kicks`, each remembering
## `tag` (the splitter's instance id, meta "split_from", for Splitsville).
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
## When a player picks up a resource, the chance each of their squad mates
## gets a copy too.
const SQUAD_COPY_CHANCE := 0.75


## True while a boss fight is on (its drops are doubled: BOSS_DROP_MULT).
func _boss_fight_running() -> bool:
	return false


func _drop_resources(at: Vector2, count: int) -> void:
	if _boss_fight_running():
		count *= BOSS_DROP_MULT
	for i in count:
		var offset := Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(randf() * TAU) * DROP_SCATTER
		_spawn_resource.call_deferred(at + offset)


func _spawn_resource(at: Vector2) -> void:
	# Drops from an enemy killed in the round's final frame arrive after the
	# field was cleared: hand them straight out instead.
	if not is_inside_tree() or not is_wave_running():
		_on_resource_collected()
		return
	var pickup := new_pickup()
	pickup.position = at  # before add_child, so it never appears at the origin
	add_child(pickup)
	# Campaign Squads game: it shows up in every squad's game (braid_link.gd).
	if link and link.has_method("share_pickup"):
		link.share_pickup(pickup)


## A pickup that pays out to our players when collected (not yet in the tree).
func new_pickup() -> Area2D:
	var pickup := ResourcePickup.new()
	pickup.blocked_by = _pickup_blocked_by()
	pickup.collected.connect(_on_resource_collected)
	return pickup


## Physics layers a pickup's magnet can't pull through (none by default).
func _pickup_blocked_by() -> int:
	return 0


func _on_resource_collected(collector: Node = null) -> void:
	if all_players.is_empty():
		return
	if collector == null or collector not in all_players:
		hand_out_leftover()
		return
	if class_mod_fx:
		class_mod_fx.on_resource_collected(collector)  # Torque III, Recycler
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


# --- End of the run ---------------------------------------------------------------

## End of the run (won or lost): every player's unspent resources become
## points. Returns what the summary screen needs to animate it, as plain data
## so it can be sent to the other squads:
## {"players": [{"label", "slot", "color", "kills", "deaths", "resources" (cashed in),
##   "points_before"}, ...], "stats": [PlayerStats.snapshot(), ...],
##  "damage": [DamageStats.snapshot(), ...], "challenges":
##  [WaveSummary.challenge_row(), ...] (the whole run's, the latest first)}.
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


## Cashes in everyone's resources and opens the end-of-run summary. In a
## squads game it shares our results and has pages for every squad: ours
## first, then the rest in order after ours.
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
		# A page per squad (team), ours first, then the rest in order after it.
		# A team of several games (a shared Campaign lane) is one page, its
		# games' results merged as they come in (WaveSummary.add_results).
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
	# A copy for character select to show again (this session only).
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


## Saves each of our players' final score (after the cash-in) to this mode's
## local high score table. Returns what the high score screen needs (see
## WaveSummary._high_scores), or {} if this run doesn't count. The sandbox
## character's hand-set kit never counts.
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


## "1:23" for `seconds`.
static func _clock_text(seconds: float) -> String:
	var secs := floori(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [secs / 60, secs % 60]


## Makes our players unhurtable (`on`: a boss was beaten, Boss.tick) or
## hurtable again (the next wave or round starting).
func set_players_safe(on: bool) -> void:
	players_safe = on
	for player in all_players:
		if is_instance_valid(player) and player is Player:
			player.safe = on
