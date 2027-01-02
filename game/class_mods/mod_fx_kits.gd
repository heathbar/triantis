extends "res://game/class_mods/mod_fx_melee.gd"
# It wraps the Class Mods' own hooks rather than adding to them, because those
# stop at once for a player without mods.

const Kits := preload("res://game/kits/kits.gd")
const Stuck := preload("res://game/kits/stuck.gd")
const ScorchPatch := preload("res://game/kits/scorch_patch.gd")

const LOADED_TINT := Color(1.0, 0.8, 0.35)
const MARK_Y := 19.0
# Without a limit, four seconds of throwing would make one Katana hit do almost
# five times its damage.
const KNIFE_BONUS := 0.15
const MOST_KNIVES := 10
# More patches than this cost frames, not enemies.
const MOST_PATCHES := 12
const PATCH_MERGE := 11.0
const PATCH_TICK := 0.3
const PATCH_ECHO := 1.0
# A boss is far too big to tell by its centre which half of a Ball and Chain's
# swing it's in.
const CORE_EXTENT := 8.0
const GADGET_EXTENT := 12.0
const CLANG := preload("res://assets/weapons/equipment/turret_clang.wav")
const CLANG_VOLUME := 0.12

var _mined := {}
var _patches := {}
var _patch_tick := 0.0


func new_shot_script(player: Node) -> Script:
	var script := super(player)
	if script == null and _st.has(player) \
			and (Kits.perk(player, "loaded_shots") > 0.0 or _suit_of(player) != null):
		return ModShot
	return script


func prepare_shot(shot: Node, player: Node) -> bool:
	if shot.get_script() != ModShot or not _st.has(player):
		return super(shot, player)
	var s: PlayerState = _st[player]
	var loaded := false
	if s.volley != Engine.get_physics_frames():
		# shot_bonus is also what a Bayonet or Stock Bash leaves for the next
		# shot. The larger one counts, not both.
		loaded = s.loaded > 0
		if loaded:
			s.loaded -= 1
			s.shot_bonus = maxf(s.shot_bonus, Kits.perk(player, "loaded_bonus", 1.0))
		var suit := _suit_of(player)
		if suit:
			s.shot_bonus = maxf(s.shot_bonus, float(suit.stats["shot"]))
			suit.expire()
	var keep := super(shot, player)
	if loaded:
		shot.tint = LOADED_TINT
	return keep


func _suit_of(player: Node) -> Node:
	if not player.is_in_group(&"cloaked"):
		return null
	for d in get_tree().get_nodes_in_group("deployables"):
		if d is Deployable and d.owner_player == player and d.stats.has("shot") \
				and not d.is_queued_for_deletion():
			return d
	return null


func on_shot_hit(shot: Node, enemy: Node) -> void:
	super(shot, enemy)
	var p: Node = shot.shooter
	if not is_instance_valid(p) or not _st.has(p) or shot.has_meta("melee"):
		return
	_count_landed(shot, p)
	if not is_instance_valid(enemy) or enemy.is_dead():
		return
	if shot.stick_secs > 0.0:
		Stuck.stick(enemy, p, shot.wave_art, shot.global_position, shot.direction, shot.stick_secs)
	if shot.pin_secs > 0.0 and shot.pierce_left == 0 and not enemy is BossBody:
		watch_for_wall(enemy, shot.direction * shot.knockback, shot.pin_secs)
		Stuck.stick(enemy, null, shot.wave_art, shot.global_position, shot.direction, shot.pin_secs)


# Shots count once however many enemies they go through.
func _count_landed(shot: Node, p: Node) -> void:
	var needed := int(Kits.perk(p, "swing_after"))
	if needed == 0 or shot.has_meta("landed"):
		return
	shot.set_meta("landed", true)
	var s: PlayerState = _st[p]
	if s.swing_ready:
		return
	s.shots_landed += 1
	if s.shots_landed >= needed:
		s.shots_landed = 0
		s.swing_ready = true
		Visuals.ring(game, p.global_position, 12.0, LOADED_TINT)


# Other squads' games show each leg as a shot of its own.
func show_return(shot: Node) -> void:
	if ModShot.echo.is_valid():
		ModShot.echo.call(shot)
	elif game.link:
		game.link.report_shot(shot)


func watch_for_wall(enemy: Node, push: Vector2, stun: float) -> void:
	if push == Vector2.ZERO:
		return
	if enemy.get("is_mirror"):
		# Its own game moves it, so all we can do is look where it's headed.
		var from: Vector2 = enemy.global_position
		var to: Vector2 = from + push / maxf(enemy.mass, 0.01) + push.normalized() * enemy.half_extent()
		var query := PhysicsRayQueryParameters2D.create(from, to,
			PhysicsLayers.WALLS | PhysicsLayers.FENCES)
		if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			wall_stun(enemy, stun)
		return
	_shoved.append({"enemy": enemy, "until": _time + 0.5, "stun": stun, "dir": push.normalized()})


