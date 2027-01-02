extends "res://game/net/link_base.gd"
## Every game builds the same level, so positions need no converting. Other
## squads' shots, swings and effects are copied over just for show: each game
## settles what its own players hit. Each enemy is settled by the game that owns
## it, and each pickup by the game it dropped in, where the first squad to catch
## it gets it. Which screen caught a pickup mustn't matter to a lane squad, so
## the catcher's lane-mates roll for copies as if they were on its screen, and
## pay themselves for what's left when the segment ends (the lane host owns every
## drop in the lane).

const BraidRemotePlayer := preload("res://game/braid/braid_remote_player.gd")
const BraidFavour := preload("res://game/braid/braid_favour.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const Guns := preload("res://game/weapons/guns.gd")
const ModShot := preload("res://game/class_mods/mod_shot.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const ClassModFxScript := preload("res://game/class_mods/class_mod_fx.gd")
const Blast := preload("res://game/equipment/blast.gd")

const VIEW_MARGIN := 80.0
## A limit for absurd crowds only. If a busy junction passes it, the enemies
## nearest the cut drop in and out of the list from update to update, and blink
## on the other squad's screen.
const MAX_SENT_ENEMIES := 320
## Keeps each update inside a packet or two; the rest of a huge burst are only
## for show.
const MAX_EVENTS := 40
## They last a while, so walking up to one finds it there.
const LINGER_MARGIN := 320.0
## Only a leftover still pays the owner's lane-mates.
const PICKUP_LOST := -1
const PICKUP_LEFT_OVER := -2

var _views := {}
var _pending_events := []
## So the echo hooks (ModShot, Visuals, ModArt) don't send another game's events
## back out as ours.
var _replaying := false
## A gunshot sound goes with a player's first shot of a frame: one per trigger
## pull, however many pellets.
var _shot_frame := -1
var _shot_slots := {}
## Each player has a cap on traps, and their oldest goes, here too.
var _spike_copies := {}
var _next_pickup_id := 1
var _shared_pickups := {}
var _new_pickups := []
## A key goes once we've been paid (or not) for it: games end a segment at
## slightly different times, and this keeps a pickup from paying us twice.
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


## A Class Mod shot goes out as its own event (_on_mod_shot), so here only its
## bang is sent, for team-mates to hear.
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


## Never for a turret (-1): its sound stays in its own game.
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


func _on_swing(swing: Node, player: Node) -> void:
	_add_event(["swing", player.player_index, [swing.rotation, swing.reach, swing.inner,
		swing.arc, swing.interval, swing.speed, swing.weapon_type, swing.clockwise,
		swing.gun != null]])


func _on_mod_shot(shot: Node) -> void:
	if _is_ours(shot.shooter):
		_add_event(["shot", shot.global_position, shot.direction, shot.lifetime, shot.speed,
			shot.size, shot.tint, shot.wave_art, shot.is_shard])


func _on_visual(kind: String, args: Array) -> void:
	if kind == "spike":
		if _is_ours(args[0]):
			_add_event(["spike", args[0].player_index] + args.slice(1))
	else:
		_add_event([kind] + args)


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
		# Once a trigger pull.
		if mate and shot.size() >= 6 and bool(shot[5]):
			var shooter := remote_player((squad << 4) | int(shot[4]))
			if shooter:
				shooter.play_shot()
	if game.is_wave_running():
		_replay_events(squad, events, mate, view)


## Just for show: their own game deals the damage.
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
				# Its shots come as "shot" events.
				if mate:
					var shooter := remote_player((squad << 4) | int(e[1]))
					if shooter and view.has_point(shooter.position):
						shooter.play_shot()
	_replaying = false


func _show_spike(key: int, at: Vector2, secs: float, slow: float, cap: int) -> void:
	var list: Array = _spike_copies.get(key, []).filter(func(s: Variant) -> bool: return is_instance_valid(s))
	while list.size() >= maxi(cap, 1):
		list.pop_front().queue_free()
	var spike: Node2D = ClassModFxScript.Spike.new()
	spike.cosmetic = true
	spike.left = secs
	spike.slow = slow
	spike.position = at
	add_child(spike)  # Cleared with the field.
	list.append(spike)
	_spike_copies[key] = list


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


func _show_vortex(at: Vector2, radius: float, secs: float) -> void:
	var v: Node2D = ClassModFxScript.Vortex.new()
	v.cosmetic = true
	v.position = at
	v.radius = radius
	v.left = secs
	v.add_to_group("deployables")  # Cleared with the field.
	add_child(v)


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


func teammates() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for key in _remote_players:
		var proxy: Variant = _remote_players[key]
		if is_instance_valid(proxy) and proxy.teammate:
			out.append(proxy)
	return out


func living_teammates() -> Array[Node2D]:
	return teammates().filter(func(p: Node2D) -> bool: return p.is_alive())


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


## Nothing near: nothing to send. Their mirrors of ours time out.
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


## The kill is another squad's, but its drops fall here either way (shared with
## everyone: share_pickup), so the killer's game is told it dropped nothing.
func owned_enemy_died(enemy: Node, at: Vector2) -> bool:
	_owned.erase(enemy.net_id)
	var killer: Vector2i = enemy.remote_killer
	Squads.send_enemy_died(enemy.net_id, killer.x, killer.y,
		enemy.point_shares(), 0, at)
	if killer.x >= 0:
		game._drop_resources(at, enemy.resource_drops)
	return killer.x >= 0


func share_pickup(pickup: Node2D) -> void:
	var id := _next_pickup_id
	_next_pickup_id += 1
	pickup.share = self
	pickup.share_id = id
	pickup.owner_squad = my_squad
	_shared_pickups[id] = pickup
	pickup.tree_exiting.connect(_settle_pickup.bind(id, PICKUP_LOST))
	_new_pickups.append([id, pickup.global_position])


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


## We only see it; their game hurts their enemies, and credits us with the kills.
## Every game in the lane squad there is told, but only its lane host's hurts the
## enemies.
func send_favour(plate: Node2D, slot: int) -> void:
	var rect: Rect2 = plate.crush_rect()
	BraidFavour.show_crush(self, rect)
	var target: int = game.team_in_lane(plate.target_lane, plate.s)
	if target < 0 or target == Squads.my_team():
		return
	for squad in Squads.team_members(target):
		Squads.send_mode_message(squad, ["favour", rect.position, rect.size, slot])


## For show: the enemies are ours.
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
			if data.size() >= 4 and game.is_wave_running():
				var enemy: Variant = _owned.get(int(data[1]))
				if enemy != null and is_instance_valid(enemy) and game.class_mod_fx:
					game.class_mod_fx.mark(enemy, float(data[2]), float(data[3]))
		"gate":
			if data.size() >= 3 and Squads.is_host():
				game._on_squad_plate(squad, int(data[1]), int(data[2]))
		"lights":
			if data.size() >= 3 and data[2] is Dictionary:
				game.on_shop_lights(int(data[1]), data[2])
		"heal":
			if data.size() >= 3 and game.is_wave_running():
				game.receive_heal(int(data[1]), int(data[2]))
		"door":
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


func send_mark(mirror: Node, mult: float, secs: float) -> void:
	for key in _mirrors:
		if _mirrors[key] == mirror:
			Squads.send_mode_message(key.x, ["mark", key.y, mult, secs])
			return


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
