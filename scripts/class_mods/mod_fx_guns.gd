extends "res://scripts/class_mods/mod_fx_core.gd"
## Gun Class Mods (part of the Class Mod effects node: class_mod_fx.gd). Each
## shot a player fires is made a ModShot (scripts/class_mods/mod_shot.gd) when
## they have a Class Mod or their gun has shot features (Guns.shot_features),
## carrying every gun Class Mod they have (Player.shot_script /
## shot_prepare), plus a burst after it for Fan / Spray; Choke narrows a
## volley's pellets (or folds them into one slug), and Point Blank / Pump
## Action count each volley's hits (_volley_hit). Also the Laser Sight beam,
## what a modded shot's hit does besides its damage (on_shot_hit), Frost,
## Afterburner III's vent and Triage / Stim shots passing players.


# --- Laser Sight --------------------------------------------------------------


## Laser Sight: while the player aims, a beam runs from the muzzle as far as
## the gun reaches, stopped by walls and by the first enemy on it (it's
## drawn in _draw). While it's on an enemy, or was within LASER_GRACE s, the
## player gets the stage's fire rate, speed and armor.
func _tick_laser(p: Node, s: PlayerState, st: Dictionary, aim: Vector2, alive: bool) -> void:
	s.laser = []
	if aim != Vector2.ZERO and not p.is_carrying() and not p.is_mounted():
		var from: Vector2 = p.muzzle_position(aim)
		var to: Vector2 = from + aim * p.shot_speed * p.shot_lifetime
		var space := get_world_2d().direct_space_state
		var ray := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WALLS)
		ray.hit_from_inside = true  # the muzzle can poke into a wall
		var wall := space.intersect_ray(ray)
		if not wall.is_empty():
			to = wall["position"]
		var target := _laser_target(space, from, to, aim)
		if target:
			to = from + aim * maxf(aim.dot(target.global_position - from), 0.0)
			s.laser_on = _time
		s.laser = [from, to, target != null]
	var effects := {}
	if alive and _time - s.laser_on <= LASER_GRACE:
		effects["fire_rate"] = _attr(st["rate"], "fire_rate")
		if st.has("speed"):
			effects["speed"] = _attr(st["speed"], "speed")
		if st.has("armor"):
			effects["armor"] = int(st["armor"])
	_set_boost(p, "laser", effects)


## The enemy nearest `from` on the beam from `from` to `to`, or null.
func _laser_target(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, aim: Vector2) -> Node2D:
	if _laser_query == null:
		_laser_query = PhysicsShapeQueryParameters2D.new()
		_laser_query.shape = RectangleShape2D.new()
		_laser_query.collision_mask = PhysicsLayers.ENEMIES
	(_laser_query.shape as RectangleShape2D).size = Vector2(maxf(from.distance_to(to), 1.0), LASER_WIDTH)
	_laser_query.transform = Transform2D(aim.angle(), (from + to) / 2.0)
	var best: Node2D = null
	var best_dist := INF
	for result in space.intersect_shape(_laser_query):
		var enemy: Node2D = result.collider
		if not (enemy.is_in_group("enemies") and enemy.has_method("take_damage")):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var d := from.distance_squared_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


# --- Shots --------------------------------------------------------------------


## Player.shot_script: what `player`'s next shot is made from: a ModShot if
## they have a Class Mod or their gun has shot features, else null (a plain
## Projectile).
func new_shot_script(player: Node) -> Script:
	if not _st.has(player):
		return null
	if ClassMod.mechanics(player).is_empty() and Guns.shot_features(player.gun).is_empty():
		return null
	return ModShot