func _on_child(node: Node, player: Node) -> void:
	super(node, player)
	if node.get_script() != MeleeSwing or node.cosmetic or not _st.has(player):
		return
	if _st[player].swing_ready:
		node.damage *= 2
		node.set_meta("charged", true)
	if Guns.shot_features(player.gun).has("stick") or _inner_damage(node.weapon_type) < 1.0:
		node.damage_for = _kit_damage.bind(node, player, node.damage_for)
	node.hit_enemy.connect(_on_kit_hit.bind(player, node))
	if Kits.perk(player, "hurry_secs") > 0.0:
		_hit_gadgets(node, player)


static func _inner_damage(type_id: String) -> float:
	for type: Dictionary in MeleeSwing.Melee.TYPES:
		if type["id"] == type_id:
			return float(type.get("inner_damage", 1.0))
	return 1.0


func _kit_damage(enemy: Node, amount: int, swing: Node, player: Node, inner: Callable) -> int:
	var out := amount
	if _in_the_inner_half(enemy, swing, player):
		out = maxi(roundi(amount * _inner_damage(swing.weapon_type)), 1)
	# Dead-Eye III and the knives both raise the hit. The larger one counts.
	var modded := int(inner.call(enemy, out)) if inner.is_valid() else out
	var knives := mini(Stuck.take(enemy, player), MOST_KNIVES)
	return maxi(modded, roundi(out * (1.0 + KNIFE_BONUS * knives)))


func _in_the_inner_half(enemy: Node, swing: Node, player: Node) -> bool:
	var there: Vector2 = enemy.global_position - player.global_position
	var big := maxf(Deployable.half_extent(enemy, there) - CORE_EXTENT, 0.0)
	return there.length() - big < (swing.inner + swing.reach) / 2.0


func _on_kit_hit(enemy: Node, player: Node, swing: Node) -> void:
	if not is_instance_valid(player):
		return
	var s: PlayerState = _st[player]
	if not swing.has_meta("kit_landed"):
		swing.set_meta("kit_landed", true)
		var shots := int(Kits.perk(player, "loaded_shots"))
		if shots > 0:
			if swing.has_meta("charged"):
				s.swing_ready = false
			s.loaded = shots
			Visuals.ring(game, player.global_position, 9.0, LOADED_TINT)
	if not is_instance_valid(enemy):
		return
	if Kits.perk(player, "mine_enemy") > 0.0 and ModShot.is_big(enemy):
		_mine(enemy, player)
	# Our own enemies' deaths come through on_enemy_died.
	if enemy.get("is_mirror") and ModShot._killed(enemy):
		melee_kill(player)


func _mine(enemy: Node, player: Node) -> void:
	var boss: bool = enemy is BossBody
	var id: int = enemy.boss.get_instance_id() if boss else enemy.get_instance_id()
	if int(_mined.get(id, 0)) >= int(Kits.perk(player, "mine_boss" if boss else "mine_enemy")):
		return
	_mined[id] = int(_mined.get(id, 0)) + 1
	# On the player's side of it: a boss's middle is out of everyone's reach.
	var toward: Vector2 = enemy.global_position.direction_to(player.global_position)
	var at: Vector2 = enemy.global_position + toward * Deployable.half_extent(enemy, toward)
	game.drop_mined(at)


func melee_kill(player: Node) -> void:
	if not _st.has(player):
		return
	var saw := int(Kits.perk(player, "saw_kills"))
	if saw > 0:
		_st[player].saw_kills = mini(_st[player].saw_kills + 1, saw)
	for d in get_tree().get_nodes_in_group("deployables"):
		if d is Deployable and d.owner_player == player and d.has_method("melee_kill"):
			d.melee_kill()


# A swing that only hits a turret is neither a hit nor a miss, so it doesn't
# wind Ratchet down.
func _hit_gadgets(swing: Node, player: Node) -> void:
	for d in get_tree().get_nodes_in_group("deployables"):
		if not d is Deployable or d.ghost or d.owner_player != player or not d.can_hurry():
			continue
		var there: Vector2 = d.global_position - player.global_position
		var dist := there.length()
		if dist - GADGET_EXTENT > swing.reach:
			continue
		if dist > GADGET_EXTENT and swing.arc < TAU and absf(angle_difference(
				player.body.rotation, there.angle())) > swing.arc / 2.0 + atan2(GADGET_EXTENT, dist):
			continue
		d.hurry(Kits.perk(player, "hurry_secs"))
		_st[player].landed = true
		Visuals.ring(game, d.global_position, 14.0, TINTS["ratchet"])
		Global.play_sfx(CLANG, CLANG_VOLUME)


