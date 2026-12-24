extends "res://scripts/class_mods/mod_fx_guns.gd"
## Melee Class Mods (part of the Class Mod effects node: class_mod_fx.gd).
## Each melee swing (a MeleeSwing child added to the player) is widened
## (spin), carries the player forward (lunge), fixes it to the gun (bayonet),
## throws shots (wave), sends a ring (ring) or shoves (shove), hits harder as
## it ratchets up (Ratchet), and its hits feed Bulwark, put enemies to sleep
## (Anesthesia), reload the gun (Stock Bash), recharge equipment (Overclock)
## and jump to more enemies (Linker).


# --- Swings -------------------------------------------------------------------


func _on_child(node: Node, player: Node) -> void:
	if node.get_script() != MeleeSwing:
		return
	var ev := ClassMod.mechanics(player)
	if ev.is_empty():
		return
	var s: PlayerState = _st[player]
	if ev.has("ratchet"):
		_ratchet_wind_down(s, ev["ratchet"])
	s.swing_at = _time
	s.swings += 1
	s.landed = false
	node.hit_enemy.connect(_on_melee_hit.bind(player, node))
	if ev.has("chain"):
		node.set_meta("chain_done", {})
	if s.next_double:
		s.next_double = false
		node.damage *= 2
	if ev.has("ratchet") and s.ratchet > 0:
		node.damage = roundi(node.damage * (1.0 + ev["ratchet"]["per"] * s.ratchet))
	if s.charged > 0:
		s.charged -= 1
		node.damage *= 2
		Visuals.ring(game, player.global_position, 10.0, TINTS["overclock"])
	if ev.has("mark") and ev["mark"].get("melee_double", false):
		node.damage_for = _dead_eye
	if ev.has("sear"):
		# Burning enemies take more from this swing (on top of whatever
		# damage_for already does).
		var before: Callable = node.damage_for
		var mult: float = 1.0 + ev["sear"]["melee"]
		node.damage_for = func(enemy: Node, amount: int) -> int:
			var hit := int(before.call(enemy, amount)) if before.is_valid() else amount
			return roundi(hit * mult) if is_burning(enemy) else hit
	var facing := Vector2.from_angle(player.body.rotation)
	if ev.has("spin"):
		var st: Dictionary = ev["spin"]
		node.arc = TAU
		node.reach *= st["reach"]
		if st.get("twice", false):
			var timer := get_tree().create_timer(0.15, false, true)
			timer.timeout.connect(_second_spin.bind(player, node.reach))
	if ev.has("lunge"):
		_lunge(player, ev["lunge"], facing)
	if ev.has("bayonet"):
		node.fix_to_gun(player.gun_sprite.texture)
		node.knockback *= ev["bayonet"]["push"]
	if ev.has("shove"):
		node.knockback = maxf(node.knockback, ev["shove"]["push"])
	if ev.has("wave"):
		var st: Dictionary = ev["wave"]
		var count := int(st["count"])
		for k in count:
			var angle := 0.0 if count == 1 else lerpf(-0.3, 0.3, float(k) / (count - 1))
			var s2 := ModShot.new()
			s2.direction = facing.rotated(angle)
			s2.damage = maxi(roundi(player.melee_damage * 0.7), 1)
			s2.lifetime = st["range"]
			s2.speed = 340.0
			s2.size = Vector2(6, st["width"])
			s2.pierce_left = 99
			s2.through_walls = st.get("walls", false)
			s2.returns = st.get("returns", false)
			s2.shooter = player
			s2.fx = self
			s2.tint = TINTS["wave"]
			# Only the Duelist's Wind Cutter has a wave now (blades of wind).
			# ModArt's dust "shockwave" art is still there for another.
			s2.wave_art = "wind_blade"
			s2.set_meta("melee", true)
			s2.position = player.global_position + facing * 14.0
			player.get_parent().add_child(s2)
	if ev.has("ring"):
		var st: Dictionary = ev["ring"]
		var at: Vector2 = player.global_position
		if st.has("quake_every") and s.swings % int(st["quake_every"]) == 0:
			_area(at, st["quake"], player.melee_damage, player, maxf(st["stun"], 0.4), true)
			Visuals.ring(game, at, st["quake"], TINTS["ring"])
		else:
			_area(at, node.inner + st["radius"], maxi(roundi(player.melee_damage * 0.7), 1), player,
				st["stun"], true)
			Visuals.ring(game, at, node.inner + st["radius"], TINTS["ring"])