## Player.shot_prepare: puts the gun's shot features and every gun Class Mod
## `player` has on `shot` (a ModShot from new_shot_script, flight already
## set, not yet in the tree). Returns false to drop it: Choke III's slug
## carries the rest of its volley. A volley's first shot may start a Fan /
## Spray burst.
func prepare_shot(shot: Node, player: Node) -> bool:
	if shot.get_script() != ModShot or not _st.has(player):
		return true
	var ev := ClassMod.mechanics(player)
	var features := Guns.shot_features(player.gun)
	var s: PlayerState = _st[player]
	var frame := Engine.get_physics_frames()
	var first: bool = s.volley != frame
	if first:
		s.volley = frame
		s.shots += 1
		# A Bayonet / Stock Bash bonus goes on every pellet of this volley.
		s.volley_bonus = s.shot_bonus
		s.shot_bonus = 1.0
		s.slug = ev.has("choke") and ev["choke"].has("slug_every") \
			and s.shots % int(ev["choke"]["slug_every"]) == 0
	elif s.slug:
		# Choke III: the slug (this volley's first pellet) carries this one.
		return false
	# Fan / Spray's burst copies the shot as the gun fired it.
	var flight := [shot.direction, shot.damage, shot.lifetime, shot.speed, shot.size, shot.knockback]
	shot.fx = self
	shot.tint = _tint_for(ev)
	shot.volley = s.shots
	shot.volley_size = player.shot_pellets
	_gun_features(shot, features)
	_apply(shot, player, ev, first)
	if ev.has("choke"):
		_choke(shot, player, ev["choke"], s.slug)
	if s.volley_bonus > 1.0:
		shot.damage = roundi(shot.damage * s.volley_bonus)
		shot.size = Vector2(shot.size.x, shot.size.y + 1.0)
	# "every" N: only every Nth volley is a burst (default every one).
	if first and ev.has("fan") and s.shots % int(ev["fan"].get("every", 1)) == 0:
		var st: Dictionary = ev["fan"]
		var extra := int(st["extra"])
		for k in extra:
			var timer := get_tree().create_timer(FAN_GAP * (k + 1), false, true)
			timer.timeout.connect(_fan_shot.bind(player, flight[0], flight[1], flight[2],
				flight[3], flight[4], flight[5], k == extra - 1 and st.has("home_last")))
	return true


## Choke: pulls pellet `s` in toward the aim (x the stage's spread) and
## sends it further. With `slug`, it becomes Choke III's slug instead: dead
## on the aim, every pellet's damage, twice as far, through everything.
func _choke(s: Node, player: Node, st: Dictionary, slug: bool) -> void:
	var aim := Vector2.from_angle(player.body.rotation)
	s.lifetime *= st["range"]
	if slug:
		s.direction = aim
		s.damage *= maxi(player.shot_pellets, 1)
		s.pellet_weight = maxi(player.shot_pellets, 1)
		s.lifetime *= 2.0
		s.pierce_left = 99
		s.flak_shards = 0  # a slug doesn't burst
		s.size = Vector2(7, 4)
		s.tint = TINTS["choke"]
	else:
		s.direction = aim.rotated(aim.angle_to(s.direction) * st["spread"])
	s.position = player.muzzle_position(s.direction)


