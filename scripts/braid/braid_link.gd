extends Node2D
## Connects this squad's Braid game to the other squads' games (squads games
## only; scripts/braid/braid_game.gd adds it). Messages travel through the
## Squads autoload, mostly the same ones the arena game's link uses
## (scripts/net/squad_link.gd), plus Squads.send_mode_message for Braid's own.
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
## and every other copy disappears. Our tide and our end-of-segment sweep only
## act on ours, and we tell the others when they do.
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

const EquipmentShare := preload("res://scripts/net/equipment_share.gd")
const BraidRemotePlayer := preload("res://scripts/braid/braid_remote_player.gd")
const BraidFavour := preload("res://scripts/braid/braid_favour.gd")
const Projectile := preload("res://scripts/projectile.gd")
const Guns := preload("res://scripts/guns.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")
const ClassModFxScript := preload("res://scripts/class_mods/class_mod_fx.gd")
const Blast := preload("res://scripts/equipment/blast.gd")

## Seconds between updates sent to the other squads.
const SEND_INTERVAL := 0.05
## Enemies this close to another squad's view are sent to it.
const VIEW_MARGIN := 80.0
## Most enemies sent to one squad per update, a limit for absurd crowds only
## (the ones nearest its view's centre win). It was 80, which a busy
## junction passes: the ones nearest the cut then dropped in and out of the
## list from update to update, and blinked on the other squad's screen.
const MAX_SENT_ENEMIES := 320
## Enemies per message (19 bytes each, plus about 60 for the message), so
## each fits in one network packet (ENet's 1392 bytes): one sent in pieces
## is lost whole if any piece is. An update with more takes several messages.
const ENEMIES_PER_MESSAGE := 64
## Drop other squads' players and enemies we stop hearing about for this long
## (seconds of play).
const STALE_TIME := 0.5
## A mirror whose enemy hasn't been in an update for this long (seconds of
## play) is dropped: it's moved out of our view (dead ones go at once, by
## enemy_died). Several updates long, so a lost packet or a slow frame on its
## owner's side doesn't make it blink out and back in.
const MIRROR_LINGER := 0.4
## Most events (swings, effects, modded shots) sent in one update: the rest
## of a huge burst are dropped (they're only for show), keeping each update
## inside a packet or two.
const MAX_EVENTS := 40
## Spike traps and burning lines (which last a while) are shown this far
## outside our view too, so walking up to one finds it there.
const LINGER_MARGIN := 320.0

## The game scene (scripts/braid/braid_game.gd).
var game: Node2D
var my_squad := -1

## Every enemy scene the run uses, by resource path (an enemy's kind is its
## index in here: the same in every game).
var _kinds: Array[String] = []
var _scene_cache := {}
var _next_enemy_id := 1
## id -> our enemy.
var _owned := {}
## Vector2i(owner squad, id) -> mirror of another squad's enemy.
var _mirrors := {}
## Same keys -> _clock when an update last listed it (see MIRROR_LINGER).
var _mirror_seen := {}
## Keys of enemies whose death we've heard of -> _clock then. An update sent
## just before the death can arrive after it (the death comes reliably, the
## updates don't): it mustn't bring the enemy back for MIRROR_LINGER.
var _mirror_dead := {}
var _mirrors_heard := {}
## (squad << 4) | slot -> BraidRemotePlayer.
var _remote_players := {}
## Squad -> the world rect its camera shows (from its last "view" message).
var _views := {}
var _pending_shots := []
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
var _send_timer := 0.0
var _clock := 0.0
var _equipment: EquipmentShare
var _next_pickup_id := 1
## id -> our pickup that no one has caught yet (the others have a copy).
var _shared_pickups := {}
## [id, position] of our new pickups, sent to everyone next physics frame.
var _new_pickups := []
## Vector2i(owner squad, id) -> mirror of another squad's pickup.
var _pickup_mirrors := {}