func _tick_kit(p: Node, s: PlayerState) -> void:
	var saw := int(Kits.perk(p, "saw_kills"))
	if saw > 0 and s.saw_kills >= saw and _heal_nearest_hurt(p):
		s.saw_kills = 0


func _heal_nearest_hurt(medic: Node) -> bool:
	var best: Node2D = null
	var best_d := INF
	for p: Node2D in game.all_players:
		var d := p.global_position.distance_squared_to(medic.global_position)
		if not p.is_dead() and p.health < p.max_health and d < best_d:
			best_d = d
			best = p
	if best == null:
		return false
	best.heal(HEAL_AMOUNT, medic)
	Visuals.ring(game, best.global_position, 12.0, TINTS["heal"])
	return true


func _has_kit_marks() -> bool:
	for p in _st:
		if _st[p].loaded > 0 or _st[p].swing_ready:
			return true
	return false


func _draw_kit_marks(at: Vector2, s: PlayerState) -> void:
	for i in s.loaded:
		draw_rect(Rect2((at + Vector2(i * 4.0 - s.loaded * 2.0 + 0.5, MARK_Y)).round(), Vector2(3, 2)),
			LOADED_TINT)
	if s.swing_ready:
		var glint := 0.6 + 0.4 * sin(_time * 10.0)
		var top := (at + Vector2(0, MARK_Y + 5.0)).round()
		draw_line(top + Vector2(-6, 0), top + Vector2(6, 0), Color(1, 1, 1, glint), 2.0)


func scorch(shot: Node) -> void:
	var p: Node = shot.shooter
	if not is_instance_valid(p) or not game.is_wave_running():
		return
	var mine: Array = _patches.get(p, []).filter(func(x: Variant) -> bool: return is_instance_valid(x))
	_patches[p] = mine
	var patch: ScorchPatch = null
	for old: ScorchPatch in mine:
		if old.global_position.distance_to(shot.global_position) <= PATCH_MERGE:
			patch = old
			break
	if patch == null:
		while mine.size() >= MOST_PATCHES:
			mine.pop_front().queue_free()
		patch = ScorchPatch.new()
		patch.position = shot.global_position
		game.add_child(patch)
		mine.append(patch)
	patch.left = shot.scorch_secs
	patch.life = shot.scorch_secs
	patch.dps = maxf(shot.damage * shot.burn_dps, 0.1)
	patch.burn_secs = shot.burn_secs
	patch.stacks = shot.scorch_stacks
	if Visuals.echo.is_valid() and _time - patch.told_at > PATCH_ECHO:
		patch.told_at = _time
		var half := Vector2(ScorchPatch.RADIUS / 2.0, 0)
		Visuals.echo.call("hazard", [patch.position - half, patch.position + half, ScorchPatch.RADIUS,
			shot.scorch_secs, TINTS["burn"]])


func _tick_patches(delta: float) -> void:
	_patch_tick -= delta
	if _patch_tick > 0.0:
		return
	_patch_tick = PATCH_TICK
	for p: Variant in _patches.keys():
		var mine: Array = _patches[p].filter(func(x: Variant) -> bool: return is_instance_valid(x))
		if mine.is_empty() or not is_instance_valid(p):
			_patches.erase(p)
			continue
		_patches[p] = mine
		for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
			if enemy is BossBody or not enemy.has_method("half_extent") or enemy.is_dead():
				continue
			for patch: ScorchPatch in mine:
				var reach: float = ScorchPatch.RADIUS + enemy.half_extent() * 0.5
				if enemy.global_position.distance_squared_to(patch.global_position) <= reach * reach:
					_ground_fire(enemy, patch, p)
					break


func _ground_fire(enemy: Node, patch: ScorchPatch, p: Node) -> void:
	var fire := burn_of(enemy)
	if fire and fire.stacks >= patch.stacks:
		# The gun can pile on more than the ground does: only keep those alight.
		fire.left = maxf(fire.left, patch.burn_secs)
		return
	DamageStats.push(DamageStats.GUN)
	poison(enemy, patch.dps, patch.burn_secs, 0.0, p, false, "burn",
		ClassMod.mechanics(p).get("burn", {}).get("explode", 0.0), patch.stacks)
	DamageStats.pop()


func _clear_kits() -> void:
	_mined.clear()
	for mine: Array in _patches.values():
		for patch: Variant in mine:
			if is_instance_valid(patch):
				patch.queue_free()
	_patches.clear()