## Puts every gun Class Mod `player` has (`ev`) on shot `s`. `first` is the
## first shot of a volley (per-volley things: every-Nth shots).
func _apply(s: Node, player: Node, ev: Dictionary, first: bool) -> void:
	var state: PlayerState = _st[player]
	var st: Dictionary
	if ev.has("pierce") and randf() <= ev["pierce"].get("chance", 1.0):
		st = ev["pierce"]
		s.pierce_left += int(st["pierce"])
		s.pierce_gain = st["gain"]
		s.line_secs = st.get("line", 0.0)
		s.big_bonus = st.get("big", 0.0)
		s.pierced_mark = st.get("pierced_mark", 1.0)
		s.pierced_secs = st.get("pierced_secs", 0.0)
	if ev.has("mark"):
		st = ev["mark"]
		s.mark_mult = st["mult"]
		s.mark_secs = st["secs"]
		s.mark_spread = st.get("spread", 0.0)
		s.mark_drop = int(st.get("drop", 0))
	if ev.has("tracer") and first and state.shots % int(ev["tracer"]["every"]) == 0:
		st = ev["tracer"]
		s.mark_mult = st["mult"]
		s.mark_secs = st["secs"]
		s.mark_spread = st.get("spread", 0.0)
		s.tint = TINTS["tracer"]
		s.size = Vector2(s.size.x + 3.0, s.size.y + 1.0)
	if ev.has("ricochet"):
		st = ev["ricochet"]
		s.bounces_left = int(st["bounces"])
		s.edge_bounds = game.shot_bounds()
		s.bounce_gain = st["gain"]
		s.seek = st.get("seek", false)
	if ev.has("grenade") and first and state.shots % int(ev["grenade"]["every"]) == 0:
		st = ev["grenade"]
		s.burst_radius = st["radius"]
		s.burst_mult = st["dmg"]
		s.burst_by_mod = true
		s.bomblets = int(st.get("bomblets", 0))
		s.size = Vector2(5, 5)
		s.tint = TINTS["grenade"]
	if ev.has("slow"):
		s.slow_mult = ev["slow"]["mult"]
		s.slow_secs = ev["slow"]["secs"]
	if ev.has("drum") and ev["drum"].has("pierce") \
			and state.drum * ev["drum"]["per_sec"] >= ev["drum"]["max"]:
		s.pierce_left += int(ev["drum"]["pierce"])
	if ev.has("fan") and ev["fan"].has("pierce"):
		s.pierce_left += int(ev["fan"]["pierce"])
	if ev.has("heal"):
		s.heal = true
		s.heal_remote = ev["heal"]["remote"]
	if ev.has("stim"):
		s.stim = true
	if ev.has("toxin"):
		st = ev["toxin"]
		s.toxin_dps = st["dps"]
		s.toxin_secs = st["secs"]
		s.toxin_spread = st["spread"]
		s.toxin_heals = st.get("heal_kill", false)
	if ev.has("push"):
		s.knockback = s.knockback * ev["push"]["push"] + ev["push"]["add"]
	if ev.has("storm"):
		st = ev["storm"]
		s.storm_every = st["every"]
		s.storm_reach = st["reach"]
		s.storm_share = st["share"]
		s.storm_chain = int(st.get("chain", 0))
		s.storm_chain_share = st.get("chain_share", 0.0)
	if ev.has("frost"):
		st = ev["frost"]
		s.frost_mult = st["mult"]
		s.frost_secs = st["secs"]
		s.frost_freeze = st.get("freeze", 0.0)
		s.frost_aura = st.get("aura", 0.0)
		s.frost_burst = st.get("burst", 0.0)
	if ev.has("void"):
		st = ev["void"]
		s.void_reach = st["reach"]
		s.void_pull = st["pull"]
		s.void_feed = int(st.get("feed", 0))
		s.void_feed_pop = st.get("feed_pop", 0.0)
		s.void_feed_radius = st.get("feed_radius", 0.0)
		s.void_feed_slow = st.get("feed_slow", 0.0)
		s.vortex_radius = st.get("vortex", 0.0)
		s.vortex_secs = st.get("vortex_secs", 0.0)
		s.vortex_crush = st.get("crush", 0.0)
	if ev.has("focus"):
		st = ev["focus"]
		s.focus_first = st["first"]
		s.focus_pop = st.get("pop_first", false)
		if st.has("speed"):
			# The same range, sooner.
			s.speed *= st["speed"]
			s.lifetime /= st["speed"]
	if ev.has("flak"):
		st = ev["flak"]
		s.flak_shards = int(st["shards"])
		s.flak_at = st["at"]
		s.shard_pierce = int(st.get("shard_pierce", 0))
		s.shard_gain = st.get("shard_dmg", 0.0)
	if ev.has("close"):
		s.close_range = ev["close"]["range"]
		s.close_bonus = ev["close"]["dmg"]
	if ev.has("nail"):
		s.nail_secs = ev["nail"]["secs"]


## Puts the gun's own shot features (Guns.shot_features) on shot `s`.
func _gun_features(s: Node, features: Dictionary) -> void:
	if features.get("pierce", false):
		s.pierce_left += 99
	if features.has("burst"):
		s.burst_radius = features["burst"]
		s.burst_mult = features.get("burst_mult", 0.5)
	if features.has("burn"):
		var burn: Dictionary = features["burn"]
		s.burn_dps = burn["dps"]
		s.burn_secs = burn["secs"]
		s.burn_stacks = int(burn.get("stacks", 1))
	s.wave_art = features.get("art", s.wave_art)