## Call before adding to the tree.
func setup(game_node: Node2D) -> void:
	game = game_node
	my_squad = Squads.my_squad()
	for wave in game.wave_set.waves:
		for group in wave.enemy_groups:
			if group.enemy_scene:
				_add_kind(group.enemy_scene)
	_kinds.sort()


func _add_kind(scene: PackedScene) -> void:
	if scene.resource_path in _kinds:
		return
	_kinds.append(scene.resource_path)
	var probe := scene.instantiate()
	var child: Variant = probe.get("child_scene")
	probe.free()
	if child is PackedScene:
		_add_kind(child)


func _ready() -> void:
	Squads.remote_players.connect(_on_remote_players)
	Squads.remote_enemies.connect(_on_remote_enemies)
	Squads.enemy_hit.connect(_on_enemy_hit)
	Squads.enemy_died.connect(_on_enemy_died)
	Squads.mode_message.connect(_on_mode_message)
	Squads.roster_changed.connect(_forget_departed_squads)
	_equipment = EquipmentShare.new()
	_equipment.game = game
	_equipment.to_shared = _same_place
	_equipment.to_local = _same_place
	_equipment.can_see = _in_view
	add_child(_equipment)
	for player in game.all_players:
		player.swing_started.connect(_on_swing.bind(player))
	ModShot.echo = _on_mod_shot
	Visuals.echo = _on_visual
	ModArt.echo = _on_art


func _exit_tree() -> void:
	ModShot.echo = Callable()
	Visuals.echo = Callable()
	ModArt.echo = Callable()


## One of our players used their equipment (game_base.gd): what it put down
## shows up in the other squads' games too.
func share_equipment(deployed: Node) -> void:
	_equipment.share(deployed)


## Every game builds the same level: positions need no converting.
func _same_place(at: Vector2) -> Vector2:
	return at


func _in_view(at: Vector2) -> bool:
	return game.view_rect().grow(VIEW_MARGIN).has_point(at)


func _physics_process(delta: float) -> void:
	_clock += delta
	_send_timer -= delta
	if _send_timer <= 0.0:
		_send_timer = SEND_INTERVAL
		_send_players()
		Squads.send_mode_message(-1, ["view", game.view_rect()], false)
		if game.is_wave_running():
			_send_enemies()
	_send_new_pickups()
	_forget_stale()


# --- Players ------------------------------------------------------------------

## One of our players fired (connected to each player's shot_fired), or a
## mounted turret did (`gun_id` names the gun it looks like). A shot a Class
## Mod swapped for its own (already out of "projectiles") isn't sent: the
## mod's shot is (_on_mod_shot); only its bang is ("gunshot"), so team-mates
## still hear a modded gun, a Flamethrower or an Arcane Staff.
func report_shot(shot: Node, gun_id := "") -> void:
	if not shot.is_in_group("projectiles"):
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


## The gun id in a remote player's state ("" from an older build).
static func _gun_of(state: Array) -> String:
	return str(state[6]) if state.size() >= 7 else ""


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

## One of our new enemies, before it enters the tree.
func register_enemy(enemy: Node, scene_path: String) -> void:
	enemy.net_id = _next_enemy_id
	_next_enemy_id += 1
	enemy.net_kind = maxi(_kinds.find(scene_path), 0) * 2 + int(enemy.is_elite)
	_owned[enemy.net_id] = enemy


