extends "res://scripts/class_mods/mod_fx_melee.gd"
## Makes Class Mods (scripts/class_mods/class_mod.gd) happen in play, for
## our squad's players, in the arena and the Campaign alike (GameBase adds
## one and watch()es each player as they spawn).
##
## What it needs from the game: all_players, is_wave_running(),
## _drop_resources(), shot_bounds() (where Ricochet shots bounce in a game
## without walls) and `link` (another squad's game, if any: shots are
## reported to it, and when it has send_mark / remote_player_keys /
## send_heal, marks and heals reach other squads too). A player can have
## several branches going at once, so everything here looks picks up by
## mechanic (ClassMod.mechanics) and stacks what applies.
##
## It's one node in four scripts, each built on the one before:
##   - mod_fx_core.gd: the numbers, the state kept, attribute boosts
##     (Player.add_boost) for the timed and conditional mods (Drum Mag,
##     Emplacement, Laser Sight, Stim Darts...), and what Class Mods leave
##     behind: marks and shred on enemies, poison / fire / bleed, spike traps,
##     burning lines, Void vortexes, and heals for our players (and other
##     squads', through the link),
##   - mod_fx_guns.gd: the gun mods. A player's shots are ModShots
##     (scripts/class_mods/mod_shot.gd) carrying every gun Class Mod they
##     have (Player.shot_script / shot_prepare), as are every shot of a gun
##     with shot features (Guns.shot_features: the Flamethrower's burning
##     puffs, the Arcane Staff's orbs); plus the Laser Sight beam, Frost and
##     the Flamethrower overheating (Afterburner III's vent; Afterburner's
##     longer heat and shorter lockout are in Player.gun_stats),
##   - mod_fx_melee.gd: the melee mods, on each swing (a MeleeSwing child
##     added to the player) and its hits,
##   - this one: hooking players up, every frame's upkeep, Player.hit_filter
##     for Riposte blocks and Triage shields, kills, the end of a segment,
##     and drawing the Laser Sight beams and shields.
## Damage a Class Mod deals itself, rather than through the weapon's own shot
## or swing, pushes DamageStats.CLASS_MOD (scripts/damage_stats.gd) so the
## end-of-run DAMAGE page counts it as the mod's.

## True if the last _draw drew anything (see _redraw_if_needed).
var _drew := false


func watch(player: Node) -> void:
	player.shot_script = new_shot_script.bind(player)
	player.shot_prepare = prepare_shot.bind(player)
	player.child_entered_tree.connect(_on_child.bind(player))
	player.hit_filter = _filter_hit.bind(player)
	if player.has_signal("equipment_used"):
		player.equipment_used.connect(_on_equipment_used.bind(player))
	_st[player] = _new_state(player)


func _physics_process(delta: float) -> void:
	_time += delta
	for id in _marks.keys():
		var m: Dictionary = _marks[id]
		if not is_instance_valid(m["enemy"]) or _time >= m["until"]:
			_unmark(id)
	for id in _shred.keys():
		var sh: Dictionary = _shred[id]
		if not is_instance_valid(sh["enemy"]) or _time >= sh["until"]:
			_shred.erase(id)
			if is_instance_valid(sh["enemy"]):
				_refresh_taken(sh["enemy"])
	for id in _frozen.keys():
		var fr: Dictionary = _frozen[id]
		if not is_instance_valid(fr["enemy"]) or _time >= fr["until"]:
			_frozen.erase(id)
			if is_instance_valid(fr["enemy"]):
				_refresh_taken(fr["enemy"])
	for id in _seared.keys():
		var e: Variant = _seared[id]
		if not is_instance_valid(e) or not is_burning(e):
			_seared.erase(id)
			if is_instance_valid(e):
				_refresh_taken(e)
	for player in _st.keys():
		if is_instance_valid(player):
			_tick_player(player, delta)
	for key in _volleys.keys():
		if _time - _volleys[key]["at"] > VOLLEY_SECS:
			_volleys.erase(key)
	_tick_shoved()
	_redraw_if_needed()


## Redraws while there's a Laser Sight beam or a Triage shield to draw, and
## once more after, to clear the last.
func _redraw_if_needed() -> void:
	var drawing := not _shields.is_empty()
	if not drawing:
		for p in _st:
			if not _st[p].laser.is_empty():
				drawing = true
				break
	if drawing or _drew:
		queue_redraw()
	_drew = drawing