## The colour for `ev`'s shots: its first gun branch's.
func _tint_for(ev: Dictionary) -> Color:
	for mech in ev:
		if ev[mech]["slot"] == "gun":
			return TINTS.get(mech, Color.WHITE)
	return Color.WHITE


func _fan_shot(player: Node, dir: Vector2, damage: int, life: float, spd: float, sz: Vector2,
		kb: float, homing: bool) -> void:
	if not is_instance_valid(player) or player.is_dead() or not game.is_wave_running():
		return
	var ev := ClassMod.mechanics(player)
	var s := ModShot.new()
	s.direction = dir.rotated(randf_range(-0.05, 0.05))
	s.damage = damage
	s.lifetime = life
	s.speed = spd
	s.size = sz
	s.knockback = kb
	s.overkill = player.shot_overkill
	s.shooter = player
	s.fx = self
	s.tint = _tint_for(ev)
	s.position = player.global_position + dir * 14.0
	_apply(s, player, ev, false)
	s.homing = homing
	player.get_parent().add_child(s)
	if game.link:
		game.link.report_shot(s)


# --- Hits ---------------------------------------------------------------------


## Everything a hit from one of our ModShots does that the shot itself
## doesn't (it has already dealt its damage).
func on_shot_hit(shot: Node, enemy: Node) -> void:
	var p: Node = shot.shooter
	if not is_instance_valid(p) or not _st.has(p):
		return
	if shot.has_meta("melee"):
		_on_melee_hit(enemy, p, null)
		return
	var ev := ClassMod.mechanics(p)
	if ev.has("bulwark"):
		# No faster than the hammer could add it.
		var s: PlayerState = _st[p]
		if _time - s.bulwark_gun_at >= float(p.melee_interval):
			s.bulwark_gun_at = _time
			_bulwark_gain(p, ev["bulwark"])
	if shot.volley >= 0 and (ev.has("close") or ev.has("pump")):
		_volley_hit(shot, enemy, p, ev)
	if not is_instance_valid(enemy) or enemy.is_dead():
		return
	if enemy is BossBody:
		# Of these only Frost works on a boss (never through its barrier).
		if shot.frost_secs > 0.0 and not enemy.blocks_shots:
			_frost_hit(enemy, shot)
		return
	if ev.has("slow") and ev["slow"].has("stun_hits"):
		var st: Dictionary = ev["slow"]
		var id := enemy.get_instance_id()
		var times: Array = _suppress.get(id, [])
		times = times.filter(func(t: float) -> bool: return _time - t <= 1.0)
		times.append(_time)
		if times.size() >= int(st["stun_hits"]):
			times.clear()
			enemy.apply_slow(0.02, st["stun"])
			Visuals.ring(game, enemy.global_position, 10.0, TINTS["slow"])
		_suppress[id] = times
	if ev.has("shred"):
		_shred_hit(enemy, ev["shred"], p, shot.damage)
	if ev.has("burn"):
		# Incendiary's fire is the mod's (the Flamethrower's own, below, is the gun's).
		var st: Dictionary = ev["burn"]
		DamageStats.push(DamageStats.CLASS_MOD)
		poison(enemy, maxf(shot.damage * st["dps"], 1.0), st["secs"], 0.0, p, false, "burn",
			st.get("explode", 0.0), int(st.get("stacks", 1)))
		DamageStats.pop()
	if shot.burn_secs > 0.0:
		# The Flamethrower's fire (small numbers: no 1-a-second floor).
		var explode: float = ev["burn"].get("explode", 0.0) if ev.has("burn") else 0.0
		poison(enemy, maxf(shot.damage * shot.burn_dps, 0.1), shot.burn_secs, 0.0, p, false, "burn",
			explode, shot.burn_stacks)
	if shot.frost_secs > 0.0 and enemy.has_method("apply_slow"):
		_frost_hit(enemy, shot)
	if ev.has("push") and ev["push"].has("wall_stun"):
		_shoved.append({"enemy": enemy, "until": _time + 0.5, "stun": ev["push"]["wall_stun"]})


