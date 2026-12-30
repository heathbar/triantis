extends "res://scripts/net/link_base.gd"
## Connects this squad's Braid game to the other squads' games (squads games
## only; scripts/braid/braid_game.gd adds it). Messages travel through the
## Squads autoload, mostly the same ones the arena game's link uses
## (scripts/net/squad_link.gd), plus Squads.send_mode_message for Braid's own.
## What the two links share is in scripts/net/link_base.gd.
##
## Every game builds the same level, so positions need no converting.
##
## Players: every squad sends its players to everyone, and each game shows the
## others' as BraidRemotePlayers (seen through fences, met in junctions). Their
## shots, melee swings, dashes and Class Mod effects are copied over just for
## show (each game settles what its own players hit).
##
## Lane squads (Squads "teams"): games whose players share a lane. The lane
## host (Squads.lane_host_of) spawns and owns every enemy in the lane, the
## others only show them (mirrors, below); everyone owns their own players.
## Team-mates' players are chased everywhere (not just in junctions), and
## their gunshots and swings are heard. braid_game.gd frames them with the
## camera, counts them for spawning, the lights and who's out.
##
## Views: every squad also sends the part of the world its camera shows. We
## only send a squad the enemies of ours that are in (or near) its view, and it
## shows them as mirrors: they can be shot (through fences too), and hits on
## them go to us, as in the arena game. Whoever lands the final blow gets the
## kill; the drops fall in the game the enemy was in (ours, for our enemies).
##
## Pickups: every pickup that drops in our game is sent to everyone, and each
## other game shows a copy (a mirror, scripts/resource_pickup.gd) that anyone
## may take straight away. We own ours and settle who gets each one: the first squad to
## catch it (with its magnet, or by touch) gets it, we tell everyone who did,
## and every other copy disappears. Which screen caught it mustn't matter to a
## lane squad, so the catcher's lane-mates roll for copies as if they were on
## its screen, and pay themselves for what's left when the segment ends (the
## lane host owns every drop in the lane).
## Freezes, slows and sleeps go to the owner the same way, and mirrors
## show the ones their enemies are under (ice cube, blue tint, moon).
##
## Favours: an airstrike pad one of our players held X on (scripts/braid/
## braid_favour.gd) bombs the squad across the fence; we tell that squad's
## game, which hurts its enemies there as the bombs land.
##
## Equipment: whatever our players' equipment puts down shows up in the
## other squads' games too (scripts/net/equipment_share.gd): Healing Bubbles
## heal their players as well.
##
## Everything here is drawn as a child of this node, at the world origin.

const BraidRemotePlayer := preload("res://scripts/braid/braid_remote_player.gd")
const BraidFavour := preload("res://scripts/braid/braid_favour.gd")
const Projectile := preload("res://scripts/projectile.gd")
const Guns := preload("res://scripts/guns.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")
const ClassModFxScript := preload("res://scripts/class_mods/class_mod_fx.gd")
const Blast := preload("res://scripts/equipment/blast.gd")

## Enemies this close to another squad's view are sent to it.
const VIEW_MARGIN := 80.0
## Most enemies sent to one squad per update, a limit for absurd crowds only
## (the ones nearest its view's centre win). It was 80, which a busy
## junction passes: the ones nearest the cut then dropped in and out of the
## list from update to update, and blinked on the other squad's screen.
const MAX_SENT_ENEMIES := 320
## Most events (swings, effects, modded shots) sent in one update: the rest
## of a huge burst are dropped (they're only for show), keeping each update
## inside a packet or two.
const MAX_EVENTS := 40
## Spike traps and burning lines (which last a while) are shown this far
## outside our view too, so walking up to one finds it there.
const LINGER_MARGIN := 320.0
## In place of the squad that got a pickup. Only a leftover still pays the
## owner's lane-mates.
const PICKUP_LOST := -1
const PICKUP_LEFT_OVER := -2