## A melee hit by `player` (a swing, or one of its waves, rings or slams:
## `swing` is null then).
func _on_melee_hit(enemy: Node, player: Node, swing: Node) -> void:
	if not is_instance_valid(player) or not _st.has(player):
		return
	var ev := ClassMod.mechanics(player)
	if ev.has("bulwark"):
		var st: Dictionary = ev["bulwark"]
		var s: PlayerState = _st[player]
		s.bulwark = mini(s.bulwark + int(st["per"]), int(st["max"]))
		s.bulwark_at = _time
		_set_boost(player, "bulwark", {"armor": s.bulwark})
	if swing != null and ev.has("bayonet") and ev["bayonet"].has("next_shot"):
		_st[player].shot_bonus = ev["bayonet"]["next_shot"]
	if swing != null and ev.has("shove"):
		var st: Dictionary = ev["shove"]
		if st.get("reload", false):
			player.shorten_fire_cooldown(INF)
		if st.has("next_shot"):
			_st[player].shot_bonus = st["next_shot"]
	if swing != null and not swing.get_meta("landed", false):
		swing.set_meta("landed", true)
		_swing_landed(player, ev)
	if not is_instance_valid(enemy) or enemy is BossBody:
		return
	if swing != null and ev.has("sear") and ev["sear"].has("spread"):
		var fire := burn_of(enemy)
		if fire:
			_sear_spread(enemy, fire, ev["sear"]["spread"], maxi(roundi(swing.damage * SEAR_HIT), 1), player)
	if swing != null and ev.has("chain") and swing.has_meta("chain_done"):
		var st: Dictionary = ev["chain"]
		var done: Dictionary = swing.get_meta("chain_done")
		done[enemy.get_instance_id()] = true
		_chain(enemy, maxi(roundi(swing.damage * st["share"]), 1), int(st["jumps"]), done, player,
			st.get("gadgets", false))
	if enemy.is_dead():
		_on_melee_kill(enemy, player, ev)
		return
	if swing == null:
		return
	if ev.has("sleep"):
		_anesthesia(enemy, ev["sleep"])
	if ev.has("spin") and ev["spin"].has("pull"):
		var toward: Vector2 = enemy.global_position.direction_to(player.global_position)
		enemy.apply_knockback(toward * (ev["spin"]["pull"] + swing.knockback))
	if ev.has("shove"):
		var st: Dictionary = ev["shove"]
		if st["stun"] > 0.0:
			enemy.apply_slow(0.02, st["stun"])
		if st.has("mark"):
			mark(enemy, st["mark"], st["mark_secs"], 0.0, 0, player)


## The first hit of one of `player`'s swings: Overclock takes time off the
## equipment's cooldown, and Ratchet winds up a step (at stage III, the
## step that reaches the top lets out a ring and drops it back).
func _swing_landed(player: Node, ev: Dictionary) -> void:
	var s: PlayerState = _st[player]
	s.landed = true
	if ev.has("overclock"):
		player.equipment_cooldown = maxf(player.equipment_cooldown - ev["overclock"]["per_swing"], 0.0)
	if not ev.has("ratchet"):
		return
	var st: Dictionary = ev["ratchet"]
	if s.ratchet >= int(st["max"]):
		return
	s.ratchet += 1
	if s.ratchet < int(st["max"]):
		return
	var at: Vector2 = player.global_position
	if st.has("ring"):
		_area(at, st["ring"], maxi(roundi(player.melee_damage * 0.7), 1), player, st["stun"], true)
		s.ratchet = int(st["reset"])
		Visuals.ring(game, at, st["ring"], TINTS["ratchet"])
	else:
		Visuals.ring(game, at, 14.0, TINTS["ratchet"])