## Point Blank III and Pump Action: counts `shot`'s hit toward its volley.
## Every pellet of a volley on one enemy knocks it down (Point Blank III);
## the volley's first kill (or, Pump III, its 4th pellet landed) takes some
## of the wait off the next shot, once per volley (Pump Action).
func _volley_hit(shot: Node, enemy: Node, p: Node, ev: Dictionary) -> void:
	var key := "%d:%d" % [p.get_instance_id(), shot.volley]
	if not _volleys.has(key):
		_volleys[key] = {"at": _time, "hits": 0, "per": {}, "cut": false}
	var v: Dictionary = _volleys[key]
	var alive: bool = is_instance_valid(enemy) and not enemy.is_dead()
	v["hits"] += shot.pellet_weight
	if ev.has("pump"):
		var st: Dictionary = ev["pump"]
		var landed: bool = st.has("cut_hits") and v["hits"] >= int(st["cut_hits"])
		if not v["cut"] and (not alive or landed):
			v["cut"] = true
			p.shorten_fire_cooldown(p.fire_interval * st["cut"])
			Visuals.ring(game, p.global_position, 8.0, TINTS["pump"])
	if ev.has("close") and ev["close"].has("knockdown") and alive and shot.pellet_weight > 0 \
			and not enemy is BossBody and enemy.has_method("apply_slow"):
		var id := enemy.get_instance_id()
		var on_it: int = v["per"].get(id, 0) + shot.pellet_weight
		v["per"][id] = on_it
		if on_it >= shot.volley_size and on_it - shot.pellet_weight < shot.volley_size:
			enemy.apply_slow(0.02, ev["close"]["knockdown"])
			Visuals.ring(game, enemy.global_position, 12.0, TINTS["close"])


func _shred_hit(enemy: Node, st: Dictionary, p: Node, shot_damage: int) -> void:
	var id := enemy.get_instance_id()
	var sh: Dictionary = _shred.get(id, {"enemy": enemy, "stacks": 0})
	sh["stacks"] = mini(sh["stacks"] + 1, int(st["max"]))
	sh["per"] = st["per"]
	sh["until"] = _time + SHRED_SECS
	sh["by"] = p  # (the last to shred it gets its extra damage: DamageStats)
	_shred[id] = sh
	_refresh_taken(enemy)
	if sh["stacks"] >= int(st["max"]) and st.has("bleed"):
		DamageStats.push(DamageStats.CLASS_MOD)
		poison(enemy, maxf(shot_damage * st["bleed"], 1.0), 3.0, 0.0, p, false, "bleed")
		DamageStats.pop()


## Bulldozer III: a shoved enemy that runs into a wall is stunned.
func _tick_shoved() -> void:
	for i in range(_shoved.size() - 1, -1, -1):
		var e: Dictionary = _shoved[i]
		var enemy: Variant = e["enemy"]
		if not is_instance_valid(enemy) or _time >= e["until"] or enemy.is_dead():
			_shoved.remove_at(i)
			continue
		for k in enemy.get_slide_collision_count():
			var collider: Variant = enemy.get_slide_collision(k).get_collider()
			if collider is CollisionObject2D and collider.collision_layer & PhysicsLayers.WALLS:
				enemy.apply_slow(0.02, e["stun"])
				Visuals.ring(game, enemy.global_position, 12.0, TINTS["push"])
				_shoved.remove_at(i)
				break


# --- Frost --------------------------------------------------------------------