## Squad -> the world rect its camera shows (from its last "view" message).
var _views := {}
## What our players did since the last update, for the others to show:
## [kind, ...] (see _replay_events).
var _pending_events := []
## True while showing another game's events, so the echo hooks (ModShot,
## Visuals, ModArt) don't send them back out as ours.
var _replaying := false
## The physics frame of the last shot reported, and the players who fired in
## it: a gunshot sound goes with a player's first shot of a frame (one per
## trigger pull, however many pellets).
var _shot_frame := -1
var _shot_slots := {}
## Other games' spike-trap copies by (squad << 4) | slot, oldest first: each
## player has a cap there, and their oldest trap goes, here too.
var _spike_copies := {}
var _next_pickup_id := 1
## id -> our pickup that no one has caught yet (the others have a copy).
var _shared_pickups := {}
## [id, position] of our new pickups, sent to everyone next physics frame.
var _new_pickups := []
## Vector2i(owner squad, id) -> mirror of another squad's pickup. A key goes
## once we've been paid (or not) for it: games end a segment at slightly
## different times, and this keeps a pickup from paying us twice.
var _pickup_mirrors := {}


func _ready() -> void:
	super()
	for player in game.all_players:
		player.swing_started.connect(_on_swing.bind(player))
	ModShot.echo = _on_mod_shot
	Visuals.echo = _on_visual
	ModArt.echo = _on_art


func _exit_tree() -> void:
	ModShot.echo = Callable()
	Visuals.echo = Callable()
	ModArt.echo = Callable()


## Every game builds the same level: positions need no converting (the base
## class's _to_shared / _to_local leave them as they are).
func _can_see(at: Vector2) -> bool:
	return game.view_rect().grow(VIEW_MARGIN).has_point(at)


func _round_index() -> int:
	return game.round_index()


func _physics_process(delta: float) -> void:
	super(delta)
	_send_new_pickups()


func _send_update() -> void:
	_send_players()
	Squads.send_mode_message(-1, ["view", game.view_rect()], false)
	if game.is_wave_running():
		_send_enemies()


# --- Players ------------------------------------------------------------------

## One of our players fired (connected to each player's shot_fired), or a
## mounted turret did (`gun_id` names the gun it looks like). A Class Mod
## shot (a ModShot: a modded gun, a Flamethrower or an Arcane Staff) goes out
## as its own event (_on_mod_shot), so here only its bang is sent
## ("gunshot"), for team-mates to hear.
func report_shot(shot: Node, gun_id := "") -> void:
	if shot.get_script() == ModShot:
		if gun_id.is_empty() and is_instance_valid(shot.shooter) \
				and _first_shot_of_frame(shot.shooter.player_index):
			_add_event(["gunshot", shot.shooter.player_index])
		return
	var slot := -1
	if gun_id.is_empty() and is_instance_valid(shot.shooter):
		gun_id = shot.shooter.gun_id
		slot = shot.shooter.player_index
	_pending_shots.append([shot.global_position, shot.direction, shot.lifetime, gun_id, slot,
		_first_shot_of_frame(slot)])


## True for player `slot`'s first shot this physics frame (-1, a turret:
## never: its sound stays in its own game).
func _first_shot_of_frame(slot: int) -> bool:
	var frame := Engine.get_physics_frames()
	if frame != _shot_frame:
		_shot_frame = frame
		_shot_slots.clear()
	if slot < 0 or _shot_slots.has(slot):
		return false
	_shot_slots[slot] = true
	return true


func _send_players() -> void:
	var states := []
	for player in game.all_players:
		states.append([player.player_index, player.global_position,
			player.body.rotation, player.color, not player.is_dead(), player.skin,
			player.gun_id, player.health, player.max_health, player.display_name()])
	Squads.send_players(states, _pending_shots, _pending_events)
	_pending_shots = []
	_pending_events = []


func _add_event(event: Array) -> void:
	if not _replaying and _pending_events.size() < MAX_EVENTS and game.is_wave_running():
		_pending_events.append(event)


func _is_ours(node: Variant) -> bool:
	return node != null and is_instance_valid(node) and node in game.all_players


## One of our players swung (Player.swing_started): the others see the same
## swing (remote_player.gd show_swing).
func _on_swing(swing: Node, player: Node) -> void:
	_add_event(["swing", player.player_index, [swing.rotation, swing.reach, swing.inner,
		swing.arc, swing.interval, swing.speed, swing.weapon_type, swing.clockwise,
		swing.gun != null]])