## Ratchet, as a new swing starts: the last swing missed (it takes "miss"
## steps off), or there's been no swing for RATCHET_IDLE (all of them).
func _ratchet_wind_down(s: PlayerState, st: Dictionary) -> void:
	if _time - s.swing_at > RATCHET_IDLE:
		s.ratchet = 0
	elif not s.landed:
		s.ratchet = maxi(s.ratchet - int(st["miss"]), 0)


func _on_melee_kill(enemy: Node, player: Node, ev: Dictionary) -> void:
	if ev.has("lunge"):
		var st: Dictionary = ev["lunge"]
		if st.has("kill_rate"):
			_timed(player, "bayonet", {"fire_rate": _attr(st["kill_rate"])}, st["kill_secs"])
		if st.get("kill_reset", false):
			player.reset_melee_cooldown()
	if ev.has("spin") and ev["spin"].has("kill_drop"):
		game._drop_resources(enemy.global_position, int(ev["spin"]["kill_drop"]))


# --- What swings do -----------------------------------------------------------


## Searing III: a melee hit on burning `enemy` blows its `fire` out: a hit
## and SEAR_STACKS stacks of that fire on everything within `radius` but it.
func _sear_spread(enemy: Node, fire: Node, radius: float, amount: int, player: Node) -> void:
	var at: Vector2 = enemy.global_position
	var per: float = fire.per_stack
	DamageStats.push(DamageStats.CLASS_MOD)
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e == enemy or e is BossBody or not e.has_method("take_damage") or e.is_dead():
			continue
		var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_to(at) > reach:
			continue
		BossBody.deal(e, amount, player, Vector2.ZERO, at)
		if is_instance_valid(e) and not e.is_dead():
			for k in SEAR_STACKS:
				poison(e, per, SEAR_SECS, 0.0, player, false, "burn", 0.0, 10)
	DamageStats.pop()
	Visuals.blast(game, at, radius)


## Moves `player` `st.dist` along `facing`, through enemies (walls still
## stop them), and does whatever this lunge does to what it passes.
func _lunge(player: Node, st: Dictionary, facing: Vector2) -> void:
	var from: Vector2 = player.global_position
	var mask: int = player.collision_mask
	player.collision_mask &= ~PhysicsLayers.ENEMIES
	player.move_and_collide(facing * st["dist"])
	player.collision_mask = mask
	var to: Vector2 = player.global_position
	ModArt.dash(game, player, from, to)
	if st["guard"] > 0.0:
		player.extend_invulnerability(st["guard"])
	if st.has("stun") or st.has("mark"):
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if e is BossBody or not e.has_method("take_damage"):
				continue
			var reach: float = PATH_REACH + (e.half_extent() if e.has_method("half_extent") else 8.0)
			if not _near_segment(e.global_position, from, to, reach):
				continue
			if st.has("stun"):
				e.apply_slow(0.02, st["stun"])
			if st.has("mark"):
				mark(e, st["mark"], st["mark_secs"], 0.0, 0, player)


## Anesthesia: puts `enemy` to sleep (and, at stage III, every enemy within
## `spread` of it). Bosses never sleep.
func _anesthesia(enemy: Node, st: Dictionary) -> void:
	if enemy.has_method("apply_sleep"):
		enemy.apply_sleep(st["secs"])
	if not st.has("spread"):
		return
	var at: Vector2 = enemy.global_position
	Visuals.ring(game, at, st["spread"], TINTS["sleep"])
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e == enemy or e is BossBody or not e.has_method("apply_sleep"):
			continue
		var reach: float = st["spread"] + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_to(at) <= reach:
			e.apply_sleep(st["secs"])