func _send_enemies() -> void:
	for id in _owned.keys():
		var enemy: Variant = _owned[id]
		if not is_instance_valid(enemy) or enemy.is_dead():
			_owned.erase(id)
	for squad in Squads.squads_present():
		if squad == my_squad or not _views.has(squad):
			continue
		var near: Rect2 = (_views[squad] as Rect2).grow(VIEW_MARGIN)
		var picked := []
		for id in _owned:
			if near.has_point(_owned[id].global_position):
				picked.append(id)
		if picked.size() > MAX_SENT_ENEMIES:
			var centre := near.get_center()
			picked.sort_custom(func(a, b): return _owned[a].global_position.distance_squared_to(centre) \
				< _owned[b].global_position.distance_squared_to(centre))
			picked.resize(MAX_SENT_ENEMIES)
		# (Nothing near: nothing to send. Their mirrors of ours time out.)
		for first in range(0, picked.size(), ENEMIES_PER_MESSAGE):
			var ids := PackedInt32Array()
			var positions := PackedVector2Array()
			var kinds := PackedByteArray()
			var states := PackedByteArray()
			var healths := PackedInt32Array()
			var statuses := PackedByteArray()
			for k in range(first, mini(first + ENEMIES_PER_MESSAGE, picked.size())):
				var id: int = picked[k]
				var enemy: Variant = _owned[id]
				ids.append(id)
				positions.append(enemy.global_position)
				kinds.append(enemy.net_kind)
				states.append(enemy.net_state())
				healths.append(enemy.damage_to_kill())
				statuses.append(enemy.net_status())
			Squads.send_enemies(squad, game.round_index(), ids, positions, kinds, states, healths, statuses)


func _on_remote_enemies(owner_squad: int, wave: int, ids: PackedInt32Array,
		positions: PackedVector2Array, kinds: PackedByteArray, states: PackedByteArray,
		healths: PackedInt32Array, statuses: PackedByteArray) -> void:
	if owner_squad == my_squad or not game.is_wave_running() or wave != game.round_index():
		return
	_mirrors_heard[owner_squad] = _clock
	# One message of an update (a big one takes several): what isn't in it
	# may be in the next, so nothing goes here. Mirrors left out of updates
	# time out (MIRROR_LINGER, _forget_stale).
	for i in mini(ids.size(), mini(positions.size(), kinds.size())):
		var key := Vector2i(owner_squad, ids[i])
		if _mirror_dead.has(key):
			continue
		var mirror: Variant = _mirrors.get(key)
		if mirror != null and is_instance_valid(mirror):
			mirror.mirror_report(positions[i])
		else:
			mirror = _make_mirror(owner_squad, ids[i], kinds[i], positions[i])
			if mirror:
				_mirrors[key] = mirror
		if mirror:
			_mirror_seen[key] = _clock
		if mirror and i < states.size():
			mirror.mirror_state(states[i])
		if mirror and i < healths.size():
			mirror.mirror_health(healths[i])
		if mirror and i < statuses.size():
			mirror.mirror_status(statuses[i])


func _make_mirror(owner_squad: int, id: int, kind: int, at: Vector2) -> Node:
	var kind_index := kind >> 1
	if kind_index >= _kinds.size():
		return null
	var path := _kinds[kind_index]
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var node := (_scene_cache[path] as PackedScene).instantiate()
	if not node is Enemy:
		node.free()
		return null
	var mirror: Enemy = node
	mirror.is_mirror = true
	mirror.forward_hit = _on_mirror_hit.bind(owner_squad, id)
	mirror.forward_status = _on_mirror_status.bind(owner_squad, id)
	mirror.forward_shove = _on_mirror_shove.bind(owner_squad, id)
	var wave: WaveDefinition = game.segment_wave
	if wave:
		mirror.apply_modifiers(wave.enemy_health_multiplier, wave.enemy_speed_multiplier)
	if kind & 1:
		mirror.make_elite(game.player_scaling)
	mirror.mirror_report(at)
	add_child(mirror)
	return mirror


func _remove_mirror(key: Vector2i) -> void:
	var mirror: Variant = _mirrors.get(key)
	_mirrors.erase(key)
	_mirror_seen.erase(key)
	if mirror != null and is_instance_valid(mirror):
		mirror.remove_from_group("enemies")
		mirror.queue_free()


func _on_mirror_hit(amount: int, source: Node, knockback: Vector2,
		owner_squad: int, id: int) -> void:
	var slot := -1
	if is_instance_valid(source) and "player_index" in source:
		slot = source.player_index
	Squads.send_enemy_hit(owner_squad, id, amount, slot, knockback)