## A Class Mod shot just came out (ModShot.echo): one of our players', sent.
func _on_mod_shot(shot: Node) -> void:
	if _is_ours(shot.shooter):
		_add_event(["shot", shot.global_position, shot.direction, shot.lifetime, shot.speed,
			shot.size, shot.tint, shot.wave_art, shot.is_shard])


## A Class Mod effect (Visuals.echo: a ring, line, blast, spike trap or
## burning line), sent. (Only our players' Class Mods make them.)
func _on_visual(kind: String, args: Array) -> void:
	if kind == "spike":
		if _is_ours(args[0]):
			_add_event(["spike", args[0].player_index] + args.slice(1))
	else:
		_add_event([kind] + args)


## A Class Mod animation (ModArt.echo), sent: a dash only if it's one of ours.
func _on_art(kind: String, args: Array) -> void:
	if kind == "play":
		_add_event(["art"] + args)
	elif kind == "dash" and _is_ours(args[0]):
		_add_event(["dash", args[0].player_index, args[1], args[2]])


func _on_remote_players(squad: int, states: Array, shots: Array, events: Array) -> void:
	if squad == my_squad or squad < 0 or squad >= Squads.MAX_SQUADS:
		return
	var mate := Squads.team_of(squad) == Squads.my_team()
	for state in states:
		if not (state is Array and state.size() >= 5):
			continue
		var key := (squad << 4) | int(state[0])
		var proxy: Variant = _remote_players.get(key)
		if proxy == null or not is_instance_valid(proxy):
			proxy = BraidRemotePlayer.new()
			proxy.squad = squad
			proxy.slot = int(state[0])
			proxy.chase_rects = game.chase_rects()
			proxy.setup(state[3], int(state[5]) if state.size() >= 6 else 0)
			proxy.apply(state[1], state[2], state[4], _gun_of(state))
			add_child(proxy)
			_remote_players[key] = proxy
		else:
			proxy.apply(state[1], state[2], state[4], _gun_of(state))
		proxy.teammate = mate
		if state.size() >= 10:
			var now := int(state[7])
			if now < proxy.health and proxy.is_alive():
				proxy.flash_hurt()
			proxy.set_health(now, int(state[8]))
			proxy.player_name = str(state[9])
		proxy.heard_at = _clock
	var view: Rect2 = game.view_rect().grow(VIEW_MARGIN)
	for shot in shots:
		if not (shot is Array and shot.size() >= 3 and shot[0] is Vector2 and view.has_point(shot[0])):
			continue
		_show_shot(shot[0], shot[1], shot[2], str(shot[3]) if shot.size() >= 4 else "")
		# Team-mates' gunshots are heard (once a trigger pull).
		if mate and shot.size() >= 6 and bool(shot[5]):
			var shooter := remote_player((squad << 4) | int(shot[4]))
			if shooter:
				shooter.play_shot()
	if game.is_wave_running():
		_replay_events(squad, events, mate, view)