func _tick_player(p: Node, delta: float) -> void:
	var ev := ClassMod.mechanics(p)
	var s: PlayerState = _st[p]
	var alive: bool = not p.is_dead() and game.is_wave_running()
	# No shooting while meleeing (Player.melee_busy), so no aim for gun mods.
	var aim: Vector2 = p._read_aim() if alive and not p.melee_busy() else Vector2.ZERO
	var moving: bool = alive and p._read_direction() != Vector2.ZERO

	if ev.has("laser"):
		_tick_laser(p, s, ev["laser"], aim, alive)
	if ev.has("drum"):
		var st: Dictionary = ev["drum"]
		s.drum = s.drum + delta if aim != Vector2.ZERO and not p.overheated else 0.0
		var pct := snappedf(minf(st["per_sec"] * s.drum, st["max"]), 0.05)
		_set_boost(p, "drum", {"fire_rate": _attr(pct)} if pct > 0.0 else {})
	if ev.has("brace"):
		var st: Dictionary = ev["brace"]
		s.still = s.still + delta if alive and not moving else 0.0
		var on: bool = s.still >= st["after"]
		var effects := {}
		if on:
			effects["ranged_damage"] = _attr(st["dmg"])
			if st.has("armor"):
				effects["armor"] = int(st["armor"])
		_set_boost(p, "brace", effects)
	if ev.has("afterburner"):
		# Afterburner III: the moment the gun overheats, it vents.
		var hot: bool = p.overheated
		if hot and not s.hot and alive and ev["afterburner"].has("vent"):
			_vent(p, ev["afterburner"])
		s.hot = hot
	if ev.has("bulwark"):
		var st: Dictionary = ev["bulwark"]
		if s.bulwark > 0 and _time - s.bulwark_at > st["secs"]:
			s.bulwark = 0
			_set_boost(p, "bulwark", {})
		if alive and s.bulwark >= st["max"] and st.has("thorns"):
			s.thorn -= delta
			if s.thorn <= 0.0:
				s.thorn = THORN_TICK
				_thorns(p, st["thorns"])
	for kind in s.timed.keys():
		if _time >= s.timed[kind]:
			s.timed.erase(kind)
			_set_boost(p, kind, {})


# --- Blocks, kills, pickups ---------------------------------------------------


## Player.hit_filter: true blocks the hit (a Triage shield, or a Riposte).
func _filter_hit(_amount: int, _at: Vector2, player: Node) -> bool:
	if _shields.has(player):
		_shields.erase(player)
		Visuals.ring(game, player.global_position, 12.0, TINTS["heal"])
		return true
	var ev := ClassMod.mechanics(player)
	if not ev.has("riposte"):
		return false
	var st: Dictionary = ev["riposte"]
	var s: PlayerState = _st[player]
	if _time - s.swing_at > st["window"]:
		return false
	if game.challenges:
		game.challenges.riposte_block(player)
	Visuals.ring(game, player.global_position, RIPOSTE_REACH, Color(1, 1, 1))
	if st["counter"] > 0.0:
		var best: Node2D = null
		var best_d := RIPOSTE_REACH * RIPOSTE_REACH
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			var d := e.global_position.distance_squared_to(player.global_position)
			if d < best_d and e.has_method("take_damage"):
				best_d = d
				best = e
		if best:
			var outer: Node = Enemy.melee_striker
			Enemy.melee_striker = player
			DamageStats.push(DamageStats.CLASS_MOD)
			BossBody.deal(best, maxi(roundi(player.melee_damage * st["counter"]), 1), player,
				player.global_position.direction_to(best.global_position) * 16.0, player.global_position)
			DamageStats.pop()
			Enemy.melee_striker = outer
	if st.has("stun"):
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if not e is BossBody and e.has_method("apply_slow") \
					and e.global_position.distance_to(player.global_position) <= RIPOSTE_REACH:
				e.apply_slow(0.02, st["stun"])
	if st.get("next_double", false):
		s.next_double = true
	return true


