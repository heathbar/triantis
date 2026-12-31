extends Node2D
## The base of the Class Mod effects node (game/class_mods/class_mod_fx.gd,
## which says what it does): its numbers, the state it keeps, attribute
## boosts, and what Class Mods leave behind on enemies and in the field
## (marks, shred, poison / fire / bleed, spike traps, burning lines, Void
## vortexes, heals), shared by the gun mods (mod_fx_guns.gd) and the melee
## mods (mod_fx_melee.gd) built on it.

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
## How long a volley's hits are counted for (Point Blank III, Pump Action):
## longer than any pellet flies.
const VOLLEY_SECS := 1.0
## Fan bursts: seconds between the shots.
const FAN_GAP := 0.06
## Heals: half hearts, and seconds before the same player can be healed again.
const HEAL_AMOUNT := 1
const HEAL_COOLDOWN := 1.0
## Spike traps: damage x the rivet's (reach and timing: mod_spike.gd).
const SPIKE_DAMAGE := 0.5
## Seconds a Shredder stack lasts after the last hit.
const SHRED_SECS := 4.0
## Seconds between Bulwark thorn hits.
const THORN_TICK := 0.5
## Riposte: how close an enemy must be to be countered / stunned.
const RIPOSTE_REACH := 32.0
## Lunges: how close to the path an enemy or squadmate counts as passed.
const PATH_REACH := 10.0
## Linker: how far its lightning jumps (enemy to enemy, and to equipment).
const CHAIN_REACH := 90.0
## Ratchet: seconds without a swing before it winds all the way down.
const RATCHET_IDLE := 3.0
## Searing III: stacks of fire a burning enemy's fire gives each enemy it
## blows onto, the seconds they burn, and the hit (x the swing's damage).
const SEAR_STACKS := 3
const SEAR_SECS := 2.5
const SEAR_HIT := 0.5
## Afterburner III: seconds per frame of the vent's ring of fire.
const VENT_FRAME := 0.05
## Laser Sight: how wide the beam is for finding enemies on it, and how long
## its boosts stay on after it slips off an enemy (so they don't flicker).
const LASER_WIDTH := 4.0
const LASER_GRACE := 0.25

## The game scene (a GameBase: game/arena/arena_game.gd or game/braid/braid_game.gd).
var game: Node2D
## Our players -> their running state (a PlayerState).
var _st := {}
## Marked enemies: instance id -> {"enemy", "until", "reticle", "mult", "spread", "drop"}.
var _marks := {}
## Shredded enemies: instance id -> {"enemy", "stacks", "per", "until"}.
var _shred := {}
## Suppression: enemy instance id -> [hit times].
var _suppress := {}
## Volley hits (Point Blank III, Pump Action): "player id:volley" ->
## {"at", "hits" (pellets landed), "per" ({enemy id: pellets}), "cut"
## (Pump Action's cut used)}.
var _volleys := {}
## Bulldozer III: [{"enemy", "until", "stun"}] watched for hitting a wall.
var _shoved: Array[Dictionary] = []
## Heal cooldowns: our player -> time, or "squad:slot" -> time.
var _healed := {}
## Triage III: players with a shield (player -> true).
var _shields := {}
## Stim Darts III: knocked-out player -> shots that passed them.
var _revive_hits := {}
## Spike traps per shooter: instance id -> [spike, ...].
var _spikes := {}
## Burning lines.
var _hazards: Array[Node] = []
## Frost: enemies an orb slowed, instance id -> time the slow wears off.
var _chilled := {}
## Searing: burning enemies taking its extra damage, instance id -> enemy.
var _seared := {}
## Frost III: our enemies frozen by a player with it, instance id ->
## {"enemy", "until", "by" (that player), "taken" (x damage while frozen),
## "shatter" (px)}. They take more damage until then, and shatter if they
## die before it (whoever kills them).
var _frozen := {}
## Attribute boosts: "player id:kind" -> {"player", "key" (the boost's
## source object), "effects"}.
var _boosts := {}
## Laser Sight's enemy query (one, reused every frame).
var _laser_query: PhysicsShapeQueryParameters2D
var _time := 0.0