## Another game's players' events (_add_event), shown if they're in `view`:
## swings (heard too, from team-mates), dashes, Class Mod rings, lines,
## animations, shots and blasts; spike traps and burning lines if they're
## near it (LINGER_MARGIN). Just for show: their own game deals the damage.
func _replay_events(squad: int, events: Array, mate: bool, view: Rect2) -> void:
	var linger := view.grow(LINGER_MARGIN)
	_replaying = true
	for e in events:
		if not (e is Array and e.size() >= 2):
			continue
		match str(e[0]):
			"swing":
				var proxy := remote_player((squad << 4) | int(e[1]))
				if proxy and e.size() >= 3 and e[2] is Array and view.has_point(proxy.position):
					proxy.show_swing(e[2], mate)
			"dash":
				var proxy := remote_player((squad << 4) | int(e[1]))
				if proxy and e.size() >= 4 and e[2] is Vector2 and e[3] is Vector2 \
						and (view.has_point(e[2]) or view.has_point(e[3])):
					ModArt.dash(self, proxy, e[2], e[3])
			"ring":
				if e.size() >= 4 and e[1] is Vector2 and e[3] is Color and view.has_point(e[1]):
					Visuals.ring(self, e[1], float(e[2]), e[3])
			"line":
				if e.size() >= 4 and e[1] is Vector2 and e[2] is Vector2 and e[3] is Color \
						and (view.has_point(e[1]) or view.has_point(e[2])):
					Visuals.line(self, e[1], e[2], e[3])
			"art":
				if e.size() >= 6 and e[2] is Vector2 and view.has_point(e[2]):
					ModArt.play(self, str(e[1]), e[2], float(e[3]), float(e[4]), bool(e[5]))
			"shot":
				if e.size() >= 9 and e[1] is Vector2 and e[2] is Vector2 and e[5] is Vector2 \
						and e[6] is Color and view.has_point(e[1]):
					_show_mod_shot(e)
			"blast":
				if e.size() >= 3 and e[1] is Vector2 and view.has_point(e[1]):
					Blast.spawn(self, e[1], float(e[2]))
			"spike":
				if e.size() >= 6 and e[2] is Vector2 and linger.has_point(e[2]):
					_show_spike((squad << 4) | int(e[1]), e[2], float(e[3]), float(e[4]), int(e[5]))
			"hazard":
				if e.size() >= 6 and e[1] is Vector2 and e[2] is Vector2 and e[5] is Color \
						and (linger.has_point(e[1]) or linger.has_point(e[2])):
					_show_hazard(e[1], e[2], float(e[3]), float(e[4]), e[5])
			"vortex":
				if e.size() >= 4 and e[1] is Vector2 and linger.has_point(e[1]):
					_show_vortex(e[1], float(e[2]), float(e[3]))
			"gunshot":
				# A team-mate's modded gun (its shots come as "shot" events).
				if mate:
					var shooter := remote_player((squad << 4) | int(e[1]))
					if shooter and view.has_point(shooter.position):
						shooter.play_shot()
	_replaying = false


## Another game's player `key` left a spike trap ("spike" event): a copy
## that hurts nothing, keeping to their cap (their oldest goes).
func _show_spike(key: int, at: Vector2, secs: float, slow: float, cap: int) -> void:
	var list: Array = _spike_copies.get(key, []).filter(func(s: Variant) -> bool: return is_instance_valid(s))
	while list.size() >= maxi(cap, 1):
		list.pop_front().queue_free()
	var spike: Node2D = ClassModFxScript.Spike.new()
	spike.cosmetic = true
	spike.left = secs
	spike.slow = slow
	spike.position = at
	add_child(spike)  # (in "deployables": cleared with the field)
	list.append(spike)
	_spike_copies[key] = list


## Another game's burning line ("hazard" event): a copy that hurts nothing.
func _show_hazard(a: Vector2, b: Vector2, radius: float, secs: float, color: Color) -> void:
	var line: Node2D = ClassModFxScript.Hazard.new()
	line.cosmetic = true
	line.position = a
	line.to = b - a
	line.radius = radius
	line.left = secs
	line.color = color
	line.add_to_group("deployables")  # Cleared with the field.
	add_child(line)


## Another game's Void vortex ("vortex" event): a copy that pulls nothing.
func _show_vortex(at: Vector2, radius: float, secs: float) -> void:
	var v: Node2D = ClassModFxScript.Vortex.new()
	v.cosmetic = true
	v.position = at
	v.radius = radius
	v.left = secs
	v.add_to_group("deployables")  # Cleared with the field.
	add_child(v)


## Another squad's shot, just for show (it stops at walls and enemies).
func _show_shot(origin: Vector2, direction: Vector2, lifetime: float, gun_id: String) -> void:
	var shot := Projectile.new()
	shot.cosmetic = true
	shot.cosmetic_bounds = game.level.bounds
	shot.direction = direction
	shot.lifetime = lifetime
	var gun := Guns.get_gun(gun_id)
	shot.speed = gun.get("speed", Projectile.SPEED)
	shot.size = gun.get("size", Projectile.SIZE)
	shot.position = origin
	add_child(shot)


## Another game's Class Mod shot ("shot" event), just for show: it flies
## straight to its range, through everything.
func _show_mod_shot(e: Array) -> void:
	var shot := ModShot.new()
	shot.cosmetic = true
	shot.cosmetic_bounds = game.level.bounds
	shot.position = e[1]
	shot.direction = e[2]
	shot.lifetime = float(e[3])
	shot.speed = float(e[4])
	shot.size = e[5]
	shot.tint = e[6]
	shot.wave_art = str(e[7])
	shot.is_shard = bool(e[8])
	add_child(shot)