## Frost: an orb slows what it hits; one already slowed by Frost freezes
## (Frost II), and the slow is kept count of here. A boss feels either as a
## slow at boss strength (Boss.boss_slow): 30% off is 9%, frozen is 30%.
func _frost_hit(enemy: Node, shot: Node) -> void:
	var id := enemy.get_instance_id()
	if shot.frost_freeze > 0.0 and _time < float(_chilled.get(id, -INF)):
		_freeze(enemy, shot.frost_freeze, shot.shooter)
		# (On a boss, where the orb struck: its own art would hide it.)
		Visuals.ring(game, shot.global_position if enemy is BossBody else enemy.global_position,
			10.0, TINTS["frost"])
	else:
		enemy.apply_slow(shot.frost_mult, shot.frost_secs)
	_chilled[id] = _time + shot.frost_secs


## Frost: an orb's chill reached `enemy` as it flew past (ModShot
## frost_aura). It's slowed, and counts as chilled for Frost II's freeze;
## a frozen one is left alone (a slow would stretch its freeze).
func frost_chill(shot: Node, enemy: Node) -> void:
	if not is_instance_valid(enemy) or enemy.is_dead() or not enemy.has_method("apply_slow"):
		return
	if enemy.has_method("is_frozen") and enemy.is_frozen():
		return
	enemy.apply_slow(shot.frost_mult, shot.frost_secs)
	var id := enemy.get_instance_id()
	_chilled[id] = maxf(float(_chilled.get(id, -INF)), _time + shot.frost_secs)


## Frost II: an orb killed an enemy at `at`; the cold bursts out of it,
## freezing every enemy within frost_burst (not bosses).
func frost_burst(shot: Node, at: Vector2) -> void:
	var r: float = shot.frost_burst
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("apply_slow") or e.is_dead():
			continue
		var reach: float = r + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_squared_to(at) <= reach * reach:
			_freeze(e, shot.frost_freeze, shot.shooter)
			_chilled[e.get_instance_id()] = _time + shot.frost_secs
	Visuals.ring(game, at, r, TINTS["frost"])


## Freezes `enemy` for `secs`, by our player `by` (or null). With Frost III
## (`by`'s "taken" / "shatter") our own enemy (not a boss or another squad's)
## takes more damage while frozen and shatters if it dies so.
func _freeze(enemy: Node, secs: float, by: Node) -> void:
	enemy.apply_slow(0.0, secs)
	if enemy is BossBody or enemy.get("is_mirror") or not "damage_taken_multiplier" in enemy \
			or not is_instance_valid(by) or not _st.has(by):
		return
	var st: Dictionary = ClassMod.mechanics(by).get("frost", {})
	if not st.has("shatter"):
		return
	var id := enemy.get_instance_id()
	var fr: Dictionary = _frozen.get(id, {"enemy": enemy, "until": 0.0})
	fr["until"] = maxf(fr["until"], _time + secs)
	fr["by"] = by
	fr["taken"] = st.get("taken", 1.0)
	fr["shatter"] = st["shatter"]
	_frozen[id] = fr
	_refresh_taken(enemy)


## Frost III: a frozen enemy died at `at`: it shatters, freezing everything
## within `radius` and then hitting it for `by`'s damage (so the freeze's
## extra damage counts, and a frozen enemy it kills shatters in turn).
## Deferred: it happens inside the hit that killed it.
func _shatter(at: Vector2, radius: float, by: Node) -> void:
	Visuals.ring(game, at, radius, TINTS["frost"])
	ModArt.play(game, "ice_shatter", at, 0.05)
	call_deferred("_shatter_now", at, radius, by)


func _shatter_now(at: Vector2, radius: float, by: Node) -> void:
	if not is_instance_valid(by):
		return
	var secs: float = ClassMod.mechanics(by).get("frost", {}).get("freeze", 1.2)
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("apply_slow") or e.is_dead():
			continue
		var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_squared_to(at) <= reach * reach:
			_freeze(e, secs, by)
	_area(at, radius, maxi(int(by.damage), 1), by)


# --- Flamethrower -------------------------------------------------------------