## One of our players froze, slowed or put to sleep a mirror: that's for its
## owner to apply too (Enemy.forward_status).
func _on_mirror_status(kind: String, mult: float, seconds: float,
		owner_squad: int, id: int) -> void:
	Squads.send_mode_message(owner_squad, ["enemy_status", id, kind, mult, seconds])


## One of our players shoved a mirror (a Class Mod's pull or throw): its
## owner moves it (Enemy.forward_shove).
func _on_mirror_shove(knockback: Vector2, owner_squad: int, id: int) -> void:
	Squads.send_mode_message(owner_squad, ["enemy_shove", id, knockback])


## Another squad's player froze, slowed or put to sleep one of our enemies.
func _apply_enemy_status(data: Array) -> void:
	if data.size() < 5 or not game.is_wave_running():
		return
	var enemy: Variant = _owned.get(int(data[1]))
	if enemy == null or not is_instance_valid(enemy) or enemy.is_dead():
		return
	if str(data[2]) == "sleep":
		enemy.apply_sleep(float(data[4]))
	else:
		enemy.apply_slow(clampf(float(data[3]), 0.0, 1.0), float(data[4]))


func _on_enemy_hit(shooter_squad: int, id: int, amount: int, shooter_slot: int,
		knockback: Vector2) -> void:
	if not game.is_wave_running():
		return
	var enemy: Variant = _owned.get(id)
	if enemy != null and is_instance_valid(enemy) and not enemy.is_dead():
		enemy.take_remote_damage(amount, shooter_squad, shooter_slot, knockback)


## One of our enemies died (braid_game.gd calls this). Returns true if another
## squad's player killed it (the kill and drops are theirs).
## Its drops fall here either way (shared with everyone: share_pickup), so the
## killer's game is told it dropped nothing.
func owned_enemy_died(enemy: Node, at: Vector2) -> bool:
	_owned.erase(enemy.net_id)
	var killer: Vector2i = enemy.remote_killer
	Squads.send_enemy_died(enemy.net_id, killer.x, killer.y,
		enemy.points_value, 0, at)
	if killer.x >= 0:
		game._drop_resources(at, enemy.resource_drops)
	return killer.x >= 0


func _on_enemy_died(owner_squad: int, id: int, killer_squad: int, killer_slot: int,
		points: int, drops: int, at: Vector2) -> void:
	var mirror: Variant = _mirrors.get(Vector2i(owner_squad, id))
	if mirror != null and is_instance_valid(mirror) and game.is_wave_running():
		mirror.mirror_died(at)
	_remove_mirror(Vector2i(owner_squad, id))
	_mirror_dead[Vector2i(owner_squad, id)] = _clock
	if killer_squad == my_squad:
		game.credit_remote_kill(killer_slot, points, drops, at)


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
	# Swallowed by the tide, or swept up at the end: no one else gets it.
	pickup.tree_exiting.connect(_settle_pickup.bind(id, -1))
	_new_pickups.append([id, pickup.global_position])


## One of our players caught `pickup`: if it's ours, it's taken (tell
## everyone); if it's a mirror, ask its owner for it.
func pickup_caught(pickup: Node2D) -> void:
	if pickup.is_mirror:
		Squads.send_mode_message(pickup.owner_squad, ["claim", pickup.share_id])
	else:
		_settle_pickup(pickup.share_id, my_squad)


## Our new pickups, to everyone.
func _send_new_pickups() -> void:
	if not _new_pickups.is_empty():
		Squads.send_mode_message(-1, ["drops", _new_pickups])
		_new_pickups = []


## Our pickup `id` is settled: `by` squad got it (-1: no one else). Tells
## everyone, once (after the drop itself, which may not have gone yet).
func _settle_pickup(id: int, by: int) -> void:
	if not _shared_pickups.has(id):
		return
	_shared_pickups.erase(id)
	_send_new_pickups()
	Squads.send_mode_message(-1, ["taken", id, by])