## Our team-mates: the other games' players in our lane squad (Squads team).
func teammates() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for key in _remote_players:
		var proxy: Variant = _remote_players[key]
		if is_instance_valid(proxy) and proxy.teammate:
			out.append(proxy)
	return out


## Our team-mates who are up.
func living_teammates() -> Array[Node2D]:
	return teammates().filter(func(p: Node2D) -> bool: return p.is_alive())


## Where each other lane squad is: {team: {"pos": average position of its
## players, "x": its x, "alive": any standing}} (for the HUD and spectating:
## BraidLevel.progress(pos) is how far along it is). Not our own team.
func team_positions() -> Dictionary:
	var sums := {}
	var mine := Squads.my_team()
	for key in _remote_players:
		var proxy: Variant = _remote_players[key]
		if not is_instance_valid(proxy):
			continue
		var team := Squads.team_of(key >> 4)
		if team < 0 or team == mine:
			continue
		var s: Dictionary = sums.get(team, {"sum": Vector2.ZERO, "n": 0, "alive": false})
		s["sum"] += proxy.position
		s["n"] += 1
		s["alive"] = s["alive"] or proxy.is_alive()
		sums[team] = s
	var out := {}
	for team in sums:
		var s: Dictionary = sums[team]
		out[team] = {"pos": s["sum"] / float(s["n"]), "x": s["sum"].x / float(s["n"]), "alive": s["alive"]}
	return out


# --- Enemies ------------------------------------------------------------------

## Our enemies in (or near) each other squad's view, the ones nearest its
## centre if there are more than MAX_SENT_ENEMIES. (Nothing near: nothing to
## send. Their mirrors of ours time out.)
func _send_enemies() -> void:
	_prune_owned()
	for squad in Squads.squads_present():
		if squad == my_squad or not _views.has(squad):
			continue
		var near: Rect2 = (_views[squad] as Rect2).grow(VIEW_MARGIN)
		var picked := _owned_in(near)
		if picked.size() > MAX_SENT_ENEMIES:
			var centre := near.get_center()
			picked.sort_custom(func(a, b): return _owned[a].global_position.distance_squared_to(centre) \
				< _owned[b].global_position.distance_squared_to(centre))
			picked.resize(MAX_SENT_ENEMIES)
		_send_enemy_ids(squad, picked)


func _scale_mirror(mirror: Enemy, elite: bool) -> void:
	var wave: WaveDefinition = game.segment_wave
	if wave:
		mirror.apply_modifiers(wave.enemy_health_multiplier, wave.enemy_speed_multiplier)
	if elite:
		mirror.make_elite(game.player_scaling)


## One of our enemies died (braid_game.gd calls this). Returns true if another
## squad's player killed it (the kill and drops are theirs).
## Its drops fall here either way (shared with everyone: share_pickup), so the
## killer's game is told it dropped nothing.
func owned_enemy_died(enemy: Node, at: Vector2) -> bool:
	_owned.erase(enemy.net_id)
	var killer: Vector2i = enemy.remote_killer
	Squads.send_enemy_died(enemy.net_id, killer.x, killer.y,
		enemy.point_shares(), 0, at)
	if killer.x >= 0:
		game._drop_resources(at, enemy.resource_drops)
	return killer.x >= 0


# --- Pickups --------------------------------------------------------------------

## A pickup just dropped in our game (game_base.gd): ours to settle, and sent
## to everyone.
func share_pickup(pickup: Node2D) -> void:
	var id := _next_pickup_id
	_next_pickup_id += 1
	pickup.share = self
	pickup.share_id = id
	pickup.owner_squad = my_squad
	_shared_pickups[id] = pickup
	pickup.tree_exiting.connect(_settle_pickup.bind(id, PICKUP_LOST))
	_new_pickups.append([id, pickup.global_position])