## One player's running Class Mod state (see _st).
class PlayerState:
	## Volleys fired (a shotgun blast is one), the physics frame the last one
	## started on, resources picked up (Recycler) and melee swings. They carry
	## over between segments.
	var shots := 0
	var volley := -1
	var pickups := 0
	var swings := 0
	## Drum Mag: seconds spent firing. Emplacement: seconds standing still.
	var drum := 0.0
	var still := 0.0
	## Laser Sight: the beam ([from, to, on an enemy?], or empty) and when it
	## was last on an enemy.
	var laser: Array = []
	var laser_on := -INF
	## Damage x for the next volley (Bayonet, Shove), the x the volley being
	## fired got, and whether that volley is a Choke III slug.
	var shot_bonus := 1.0
	var volley_bonus := 1.0
	var slug := false
	## When the last swing started and whether it hit anything (Ratchet), and
	## whether the next swing hits double (Riposte).
	var swing_at := -INF
	var landed := true
	var next_double := false
	## Ratchet stacks, and Overclock III's double-damage swings left.
	var ratchet := 0
	var charged := 0
	## Bulwark armour, when it last grew, and Thorns' tick countdown.
	var bulwark := 0
	var bulwark_at := -INF
	var bulwark_gun_at := -INF
	var thorn := 0.0
	## Afterburner: whether the Flamethrower was overheated last frame.
	var hot := false
	## Timed boost kind -> the _time it ends.
	var timed := {}


func setup(game_node: Node2D) -> void:
	game = game_node
	z_index = 30


func _new_state(_player: Node) -> PlayerState:
	return PlayerState.new()


# --- Attribute boosts ---------------------------------------------------------


## The `attribute_id` boost that gives x (1 + pct) (CharacterClasses.stat_multiplier
## is exponential up to its +100 multiplier).
static func _attr(pct: float, attribute_id: String = "") -> int:
	var top := CharacterClasses.mult_limits(attribute_id).y
	return roundi(100.0 * log(1.0 + pct) / log(top)) if pct > 0.0 else 0


func _boost_key(p: Node, kind: String) -> Object:
	var key := "%d:%s" % [p.get_instance_id(), kind]
	if not _boosts.has(key):
		_boosts[key] = {"player": p, "key": RefCounted.new(), "effects": {}}
	return _boosts[key]["key"]


## Sets `p`'s `kind` boost to `effects` ({} = none), only touching the
## player's stats when it changes.
func _set_boost(p: Node, kind: String, effects: Dictionary) -> void:
	var obj := _boost_key(p, kind)
	var entry: Dictionary = _boosts["%d:%s" % [p.get_instance_id(), kind]]
	if entry["effects"] == effects:
		return
	entry["effects"] = effects
	if effects.is_empty():
		p.remove_boost(obj)
	else:
		p.add_boost(obj, effects)


## A boost that lasts `secs` (refreshed if it's already on).
func _timed(p: Node, kind: String, effects: Dictionary, secs: float) -> void:
	if not _st.has(p):
		return
	_st[p].timed[kind] = _time + secs
	_set_boost(p, kind, effects)


## A boost that isn't a Class Mod's (Siege's Ammo Depot): `attribute_id`
## x (1 + `pct`) for `secs`.
func boost(p: Node, kind: String, attribute_id: String, pct: float, secs: float) -> void:
	_timed(p, kind, {attribute_id: _attr(pct, attribute_id)}, secs)


# --- Areas --------------------------------------------------------------------


## `amount` damage (and a `stun`) to every enemy within `radius` of `at`.
## With `melee`, each hit counts as `source`'s melee hit (Bulwark). `kind`:
## what it counts as on the DAMAGE page (DamageStats); rings, quakes,
## shatters and bomblets are their Class Mod's.
func _area(at: Vector2, radius: float, amount: int, source: Node, stun := 0.0, melee := false,
		kind := DamageStats.CLASS_MOD) -> void:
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
		BossBody.deal(e, maxi(amount, 1), source, Vector2.ZERO, at)
		if stun > 0.0 and not e is BossBody and e.has_method("apply_slow"):
			e.apply_slow(0.02, stun)
		if melee:
			_on_melee_hit(e, source, null)
	Enemy.melee_striker = outer
	DamageStats.pop()


## The nearest live enemy (not a boss) within `reach` of `at` not in `skip` (ids), or null.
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


## True if `enemy` is on fire (a "burn" Dot: Incendiary or the
## Flamethrower).
static func is_burning(enemy: Node) -> bool:
	return burn_of(enemy) != null