## Squad `squad` caught its copy of our pickup `id`: first come, first served.
func _on_pickup_claim(squad: int, id: int) -> void:
	var pickup: Variant = _shared_pickups.get(id)
	if pickup == null or not is_instance_valid(pickup):
		# Already settled: the answer is on its way (or long arrived).
		return
	_settle_pickup(id, squad)
	pickup.vanish()


## Another squad's new pickups: copies of them here.
func _on_remote_drops(owner_squad: int, drops: Array) -> void:
	if not game.is_wave_running():
		return
	for d in drops:
		if not (d is Array and d.size() >= 2 and d[1] is Vector2):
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


## Another squad's pickup `id` is settled: ours if `by` is us, else gone.
func _on_pickup_taken(owner_squad: int, id: int, by: int) -> void:
	var key := Vector2i(owner_squad, id)
	var mirror: Variant = _pickup_mirrors.get(key)
	_pickup_mirrors.erase(key)
	if mirror == null or not is_instance_valid(mirror):
		return
	if by == my_squad:
		mirror.grant()
	else:
		mirror.vanish()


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


## The segment is over and the field is being cleared: forget its enemies.
func clear_wave() -> void:
	for key in _mirrors.keys():
		_remove_mirror(key)
	_mirror_seen.clear()
	_mirror_dead.clear()
	_mirrors_heard.clear()
	_owned.clear()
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


func _on_mode_message(squad: int, data: Array) -> void:
	if data.is_empty() or squad == my_squad:
		return
	match str(data[0]):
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
		"enemy_status":
			_apply_enemy_status(data)
		"enemy_shove":
			if data.size() >= 3 and data[2] is Vector2 and game.is_wave_running():
				var enemy: Variant = _owned.get(int(data[1]))
				if enemy != null and is_instance_valid(enemy) and not enemy.is_dead():
					enemy.apply_knockback(data[2])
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


## Other squads' players, by (squad << 4) | slot.
func remote_player_keys() -> Array:
	return _remote_players.keys()


func remote_player(key: int) -> Node2D:
	var proxy: Variant = _remote_players.get(key)
	return proxy if proxy != null and is_instance_valid(proxy) else null


# --- Housekeeping ---------------------------------------------------------------

func _forget_stale() -> void:
	for key in _remote_players.keys():
		var proxy: Variant = _remote_players[key]
		if not is_instance_valid(proxy) or _clock - proxy.heard_at > STALE_TIME:
			_remove_remote_player(key)
	for owner_squad in _mirrors_heard.keys():
		if _clock - _mirrors_heard[owner_squad] > STALE_TIME:
			_mirrors_heard.erase(owner_squad)
			for key in _mirrors.keys():
				if key.x == owner_squad:
					_remove_mirror(key)
	var gone := []
	for key in _mirror_seen:
		if _clock - _mirror_seen[key] > MIRROR_LINGER:
			gone.append(key)
	for key in gone:
		_remove_mirror(key)
	gone.clear()
	for key in _mirror_dead:
		if _clock - _mirror_dead[key] > STALE_TIME:
			gone.append(key)
	for key in gone:
		_mirror_dead.erase(key)


func _forget_departed_squads() -> void:
	var present := Squads.squads_present()
	for key in _remote_players.keys():
		if (key >> 4) not in present:
			_remove_remote_player(key)
	for key in _mirrors.keys():
		if key.x not in present:
			_remove_mirror(key)
	for squad in _views.keys():
		if squad not in present:
			_views.erase(squad)
	for key in _pickup_mirrors.keys():
		if key.x not in present:
			_clear_pickup_mirrors(key.x)


func _remove_remote_player(key: int) -> void:
	var proxy: Variant = _remote_players.get(key)
	_remote_players.erase(key)
	if proxy != null and is_instance_valid(proxy):
		proxy.queue_free()