## One of our players caught `pickup`: if it's ours, it's taken (tell
## everyone); if it's a mirror, ask its owner for it.
func pickup_caught(pickup: Node2D) -> void:
	if pickup.is_mirror:
		Squads.send_mode_message(pickup.owner_squad, ["claim", pickup.share_id])
	else:
		_settle_pickup(pickup.share_id, my_squad)


func pickups_swallowed(pickups: Array[Node2D]) -> void:
	var ids := []
	for pickup in pickups:
		if _shared_pickups.erase(pickup.share_id):
			ids.append(pickup.share_id)
	if ids.is_empty():
		return
	_send_new_pickups()
	Squads.send_mode_message(-1, ["swallowed", ids])


## Our new pickups, to everyone.
func _send_new_pickups() -> void:
	if not _new_pickups.is_empty():
		Squads.send_mode_message(-1, ["drops", _new_pickups])
		_new_pickups = []


func _settle_pickup(id: int, by: int) -> void:
	if not _shared_pickups.has(id):
		return
	_shared_pickups.erase(id)
	# The drop itself may not have gone out yet, and has to arrive first.
	_send_new_pickups()
	Squads.send_mode_message(-1, ["taken", id, by])
	if by in Squads.team_mates():
		game.copy_to_squad()


## Squad `squad` caught its copy of our pickup `id`: first come, first served.
func _on_pickup_claim(squad: int, id: int) -> void:
	var pickup: Variant = _shared_pickups.get(id)
	if pickup == null or not is_instance_valid(pickup):
		# Already settled: the answer is on its way (or long arrived).
		return
	_settle_pickup(id, squad)
	pickup.vanish()


func _on_remote_drops(owner_squad: int, drops: Array) -> void:
	var running: bool = game.is_wave_running()
	for d in drops:
		if not (d is Array and d.size() >= 2 and d[1] is Vector2):
			continue
		if not running:
			# Dropped just as the segment ended, which we heard of first.
			if owner_squad in Squads.team_mates():
				game.hand_out_leftover()
			continue
		var key := Vector2i(owner_squad, int(d[0]))
		if _pickup_mirrors.has(key):
			continue
		var mirror: Node2D = game.new_pickup()
		mirror.is_mirror = true
		mirror.share = self
		mirror.share_id = key.y
		mirror.owner_squad = owner_squad
		mirror.position = d[1]
		_pickup_mirrors[key] = mirror
		game.add_child(mirror)


func _on_pickup_taken(owner_squad: int, id: int, by: int) -> void:
	var key := Vector2i(owner_squad, id)
	if not _pickup_mirrors.has(key):
		return
	var mirror: Variant = _pickup_mirrors[key]
	_pickup_mirrors.erase(key)
	var mates := Squads.team_mates()
	if by in mates:
		game.copy_to_squad()
	elif by == PICKUP_LEFT_OVER and owner_squad in mates:
		game.hand_out_leftover()
	if mirror == null or not is_instance_valid(mirror):
		return
	if by == my_squad:
		mirror.grant()
	else:
		mirror.vanish()


func _on_remote_swallowed(owner_squad: int, ids: Array) -> void:
	var count := 0
	for id in ids:
		var key := Vector2i(owner_squad, int(id))
		if not _pickup_mirrors.has(key):
			continue
		var mirror: Variant = _pickup_mirrors[key]
		_pickup_mirrors.erase(key)
		if is_instance_valid(mirror):
			mirror.vanish()
		count += 1
	if count > 0 and owner_squad in Squads.team_mates():
		game.salvage_from_tide(count)


func _clear_pickup_mirrors(only_squad := -1) -> void:
	for key in _pickup_mirrors.keys():
		if only_squad >= 0 and key.x != only_squad:
			continue
		var mirror: Variant = _pickup_mirrors[key]
		if is_instance_valid(mirror):
			mirror.vanish()
		_pickup_mirrors.erase(key)


## A new act's level: other squads' players may be chased in its rooms.
func new_act() -> void:
	for key in _remote_players:
		var proxy: Variant = _remote_players[key]
		if is_instance_valid(proxy):
			proxy.chase_rects = game.chase_rects()