## Dead-Eye III: a melee hit on a marked enemy does double and uses the mark up.
func _dead_eye(enemy: Node, amount: int) -> int:
	var id := enemy.get_instance_id()
	if not _marks.has(id):
		return amount
	_unmark(id)
	Visuals.ring(game, enemy.global_position, 12.0, TINTS["mark"])
	return amount * 2


## Whirlwind III: the spin hits again (the katana's own hit: melee damage).
func _second_spin(player: Node, reach: float) -> void:
	if not is_instance_valid(player) or player.is_dead() or not game.is_wave_running():
		return
	_area(player.global_position, reach, player.melee_damage, player, 0.0, true, DamageStats.MELEE)
	Visuals.ring(game, player.global_position, reach, TINTS["wave"])


## Linker (the Engineer's wrench): lightning from `first` (just hit) to up
## to `jumps` more enemies within CHAIN_REACH, `amount` damage each, then
## (with `gadgets`, Linker III) through up to 2 of `source`'s equipment near
## `first`, each zapping an enemy too. Enemies in `done` (ids: the swing's
## hits and zaps so far) are skipped, and the ones zapped are added to it.
func _chain(first: Node, amount: int, jumps: int, done: Dictionary, source: Node, gadgets: bool) -> void:
	DamageStats.push(DamageStats.CLASS_MOD)
	_chain_zaps(first, amount, jumps, done, source, gadgets)
	DamageStats.pop()


func _chain_zaps(first: Node, amount: int, jumps: int, done: Dictionary, source: Node, gadgets: bool) -> void:
	var origin: Vector2 = first.global_position
	var at := origin
	for i in jumps:
		var best := _nearest_enemy(at, CHAIN_REACH, done)
		if best == null:
			break
		done[best.get_instance_id()] = true
		Visuals.line(game, at, best.global_position, TINTS["chain"])
		BossBody.deal(best, amount, source, Vector2.ZERO, best.global_position)
		at = best.global_position
	if not gadgets:
		return
	var used := 0
	for d: Node2D in get_tree().get_nodes_in_group("deployables"):
		if used >= 2 or d.get("owner_player") != source or d.global_position.distance_to(origin) > CHAIN_REACH:
			continue
		used += 1
		Visuals.line(game, origin, d.global_position, TINTS["chain"])
		var target := _nearest_enemy(d.global_position, CHAIN_REACH, done)
		if target:
			done[target.get_instance_id()] = true
			Visuals.line(game, d.global_position, target.global_position, TINTS["chain"])
			BossBody.deal(target, amount, source, Vector2.ZERO, target.global_position)


## Bulwark III: every enemy touching `p` takes melee damage x `share`.
func _thorns(p: Node, share: float) -> void:
	var amount := maxi(roundi(p.melee_damage * share), 1)
	DamageStats.push(DamageStats.CLASS_MOD)
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e is BossBody or not e.has_method("take_damage"):
			continue
		var r: float = e.half_extent() if e.has_method("half_extent") else 8.0
		if e.global_position.distance_to(p.global_position) <= r + 11.0:
			BossBody.deal(e, amount, p, Vector2.ZERO, e.global_position)
	DamageStats.pop()


# --- Equipment and pickups ----------------------------------------------------


## `player` used their equipment (any piece: Player.equipment_used):
## Overclock III charges up their next swings.
func _on_equipment_used(_deployed: Node, player: Node) -> void:
	if not _st.has(player):
		return
	var st: Dictionary = ClassMod.mechanics(player).get("overclock", {})
	if st.has("charged"):
		_st[player].charged = int(st["charged"])
		Visuals.ring(game, player.global_position, 16.0, TINTS["overclock"])


## GameBase: `collector` (one of our players) picked up a resource
## themselves (not a squad copy). Torque III takes time off their
## equipment's cooldown.
func on_resource_collected(collector: Node) -> void:
	if not _st.has(collector):
		return
	var st: Dictionary = ClassMod.mechanics(collector).get("spin", {})
	if st.has("pickup_cd"):
		collector.equipment_cooldown = maxf(collector.equipment_cooldown - st["pickup_cd"], 0.0)