## `enemy`'s fire (its "burn" Dot), or null.
static func burn_of(enemy: Node) -> Node:
	if not is_instance_valid(enemy):
		return null
	for child in enemy.get_children():
		if child is Dot and child.kind == "burn" and child.left > 0.0:
			return child
	return null


## Bulwark: one hit's worth of armour for `player`.
func _bulwark_gain(player: Node, st: Dictionary) -> void:
	var s: PlayerState = _st[player]
	s.bulwark = mini(s.bulwark + int(st["per"]), int(st["max"]))
	s.bulwark_at = _time
	_set_boost(player, "bulwark", {"armor": s.bulwark})


## Our strongest Searing: [player, x damage taken], or [null, 1.0].
func _searer() -> Array:
	var best: Array = [null, 1.0]
	for p in _st:
		if not is_instance_valid(p):
			continue
		var st: Dictionary = ClassMod.mechanics(p).get("sear", {})
		if float(st.get("taken", 1.0)) > best[1]:
			best = [p, float(st["taken"])]
	return best


## Searing: `enemy` just caught fire (or burns more).
func _sear_check(enemy: Node) -> void:
	var id := enemy.get_instance_id()
	if _seared.has(id) or not "damage_taken_multiplier" in enemy or _searer()[0] == null:
		return
	_seared[id] = enemy
	_refresh_taken(enemy)


## A melee hit by `player` (mod_fx_melee.gd fills it in; _area calls it for
## hits that count as melee).
func _on_melee_hit(_enemy: Node, _player: Node, _swing: Node) -> void:
	pass


# --- What Class Mods leave behind ---------------------------------------------


## Marks `enemy`: it takes x `mult` damage for `secs`. A marked enemy that
## dies passes its mark on to enemies within `spread` px, and drops `drop`
## extra resources. Another squad's enemy (a mirror) is marked in its own
## game: we tell that squad (just the multiplier and time). `by`: whose mark
## it is (the strongest mark's marker gets the extra damage it makes the
## enemy take: DamageStats), null for another squad's.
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


## An enemy's damage multiplier: its mark times its shred times Frost III's
## freeze. Whose they are goes with it, weighted by how much each adds
## (Enemy.damage_taken_by).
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


## Poisons (or burns, or bleeds: `kind`) `enemy`: `dps` damage a second for
## `secs`, credited to `source`. When it dies, enemies within `spread` px
## catch it, with `heals` the nearest player in our squad gets half a heart,
## and with `explode` > 0 it bursts that wide. With `max_stacks` > 1 each
## new dose adds another `dps` (up to that many) and refreshes the timer;
## otherwise it only refreshes the timer and keeps the stronger dps.
func poison(enemy: Node, dps: float, secs: float, spread: float, source: Node, heals := false,
		kind := "toxin", explode := 0.0, max_stacks := 1) -> void:
	for child in enemy.get_children():
		if child is Dot and child.kind == kind:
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
	d.source = source
	# The gun's own fire (the Flamethrower's) or a Class Mod's, by whatever is
	# dealing damage now (its callers push CLASS_MOD for theirs).
	d.credit_as = DamageStats.current()
	d.defense = DamageStats.defense()
	d.fx = self
	enemy.add_child(d)
	if kind == "burn":
		_sear_check(enemy)


## Toxin III: half a heart to the player in our squad nearest `at` (at most
## once a second for each). `healer`: whose Toxin it was (challenges).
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


## A spike trap at `at` for `secs`, hurting enemies that touch it. Each
## shooter has at most their stage's number (the oldest goes).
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


## A burning line (from `a` to `b`), `radius` wide,
## hurting enemies on it `damage` every Hazard.TICK for `secs`.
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


## Void III: a vortex at `at` for `secs`, dragging enemies within `radius`
## into it at up to `pull` px a second, then collapsing: `crush_damage` to
## everything within `crush` px of its middle, by `source` (kept with the
## burning lines, so a new round clears it).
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


## Underbarrel III: `count` small bursts scattered round `at`, one after another.
func bomblets(at: Vector2, count: int, damage: int, source: Node) -> void:
	for k in count:
		var timer := get_tree().create_timer(0.12 * (k + 1), false, true)
		var spot := at + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 24.0)
		timer.timeout.connect(func() -> void:
			if not game.is_wave_running():
				return
			_area(spot, 14.0, damage, source if is_instance_valid(source) else null)
			Visuals.blast(game, spot, 14.0))
