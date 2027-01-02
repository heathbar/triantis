extends Node2D

const CharacterClasses := preload("res://game/player/character_classes.gd")
const ClassMod := preload("res://game/class_mods/class_mod.gd")
const ModShot := preload("res://game/class_mods/mod_shot.gd")
const MeleeSwing := preload("res://game/weapons/melee_swing.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const Visuals := preload("res://game/class_mods/mod_fx_visuals.gd")
const Blast := preload("res://game/equipment/blast.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const Guns := preload("res://game/weapons/guns.gd")
const Reticle := preload("res://game/class_mods/mod_reticle.gd")
const Dot := preload("res://game/class_mods/mod_dot.gd")
const Spike := preload("res://game/class_mods/mod_spike.gd")
const Vortex := preload("res://game/class_mods/mod_vortex.gd")
const Hazard := preload("res://game/class_mods/mod_hazard.gd")
const Augments := preload("res://game/player/augments.gd")

const TINTS := {
	"pierce": Color(0.55, 0.9, 1.0), "mark": Color(1.0, 0.4, 0.4), "ricochet": Color(1.0, 0.9, 0.4),
	"flak": Color(1.0, 0.75, 0.3), "nail": Color(0.8, 0.8, 0.85),
	"chain": Color(0.6, 0.8, 1.0), "heal": Color(0.4, 1.0, 0.5), "toxin": Color(0.6, 1.0, 0.2),
	"fan": Color(1.0, 0.95, 0.7), "wave": Color(0.7, 0.9, 1.0), "laser": Color(1.0, 0.2, 0.2),
	"grenade": Color(1.0, 0.6, 0.25), "slow": Color(0.55, 0.8, 1.0), "drum": Color(1.0, 0.95, 0.6),
	"shred": Color(1.0, 0.55, 0.7), "salvage": Color(0.95, 0.85, 0.4), "recycler": Color(0.6, 1.0, 0.8),
	"overclock": Color(0.5, 0.9, 1.0), "stim": Color(1.0, 0.5, 0.9), "burn": Color(1.0, 0.45, 0.15),
	"push": Color(0.9, 0.8, 0.6), "brace": Color(0.9, 0.9, 0.7), "tracer": Color(1.0, 0.35, 0.3),
	"storm": Color(0.75, 0.95, 1.0), "frost": Color(0.6, 0.85, 1.0), "void": Color(0.6, 0.35, 1.0),
	"focus": Color(1.0, 0.9, 0.55), "sear": Color(1.0, 0.5, 0.15),
	"ring": Color(0.9, 0.8, 0.6), "sleep": Color(1.0, 0.93, 0.55), "ratchet": Color(1.0, 0.8, 0.4),
	"close": Color(1.0, 0.6, 0.35), "pump": Color(1.0, 0.85, 0.45), "choke": Color(0.85, 0.9, 1.0),
}
## Longer than any pellet flies.
const VOLLEY_SECS := 1.0
const FAN_GAP := 0.06
const HEAL_AMOUNT := 1
const HEAL_COOLDOWN := 1.0
const SPIKE_DAMAGE := 0.5
const SHRED_SECS := 4.0
const THORN_TICK := 0.5
const RIPOSTE_REACH := 32.0
const PATH_REACH := 10.0
const CHAIN_REACH := 90.0
const RATCHET_IDLE := 3.0
const SEAR_STACKS := 3
const SEAR_SECS := 2.5
const SEAR_HIT := 0.5
const VENT_FRAME := 0.05
## The grace keeps its boosts from flickering as the beam slips on and off an
## enemy.
const LASER_WIDTH := 4.0
const LASER_GRACE := 0.25
# Up to about 65 degrees off straight.
const WALL_FACING := 0.4
# Further out, it's one that hasn't walked in yet.
const EDGE_DEPTH := 24.0
# The HUD shows how big these have grown instead (augment_numbers).
const NUMBERED_BOOSTS := ["drum", "bulwark"]

var game: Node2D
var _st := {}
var _marks := {}
var _shred := {}
var _suppress := {}
var _volleys := {}
var _shoved: Array[Dictionary] = []
var _healed := {}
var _shields := {}
var _revive_hits := {}
var _spikes := {}
var _hazards: Array[Node] = []
var _chilled := {}
var _seared := {}
## They shatter whoever kills them.
var _frozen := {}
var _boosts := {}
var _laser_query: PhysicsShapeQueryParameters2D
var _time := 0.0


class PlayerState:
	## They carry over between segments.
	var shots := 0
	var volley := -1
	var pickups := 0
	var swings := 0
	var drum := 0.0
	var still := 0.0
	var laser: Array = []
	var laser_on := -INF
	var shot_bonus := 1.0
	var volley_bonus := 1.0
	var slug := false
	var swing_at := -INF
	var landed := true
	var next_double := false
	var fed_next := 0
	var loaded := 0
	var shots_landed := 0
	var swing_ready := false
	var saw_kills := 0
	var ratchet := 0
	var charged := 0
	var bulwark := 0
	var bulwark_at := -INF
	var bulwark_gun_at := -INF
	var thorn := 0.0
	var hot := false
	var timed := {}


func setup(game_node: Node2D) -> void:
	game = game_node
	z_index = 30


func _new_state(_player: Node) -> PlayerState:
	return PlayerState.new()


## CharacterClasses.stat_multiplier is exponential, so a percentage is the same
## number of points wherever the stat is.
static func _attr(pct: float, attribute_id: String = "") -> int:
	var top := CharacterClasses.mult_limits(attribute_id).y
	return roundi(100.0 * log(1.0 + pct) / log(top)) if pct > 0.0 else 0


func _boost_key(p: Node, kind: String) -> Object:
	var key := "%d:%s" % [p.get_instance_id(), kind]
	if not _boosts.has(key):
		_boosts[key] = {"player": p, "key": RefCounted.new(), "effects": {}}
	return _boosts[key]["key"]


## Only touches the player's stats when it changes.
func _set_boost(p: Node, kind: String, effects: Dictionary) -> void:
	var obj := _boost_key(p, kind)
	var entry: Dictionary = _boosts["%d:%s" % [p.get_instance_id(), kind]]
	if entry["effects"] == effects:
		return
	entry["effects"] = effects
	if effects.is_empty():
		p.remove_boost(obj)
	else:
		p.add_boost(obj, effects, kind not in NUMBERED_BOOSTS)


func _timed(p: Node, kind: String, effects: Dictionary, secs: float) -> void:
	if not _st.has(p):
		return
	_st[p].timed[kind] = _time + secs
	_set_boost(p, kind, effects)


func boost(p: Node, kind: String, pcts: Dictionary, secs: float) -> void:
	var effects := {}
	for attribute_id: String in pcts:
		effects[attribute_id] = _attr(pcts[attribute_id], attribute_id)
	_timed(p, kind, effects, secs)


func boost_points(p: Node, kind: String, points: Dictionary, secs: float) -> void:
	_timed(p, kind, points, secs)


func _area(at: Vector2, radius: float, amount: int, source: Node, stun := 0.0, melee := false,
		kind := DamageStats.CLASS_MOD, facing := 0.0, arc := TAU) -> void:
	DamageStats.push(kind)
	var outer: Node = Enemy.melee_striker
	if melee:
		Enemy.melee_striker = source
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("take_damage"):
			continue
		var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
		if e.global_position.distance_to(at) > reach:
			continue
		if arc < TAU and absf(angle_difference(facing, at.angle_to_point(e.global_position))) > arc / 2.0:
			continue
		BossBody.deal(e, maxi(amount, 1), source, Vector2.ZERO, at)
		if stun > 0.0 and not e is BossBody and e.has_method("apply_slow"):
			e.apply_slow(0.02, stun)
		if melee:
			_on_melee_hit(e, source, null)
	Enemy.melee_striker = outer
	DamageStats.pop()


func _nearest_enemy(at: Vector2, reach: float, skip: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_d := reach * reach
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if skip.has(e.get_instance_id()) or e is BossBody or not e.has_method("take_damage"):
			continue
		var d := at.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


static func _near_segment(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= r


static func is_burning(enemy: Node) -> bool:
	return burn_of(enemy) != null


static func burn_of(enemy: Node) -> Node:
	if not is_instance_valid(enemy):
		return null
	for child in enemy.get_children():
		if child is Dot and child.kind == "burn" and child.left > 0.0:
			return child
	return null


func _bulwark_gain(player: Node, st: Dictionary) -> void:
	var s: PlayerState = _st[player]
	s.bulwark = mini(s.bulwark + int(st["per"]), int(st["max"]))
	s.bulwark_at = _time
	_set_boost(player, "bulwark", {"armor": s.bulwark})


func _searer() -> Array:
	var best: Array = [null, 1.0]
	for p in _st:
		if not is_instance_valid(p):
			continue
		var st: Dictionary = ClassMod.mechanics(p).get("sear", {})
		if float(st.get("taken", 1.0)) > best[1]:
			best = [p, float(st["taken"])]
	return best


func _sear_check(enemy: Node) -> void:
	var id := enemy.get_instance_id()
	if _seared.has(id) or not "damage_taken_multiplier" in enemy or _searer()[0] == null:
		return
	_seared[id] = enemy
	_refresh_taken(enemy)


func _on_melee_hit(_enemy: Node, _player: Node, _swing: Node) -> void:
	pass


## Another squad's enemy is marked in its own game, so that squad is told.
func mark(enemy: Node, mult: float, secs: float, spread := 0.0, drop := 0, by: Node = null) -> void:
	if enemy.get("is_mirror"):
		if game.link and game.link.has_method("send_mark"):
			game.link.send_mark(enemy, mult, secs)
		return
	if not "damage_taken_multiplier" in enemy or enemy.is_dead():
		return
	var id := enemy.get_instance_id()
	var m: Dictionary = _marks.get(id, {"enemy": enemy, "until": 0.0, "reticle": null,
		"mult": 1.0, "spread": 0.0, "drop": 0, "by": null})
	if mult >= m["mult"]:
		m["by"] = by
	m["mult"] = maxf(m["mult"], mult)
	m["until"] = maxf(m["until"], _time + secs)
	m["spread"] = maxf(m["spread"], spread)
	m["drop"] = maxi(m["drop"], drop)
	if not is_instance_valid(m["reticle"]):
		m["reticle"] = Reticle.new()
		enemy.add_child(m["reticle"])
	_marks[id] = m
	_refresh_taken(enemy)


func _unmark(id: int) -> void:
	var m: Dictionary = _marks.get(id, {})
	_marks.erase(id)
	if m.is_empty():
		return
	if is_instance_valid(m["reticle"]):
		m["reticle"].queue_free()
	if is_instance_valid(m["enemy"]):
		_refresh_taken(m["enemy"])


func _refresh_taken(enemy: Node) -> void:
	var id := enemy.get_instance_id()
	var mult := 1.0
	var by := {}
	if _marks.has(id):
		mult *= _marks[id]["mult"]
		_weigh(by, _marks[id].get("by"), _marks[id]["mult"] - 1.0)
	if _shred.has(id):
		var shred: float = _shred[id]["per"] * _shred[id]["stacks"]
		mult *= 1.0 + shred
		_weigh(by, _shred[id].get("by"), shred)
	if _frozen.has(id) and _time < _frozen[id]["until"]:
		mult *= _frozen[id]["taken"]
		_weigh(by, _frozen[id].get("by"), _frozen[id]["taken"] - 1.0)
	if _seared.has(id) and is_burning(enemy):
		var sear := _searer()
		if sear[0] != null:
			mult *= sear[1]
			_weigh(by, sear[0], sear[1] - 1.0)
	enemy.damage_taken_multiplier = mult
	if "damage_taken_by" in enemy:
		enemy.damage_taken_by = by


static func _weigh(by: Dictionary, player: Variant, weight: float) -> void:
	if weight > 0.0 and is_instance_valid(player):
		by[player] = float(by.get(player, 0.0)) + weight


func poison(enemy: Node, dps: float, secs: float, spread: float, source: Node, heals := false,
		kind := "toxin", explode := 0.0, max_stacks := 1, batch := 0) -> void:
	for child in enemy.get_children():
		if child is Dot and child.kind == kind:
			child.batch = batch
			child.left = maxf(child.left, secs)
			child.per_stack = maxf(child.per_stack, dps)
			child.max_stacks = maxi(child.max_stacks, max_stacks)
			child.stacks = mini(child.stacks + 1, child.max_stacks)
			child.dps = child.per_stack * child.stacks
			if kind == "burn":
				_sear_check(enemy)
			return
	var d := Dot.new()
	d.kind = kind
	d.dps = dps
	d.per_stack = dps
	d.max_stacks = max_stacks
	d.left = secs
	d.spread = spread
	d.heals = heals
	d.explode = explode
	d.batch = batch
	d.source = source
	# Its callers push CLASS_MOD when the fire is a mod's rather than the
	# Flamethrower's own.
	d.credit_as = DamageStats.current()
	d.defense = DamageStats.defense()
	d.fx = self
	enemy.add_child(d)
	if kind == "burn":
		_sear_check(enemy)


func heal_nearest(at: Vector2, healer: Node = null) -> void:
	var best: Node2D = null
	var best_d := INF
	for p: Node2D in game.all_players:
		var d := p.global_position.distance_squared_to(at)
		if not p.is_dead() and d < best_d:
			best_d = d
			best = p
	if best and _time >= _healed.get(best, -INF):
		_healed[best] = _time + HEAL_COOLDOWN
		best.heal(HEAL_AMOUNT, healer)
		Visuals.ring(game, best.global_position, 12.0, TINTS["heal"])


func add_spike(shooter: Node, at: Vector2, secs: float, damage: int) -> void:
	if not is_instance_valid(shooter) or not game.is_wave_running():
		return
	var st: Dictionary = ClassMod.mechanics(shooter).get("nail", {})
	var cap := int(st.get("max", 8))
	var list: Array = _spikes.get(shooter.get_instance_id(), [])
	list = list.filter(func(s) -> bool: return is_instance_valid(s))
	while list.size() >= cap:
		list.pop_front().queue_free()
	var spike := Spike.new()
	spike.left = secs
	spike.damage = maxi(roundi(damage * SPIKE_DAMAGE), 1)
	spike.slow = st.get("slow", 1.0)
	spike.source = shooter
	spike.position = at
	game.add_child(spike)
	list.append(spike)
	_spikes[shooter.get_instance_id()] = list
	if Visuals.echo.is_valid():
		Visuals.echo.call("spike", [shooter, at, secs, spike.slow, cap])


func add_hazard(a: Vector2, b: Vector2, radius: float, secs: float, damage: int, source: Node,
		color: Color) -> void:
	if not game.is_wave_running():
		return
	var h := Hazard.new()
	h.position = a
	h.to = b - a
	h.radius = radius
	h.left = secs
	h.damage = damage
	h.source = source
	h.color = color
	game.add_child(h)
	_hazards = _hazards.filter(func(x) -> bool: return is_instance_valid(x))
	_hazards.append(h)
	if Visuals.echo.is_valid():
		Visuals.echo.call("hazard", [a, b, radius, secs, color])


## Kept with the burning lines, so a new round clears it.
func add_vortex(at: Vector2, radius: float, secs: float, pull: float, crush := 0.0,
		crush_damage := 0, source: Node = null) -> void:
	if not game.is_wave_running():
		return
	var v := Vortex.new()
	v.position = at
	v.radius = radius
	v.left = secs
	v.pull = pull
	v.crush = crush
	v.crush_damage = crush_damage
	v.source = source
	v.fx = self
	game.add_child(v)
	_hazards = _hazards.filter(func(x) -> bool: return is_instance_valid(x))
	_hazards.append(v)
	if Visuals.echo.is_valid():
		Visuals.echo.call("vortex", [at, radius, secs])


func bomblets(at: Vector2, count: int, damage: int, source: Node) -> void:
	for k in count:
		var timer := get_tree().create_timer(0.12 * (k + 1), false, true)
		var spot := at + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 24.0)
		timer.timeout.connect(func() -> void:
			if not game.is_wave_running():
				return
			_area(spot, 14.0, damage, source if is_instance_valid(source) else null)
			Visuals.blast(game, spot, 14.0))