## GameBase: one of our own enemies died (not to another squad).
## `killer` is our player who finished it, or null.
func on_enemy_died(killer: Node, at: Vector2, enemy: Node) -> void:
	var id := enemy.get_instance_id()
	if _marks.has(id):
		var m: Dictionary = _marks[id]
		_unmark(id)
		if m["spread"] > 0.0:
			for e: Node2D in get_tree().get_nodes_in_group("enemies"):
				if e != enemy and not e is BossBody and e.global_position.distance_to(at) <= m["spread"]:
					mark(e, m["mult"], 3.0, m["spread"], m["drop"],
						m["by"] if is_instance_valid(m.get("by")) else null)
		if m["drop"] > 0:
			game._drop_resources(at, m["drop"])
	_shred.erase(id)
	_suppress.erase(id)
	_chilled.erase(id)
	# Frost III: frozen by one of ours, it shatters whoever killed it.
	var frozen: Dictionary = _frozen.get(id, {})
	_frozen.erase(id)
	var shattered := false
	if not frozen.is_empty() and _time < frozen["until"] and is_instance_valid(frozen["by"]):
		_shatter(at, frozen["shatter"], frozen["by"])
		shattered = true
	if not is_instance_valid(killer) or not _st.has(killer):
		return
	var ev := ClassMod.mechanics(killer)
	if ev.has("salvage") and randf() < ev["salvage"].get("chance", 0.0):
		game._drop_resources(at, 1)
	if not shattered and ev.has("frost") and ev["frost"].has("shatter") \
			and enemy.has_method("is_frozen") and enemy.is_frozen():
		# Frost III: frozen solid by anything else (a Freeze Ray...), it
		# shatters when we kill it.
		_shatter(at, ev["frost"]["shatter"], killer)


## `collector` picked up a resource themselves (not a squad copy or a
## Salvage III tide catch): Recycler heals them every so many pickups.
func on_resource_collected(collector: Node) -> void:
	super(collector)
	if not _st.has(collector):
		return
	var st: Dictionary = ClassMod.mechanics(collector).get("recycler", {})
	if st.is_empty():
		return
	var s: PlayerState = _st[collector]
	s.pickups += 1
	if s.pickups % int(st["pickups"]) == 0:
		collector.heal(HEAL_AMOUNT, collector)
		Visuals.ring(game, collector.global_position, 12.0, TINTS["recycler"])
		if st.has("guard"):
			collector.extend_invulnerability(st["guard"])


## Salvage III, Campaign: the tide swallowed `count` of our lane's pickups.
## Each of our players with Salvage III collects them, scaled by their
## harvesting like any pickup, knocked out or not (like the squad's shared
## copies); nobody else gets a copy.
func on_tide_pickups(count: int) -> void:
	for p: Node in _st:
		if not is_instance_valid(p):
			continue
		var st: Dictionary = ClassMod.mechanics(p).get("salvage", {})
		if st.get("tide", false):
			p.harvest(count)
			Visuals.ring(game, p.global_position, 12.0, TINTS["salvage"])


## The segment is over: what Class Mods left in the field goes (it's
## cleared anyway), and every running boost stops so the shop shows plain
## stats.
func clear() -> void:
	for id in _marks.keys():
		_unmark(id)
	for id in _shred.keys():
		var e: Variant = _shred[id]["enemy"]
		_shred.erase(id)
		if is_instance_valid(e):
			_refresh_taken(e)
	_suppress.clear()
	_chilled.clear()
	for id in _frozen.keys():
		var e: Variant = _frozen[id]["enemy"]
		_frozen.erase(id)
		if is_instance_valid(e):
			_refresh_taken(e)
	for id in _seared.keys():
		var e: Variant = _seared[id]
		_seared.erase(id)
		if is_instance_valid(e):
			_refresh_taken(e)
	_volleys.clear()
	_shoved.clear()
	_revive_hits.clear()
	for list in _spikes.values():
		for s in list:
			if is_instance_valid(s):
				s.queue_free()
	_spikes.clear()
	for h in _hazards:
		if is_instance_valid(h):
			h.queue_free()
	_hazards.clear()
	for key in _boosts:
		var entry: Dictionary = _boosts[key]
		if is_instance_valid(entry["player"]) and not entry["effects"].is_empty():
			entry["effects"] = {}
			entry["player"].remove_boost(entry["key"])
	for player in _st.keys():
		if not is_instance_valid(player):
			continue
		var fresh := _new_state(player)
		fresh.shots = _st[player].shots
		fresh.pickups = _st[player].pickups
		fresh.swings = _st[player].swings
		_st[player] = fresh


## Each aiming player's Laser Sight beam (brighter, with a dot, while it's
## on an enemy), and a ring round shielded players.
func _draw() -> void:
	for p in _st:
		if not is_instance_valid(p) or p.is_dead():
			continue
		var at := to_local(p.global_position)
		var s: PlayerState = _st[p]
		var beam: Array = s.laser
		if not beam.is_empty():
			var c: Color = TINTS["laser"]
			c.a = 0.85 if beam[2] else 0.35
			draw_line(to_local(beam[0]), to_local(beam[1]), c, 1.0)
			if beam[2]:
				draw_circle(to_local(beam[1]), 1.5, c)
		if _shields.has(p):
			draw_arc(at, 11.0, 0.0, TAU, 20, Color(TINTS["heal"], 0.8), 1.0)