func clear_wave() -> void:
	super()
	for id: int in _shared_pickups.keys():
		_settle_pickup(id, PICKUP_LEFT_OVER)
	var mates := Squads.team_mates()
	for key: Vector2i in _pickup_mirrors:
		if key.x in mates:
			game.hand_out_leftover()
	_clear_pickup_mirrors()
	_spike_copies.clear()


# --- Favours --------------------------------------------------------------------

## Our player `slot` called an airstrike from `plate`: bomb whoever's across
## the fence (we only see it; their game hurts their enemies, and credits
## us with the kills).
## Every game in the lane squad there is told (its lane host's game hurts the
## enemies; the others just see the bombs).
func send_favour(plate: Node2D, slot: int) -> void:
	var rect: Rect2 = plate.crush_rect()
	BraidFavour.show_crush(self, rect)
	var target: int = game.team_in_lane(plate.target_lane, plate.s)
	if target < 0 or target == Squads.my_team():
		return
	for squad in Squads.team_members(target):
		Squads.send_mode_message(squad, ["favour", rect.position, rect.size, slot])


## Lane host: a door into our lane started opening (BraidDoor.open): our
## team-mates' games open it too, for show (the enemies are ours).
func send_door(door: Node, warning: float, extra: float) -> void:
	var index: int = game.level.doors.find(door)
	if index < 0:
		return
	for squad in Squads.team_mates():
		Squads.send_mode_message(squad, ["door", game.round_index(), index, warning, extra])


func _on_link_message(squad: int, kind: String, data: Array) -> void:
	match kind:
		"view":
			if data.size() >= 2 and data[1] is Rect2:
				_views[squad] = data[1]
		"favour":
			if data.size() >= 4 and game.is_wave_running():
				game.receive_favour(Rect2(data[1], data[2]), squad, int(data[3]))
		"mark":
			# Another squad's Spotter marked one of our enemies.
			if data.size() >= 4 and game.is_wave_running():
				var enemy: Variant = _owned.get(int(data[1]))
				if enemy != null and is_instance_valid(enemy) and game.class_mod_fx:
					game.class_mod_fx.mark(enemy, float(data[2]), float(data[3]))
		"gate":
			# To the host: that squad's checkpoint light (on its plate, or not, or down).
			if data.size() >= 3 and Squads.is_host():
				game._on_squad_plate(squad, int(data[1]), int(data[2]))
		"lights":
			# From the host: every squad's checkpoint light.
			if data.size() >= 3 and data[2] is Dictionary:
				game.on_shop_lights(int(data[1]), data[2])
		"heal":
			# Another squad's Triage shot passed one of our players.
			if data.size() >= 3 and game.is_wave_running():
				game.receive_heal(int(data[1]), int(data[2]))
		"door":
			# Our lane host opened a door into our lane.
			if data.size() >= 5 and int(data[1]) == game.round_index() and game.is_wave_running():
				var doors: Array = game.level.doors
				var index := int(data[2])
				if index >= 0 and index < doors.size() and not doors[index].is_busy():
					doors[index].open(float(data[3]), float(data[4]))
		"drops":
			if data.size() >= 2 and data[1] is Array:
				_on_remote_drops(squad, data[1])
		"claim":
			if data.size() >= 2:
				_on_pickup_claim(squad, int(data[1]))
		"taken":
			if data.size() >= 3:
				_on_pickup_taken(squad, int(data[1]), int(data[2]))
		"swallowed":
			if data.size() >= 2 and data[1] is Array:
				_on_remote_swallowed(squad, data[1])


## One of our Spotters hit `mirror` (another squad's enemy): mark it in its
## owner's game.
func send_mark(mirror: Node, mult: float, secs: float) -> void:
	for key in _mirrors:
		if _mirrors[key] == mirror:
			Squads.send_mode_message(key.x, ["mark", key.y, mult, secs])
			return


## A Triage shot of ours passed `squad`'s player `slot`.
func send_heal(squad: int, slot: int, amount: int) -> void:
	Squads.send_mode_message(squad, ["heal", slot, amount])


func _forget_departed_squads() -> void:
	super()
	var present := Squads.squads_present()
	for squad in _views.keys():
		if squad not in present:
			_views.erase(squad)
	for key in _pickup_mirrors.keys():
		if key.x not in present:
			_clear_pickup_mirrors(key.x)