## Afterburner III: `p`'s Flamethrower just overheated and vents a ring of
## fire round them: a hit (st.hit x the gun's damage) on everything within
## st.vent, and st.stacks stacks of the gun's own fire on all but bosses.
## The challenge tracker hears who was caught before anything's hurt (some
## die of the hit itself).
func _vent(p: Node, st: Dictionary) -> void:
	var at: Vector2 = p.global_position
	var radius: float = st["vent"]
	var caught: Array[Node2D] = []
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("take_damage") or (not e is BossBody and e.is_dead()):
			continue
		var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_to(at) <= reach:
			caught.append(e)
	var tracker := ChallengeTracker.find(self)
	if tracker:
		tracker.vented(p, caught.filter(func(e: Node2D) -> bool: return not e is BossBody))
	var amount := maxi(roundi(p.damage * float(st["hit"])), 1)
	var fire: Dictionary = Guns.shot_features(p.gun).get("burn", {})
	var per := maxf(p.damage * float(fire.get("dps", 0.25)), 0.1)
	var secs := float(fire.get("secs", 2.5))
	var cap := int(fire.get("stacks", 10))
	DamageStats.push(DamageStats.CLASS_MOD)
	for e in caught:
		if not is_instance_valid(e):
			continue
		BossBody.deal(e, amount, p, Vector2.ZERO, at)
		if is_instance_valid(e) and not e is BossBody and not e.is_dead():
			for k in int(st["stacks"]):
				poison(e, per, secs, 0.0, p, false, "burn", 0.0, cap)
	DamageStats.pop()
	ModArt.play(game, "fire_vent", at, VENT_FRAME)


# --- Triage and Stim ----------------------------------------------------------


## A Triage or Stim shot moving from -> to: heals, boosts or revives the
## players it passes.
func ally_along(shot: Node, from: Vector2, to: Vector2) -> void:
	var reach := 16.0
	var shooter: Node = shot.shooter
	var ev := ClassMod.mechanics(shooter) if is_instance_valid(shooter) else {}
	for p: Node2D in game.all_players:
		if p == shooter or not _near_segment(p.global_position, from, to, reach):
			continue
		if p.is_dead():
			if ev.has("stim") and ev["stim"].has("revive_hits") and not shot.allies_passed.has(p):
				shot.allies_passed[p] = true
				_revive_hits[p] = int(_revive_hits.get(p, 0)) + 1
				Visuals.ring(game, p.global_position, 8.0, TINTS["stim"])
				if _revive_hits[p] >= int(ev["stim"]["revive_hits"]) and not get_tree().get_nodes_in_group("players").is_empty():
					_revive_hits.erase(p)
					p.revive()
					if game.challenges:
						game.challenges.revived(p, shooter)
					Visuals.ring(game, p.global_position, 18.0, TINTS["heal"])
			continue
		if shot.heal and _time >= _healed.get(p, -INF):
			_healed[p] = _time + HEAL_COOLDOWN
			if p.health >= p.max_health:
				if ev.has("heal") and ev["heal"].get("shield", false):
					_shields[p] = true
			else:
				p.heal(HEAL_AMOUNT, shooter)
				if game.challenges:
					game.challenges.award(shooter, "friendly_fire")
			Visuals.ring(game, p.global_position, 12.0, TINTS["heal"])
		if shot.stim and ev.has("stim") and not shot.allies_passed.has(p):
			shot.allies_passed[p] = true
			var boost: float = ev["stim"]["boost"]
			_timed(p, "stim", {"speed": _attr(boost, "speed"), "fire_rate": _attr(boost)},
					ev["stim"]["secs"])
	if shot.heal and shot.heal_remote and game.link and game.link.has_method("remote_player_keys"):
		for key in game.link.remote_player_keys():
			var proxy: Node2D = game.link.remote_player(key)
			if proxy and proxy.is_alive() and _near_segment(proxy.position, from, to, reach):
				var tag := str(key)
				if _time >= _healed.get(tag, -INF):
					_healed[tag] = _time + HEAL_COOLDOWN
					game.link.send_heal(key >> 4, key & 15, HEAL_AMOUNT)
					if game.challenges:
						game.challenges.award(shooter, "friendly_fire")
					Visuals.ring(game, proxy.position, 12.0, TINTS["heal"])
