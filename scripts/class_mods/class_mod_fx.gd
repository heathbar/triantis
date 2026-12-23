extends Node2D
## Makes Class Mods (scripts/class_mods/class_mod.gd) happen in play, for
## our squad's players, in the arena and the Campaign alike (GameBase adds
## one and watch()es each player as they spawn).
##
## What it needs from the game: all_players, is_wave_running(),
## _drop_resources(), shot_bounds() (where Ricochet shots bounce in a game
## without walls) and `link` (another squad's game, if any: shots are
## reported to it, and when it has send_mark / remote_player_keys / send_heal,
## marks and heals reach other squads too). A player can have several branches going at once, so everything
## here looks picks up by mechanic (ClassMod.mechanics) and stacks
## what applies. It hooks the players' existing weapons from outside:
##   - each shot a player fires (their shot_fired signal) is swapped for a
##     ModShot (scripts/class_mods/mod_shot.gd) carrying every gun Class Mod
##     they have, plus a burst after it for Fan / Spray; Choke narrows a
##     volley's pellets (or folds them into one slug), and Point Blank /
##     Pump Action count each volley's hits (_volley_hit),
##   - a Laser Sight beam along each aiming player's line of fire,
##   - each melee swing (a MeleeSwing child added to the player) is widened
##     (spin), carries the player forward (lunge), fixes it to the gun
##     (bayonet), throws shots (wave), sends
##     a ring (ring) or shoves (shove), hits harder as it ratchets up
##     (Ratchet), and its hits feed Bulwark, put enemies to sleep
##     (Anesthesia), reload the gun (Stock Bash), recharge equipment
##     (Overclock) and jump to more enemies (Linker),
##   - attribute boosts (Player.add_boost) for the timed and conditional
##     ones: Drum Mag, Emplacement, Laser Sight, Stim Darts...,
##   - Player.hit_filter for Riposte blocks and Triage shields,
##   - the Flamethrower overheating (Afterburner III's vent; Afterburner's
##     longer heat and shorter lockout are in Player.gun_stats).
## Guns with shot features (Guns.shot_features: the Flamethrower's burning
## puffs, the Arcane Staff's orbs) have every shot swapped for a ModShot
## too, with or without mods.
## It also keeps what those leave behind: marks and shred on enemies,
## poison / fire / bleed, spike traps, burning lines, Void vortexes, and
## heals for our players (and other squads', through the link).
## Damage a Class Mod deals itself, rather than through the weapon's own shot
## or swing, pushes DamageStats.CLASS_MOD (scripts/damage_stats.gd) so the
## end-of-run DAMAGE page counts it as the mod's.

const CharacterClasses := preload("res://scripts/character_classes.gd")
const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const MeleeSwing := preload("res://scripts/melee_swing.gd")
const Projectile := preload("res://scripts/projectile.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")
const Visuals := preload("res://scripts/class_mods/mod_fx_visuals.gd")
const Blast := preload("res://scripts/equipment/blast.gd")
const ModArt := preload("res://scripts/class_mods/mod_art.gd")
const Guns := preload("res://scripts/guns.gd")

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
## Spike traps: radius, seconds between hits, damage x the rivet's.
const SPIKE_RADIUS := 10.0
const SPIKE_TICK := 0.35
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

## The game scene (a GameBase: scripts/game.gd or scripts/braid/braid_game.gd).
var game: Node2D
## Our players -> their running state (see _new_state).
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


func setup(game_node: Node2D) -> void:
	game = game_node
	z_index = 30


func watch(player: Node) -> void:
	player.shot_fired.connect(_on_shot.bind(player))
	player.child_entered_tree.connect(_on_child.bind(player))
	player.hit_filter = _filter_hit.bind(player)
	if player.has_signal("equipment_used"):
		player.equipment_used.connect(_on_equipment_used.bind(player))
	_st[player] = _new_state(player)


func _new_state(_player: Node) -> Dictionary:
	return {
		"shots": 0, "volley": -1, "drum": 0.0, "still": 0.0, "kills": 0,
		"laser": [], "laser_on": -INF,
		"shot_bonus": 1.0, "volley_bonus": 1.0, "slug": false,
		"swing_at": -INF, "next_double": false, "swings": 0,
		"landed": true, "ratchet": 0, "charged": 0,
		"bulwark": 0, "bulwark_at": -INF, "thorn": 0.0,
		"hot": false,
		"timed": {},
	}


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
	for player in _st.keys():
		if is_instance_valid(player):
			_tick_player(player, delta)
	for key in _volleys.keys():
		if _time - _volleys[key]["at"] > VOLLEY_SECS:
			_volleys.erase(key)
	_tick_shoved()
	queue_redraw()


# --- Per player, every frame ---------------------------------------------------

func _tick_player(p: Node, delta: float) -> void:
	var ev := ClassMod.mechanics(p)
	var s: Dictionary = _st[p]
	var alive: bool = not p.is_dead() and game.is_wave_running()
	# No shooting while meleeing (Player.melee_busy), so no aim for gun mods.
	var aim: Vector2 = p._read_aim() if alive and not p.melee_busy() else Vector2.ZERO
	var moving: bool = alive and p._read_direction() != Vector2.ZERO

	if ev.has("laser"):
		_tick_laser(p, s, ev["laser"], aim, alive)
	if ev.has("drum"):
		var st: Dictionary = ev["drum"]
		s["drum"] = s["drum"] + delta if aim != Vector2.ZERO and not p.overheated else 0.0
		var pct := snappedf(minf(st["per_sec"] * s["drum"], st["max"]), 0.05)
		_set_boost(p, "drum", {"fire_rate": _attr(pct)} if pct > 0.0 else {})
	if ev.has("brace"):
		var st: Dictionary = ev["brace"]
		s["still"] = s["still"] + delta if alive and not moving else 0.0
		var on: bool = s["still"] >= st["after"]
		var effects := {}
		if on:
			effects["ranged_damage"] = _attr(st["dmg"])
			if st.has("armor"):
				effects["armor"] = int(st["armor"])
		_set_boost(p, "brace", effects)
	if ev.has("afterburner"):
		# Afterburner III: the moment the gun overheats, it vents.
		var hot: bool = p.overheated
		if hot and not s["hot"] and alive and ev["afterburner"].has("vent"):
			_vent(p, ev["afterburner"])
		s["hot"] = hot
	if ev.has("bulwark"):
		var st: Dictionary = ev["bulwark"]
		if s["bulwark"] > 0 and _time - s["bulwark_at"] > st["secs"]:
			s["bulwark"] = 0
			_set_boost(p, "bulwark", {})
		if alive and s["bulwark"] >= st["max"] and st.has("thorns"):
			s["thorn"] -= delta
			if s["thorn"] <= 0.0:
				s["thorn"] = THORN_TICK
				_thorns(p, st["thorns"])
	for kind in s["timed"].keys():
		if _time >= s["timed"][kind]:
			s["timed"].erase(kind)
			_set_boost(p, kind, {})


## Laser Sight: while the player aims, a beam runs from the muzzle as far as
## the gun reaches, stopped by walls and by the first enemy on it (it's
## drawn in _draw). While it's on an enemy, or was within LASER_GRACE s, the
## player gets the stage's fire rate, speed and armor.
func _tick_laser(p: Node, s: Dictionary, st: Dictionary, aim: Vector2, alive: bool) -> void:
	s["laser"] = []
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
			s["laser_on"] = _time
		s["laser"] = [from, to, target != null]
	var effects := {}
	if alive and _time - s["laser_on"] <= LASER_GRACE:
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


# --- Attribute boosts --------------------------------------------------------------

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
	_st[p]["timed"][kind] = _time + secs
	_set_boost(p, kind, effects)


# --- Guns ---------------------------------------------------------------------

func _on_shot(shot: Node, player: Node) -> void:
	if not is_instance_valid(shot) or shot.get_script() == ModShot:
		return
	var ev := ClassMod.mechanics(player)
	var features := Guns.shot_features(player.gun)
	if ev.is_empty() and features.is_empty():
		return
	var s: Dictionary = _st[player]
	var frame := Engine.get_physics_frames()
	var first: bool = s["volley"] != frame
	if first:
		s["volley"] = frame
		s["shots"] += 1
		# A Bayonet / Stock Bash bonus goes on every pellet of this volley.
		s["volley_bonus"] = s["shot_bonus"]
		s["shot_bonus"] = 1.0
		s["slug"] = ev.has("choke") and ev["choke"].has("slug_every") \
			and s["shots"] % int(ev["choke"]["slug_every"]) == 0
	elif s["slug"]:
		# Choke III: the slug (this volley's first pellet) carries this one.
		_kill(shot)
		return
	var modded := _copy(shot, player, _tint_for(ev))
	modded.volley = s["shots"]
	modded.volley_size = player.shot_pellets
	_gun_features(modded, features)
	_apply(modded, player, ev, first)
	if ev.has("choke"):
		_choke(modded, player, ev["choke"], s["slug"])
	if s["volley_bonus"] > 1.0:
		modded.damage = roundi(modded.damage * s["volley_bonus"])
		modded.size = Vector2(modded.size.x, modded.size.y + 1.0)
	_kill(shot)
	shot.get_parent().add_child(modded)
	# "every" N: only every Nth volley is a burst (default every one).
	if first and ev.has("fan") and s["shots"] % int(ev["fan"].get("every", 1)) == 0:
		var st: Dictionary = ev["fan"]
		var extra := int(st["extra"])
		for k in extra:
			var timer := get_tree().create_timer(FAN_GAP * (k + 1), false, true)
			timer.timeout.connect(_fan_shot.bind(player, shot.direction, shot.damage, shot.lifetime,
				shot.speed, shot.size, shot.knockback, k == extra - 1 and st.has("home_last")))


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
	var state: Dictionary = _st[player]
	var st: Dictionary
	if ev.has("pierce"):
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
	if ev.has("tracer") and first and state["shots"] % int(ev["tracer"]["every"]) == 0:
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
	if ev.has("grenade") and first and state["shots"] % int(ev["grenade"]["every"]) == 0:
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
			and state["drum"] * ev["drum"]["per_sec"] >= ev["drum"]["max"]:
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


## A ModShot with `shot`'s flight (direction, damage, range, look).
func _copy(shot: Node, player: Node, tint: Color) -> Node:
	var s := ModShot.new()
	s.direction = shot.direction
	s.damage = shot.damage
	s.lifetime = shot.lifetime
	s.speed = shot.speed
	s.size = shot.size
	s.knockback = shot.knockback
	s.overkill = shot.overkill
	s.shooter = player
	s.trigger_pull = shot.trigger_pull
	s.fx = self
	s.tint = tint
	s.position = shot.global_position
	return s


## Removes a projectile before it ever moves.
func _kill(shot: Node) -> void:
	shot.set_physics_process(false)
	shot.remove_from_group("projectiles")
	shot.queue_free()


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


# --- Melee ----------------------------------------------------------------------

func _on_child(node: Node, player: Node) -> void:
	if node.get_script() != MeleeSwing:
		return
	var ev := ClassMod.mechanics(player)
	if ev.is_empty():
		return
	var s: Dictionary = _st[player]
	if ev.has("ratchet"):
		_ratchet_wind_down(s, ev["ratchet"])
	s["swing_at"] = _time
	s["swings"] += 1
	s["landed"] = false
	node.hit_enemy.connect(_on_melee_hit.bind(player, node))
	if ev.has("chain"):
		node.set_meta("chain_done", {})
	if s["next_double"]:
		s["next_double"] = false
		node.damage *= 2
	if ev.has("ratchet") and s["ratchet"] > 0:
		node.damage = roundi(node.damage * (1.0 + ev["ratchet"]["per"] * s["ratchet"]))
	if s["charged"] > 0:
		s["charged"] -= 1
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
		if st.has("quake_every") and s["swings"] % int(st["quake_every"]) == 0:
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
		var s: Dictionary = _st[player]
		s["bulwark"] = mini(s["bulwark"] + int(st["per"]), int(st["max"]))
		s["bulwark_at"] = _time
		_set_boost(player, "bulwark", {"armor": s["bulwark"]})
	if swing != null and ev.has("bayonet") and ev["bayonet"].has("next_shot"):
		_st[player]["shot_bonus"] = ev["bayonet"]["next_shot"]
	if swing != null and ev.has("shove"):
		var st: Dictionary = ev["shove"]
		if st.get("reload", false):
			player.shorten_fire_cooldown(INF)
		if st.has("next_shot"):
			_st[player]["shot_bonus"] = st["next_shot"]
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

func _on_melee_kill(enemy: Node, player: Node, ev: Dictionary) -> void:
	if ev.has("lunge"):
		var st: Dictionary = ev["lunge"]
		if st.has("kill_rate"):
			_timed(player, "bayonet", {"fire_rate": _attr(st["kill_rate"])}, st["kill_secs"])
		if st.get("kill_reset", false):
			player.reset_melee_cooldown()
	if ev.has("spin") and ev["spin"].has("kill_drop"):
		game._drop_resources(enemy.global_position, int(ev["spin"]["kill_drop"]))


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


## The first hit of one of `player`'s swings: Overclock takes time off the
## equipment's cooldown, and Ratchet winds up a step (at stage III, the
## step that reaches the top lets out a ring and drops it back).
func _swing_landed(player: Node, ev: Dictionary) -> void:
	var s: Dictionary = _st[player]
	s["landed"] = true
	if ev.has("overclock"):
		player.equipment_cooldown = maxf(player.equipment_cooldown - ev["overclock"]["per_swing"], 0.0)
	if not ev.has("ratchet"):
		return
	var st: Dictionary = ev["ratchet"]
	if s["ratchet"] >= int(st["max"]):
		return
	s["ratchet"] += 1
	if s["ratchet"] < int(st["max"]):
		return
	var at: Vector2 = player.global_position
	if st.has("ring"):
		_area(at, st["ring"], maxi(roundi(player.melee_damage * 0.7), 1), player, st["stun"], true)
		s["ratchet"] = int(st["reset"])
		Visuals.ring(game, at, st["ring"], TINTS["ratchet"])
	else:
		Visuals.ring(game, at, 14.0, TINTS["ratchet"])


## Ratchet, as a new swing starts: the last swing missed (it takes "miss"
## steps off), or there's been no swing for RATCHET_IDLE (all of them).
func _ratchet_wind_down(s: Dictionary, st: Dictionary) -> void:
	if _time - s["swing_at"] > RATCHET_IDLE:
		s["ratchet"] = 0
	elif not s["landed"]:
		s["ratchet"] = maxi(s["ratchet"] - int(st["miss"]), 0)


## `player` used their equipment (any piece: Player.equipment_used):
## Overclock III charges up their next swings.
func _on_equipment_used(_deployed: Node, player: Node) -> void:
	if not _st.has(player):
		return
	var st: Dictionary = ClassMod.mechanics(player).get("overclock", {})
	if st.has("charged"):
		_st[player]["charged"] = int(st["charged"])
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


# --- Blocks, kills, pickups ---------------------------------------------------------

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
	var s: Dictionary = _st[player]
	if _time - s["swing_at"] > st["window"]:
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
		s["next_double"] = true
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
	var s: Dictionary = _st[killer]
	if ev.has("salvage") and randf() < ev["salvage"]["chance"]:
		game._drop_resources(at, 1)
	if ev.has("recycler"):
		var st: Dictionary = ev["recycler"]
		s["kills"] += 1
		if s["kills"] % int(st["kills"]) == 0:
			killer.heal(HEAL_AMOUNT, killer)
			Visuals.ring(game, killer.global_position, 12.0, TINTS["recycler"])
			if st.has("guard"):
				killer.extend_invulnerability(st["guard"])
	if not shattered and ev.has("frost") and ev["frost"].has("shatter") \
			and enemy.has_method("is_frozen") and enemy.is_frozen():
		# Frost III: frozen solid by anything else (a Freeze Ray...), it
		# shatters when we kill it.
		_shatter(at, ev["frost"]["shatter"], killer)


## Salvage III: picking up resources speeds the gun up for a moment.
## Campaign: the tide swallowed `count` of our pickups (braid_tide.gd).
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


# --- What Class Mods leave behind ---------------------------------------------------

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
	d.fx = self
	enemy.add_child(d)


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


static func _near_segment(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= r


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
		fresh["shots"] = _st[player]["shots"]
		fresh["kills"] = _st[player]["kills"]
		fresh["swings"] = _st[player]["swings"]
		_st[player] = fresh


## Each aiming player's Laser Sight beam (brighter, with a dot, while it's
## on an enemy), and a ring round shielded players.
func _draw() -> void:
	for p in _st:
		if not is_instance_valid(p) or p.is_dead():
			continue
		var at := to_local(p.global_position)
		var s: Dictionary = _st[p]
		var beam: Array = s["laser"]
		if not beam.is_empty():
			var c: Color = TINTS["laser"]
			c.a = 0.85 if beam[2] else 0.35
			draw_line(to_local(beam[0]), to_local(beam[1]), c, 1.0)
			if beam[2]:
				draw_circle(to_local(beam[1]), 1.5, c)
		if _shields.has(p):
			draw_arc(at, 11.0, 0.0, TAU, 20, Color(TINTS["heal"], 0.8), 1.0)


## A marked enemy's reticle.
class Reticle extends Node2D:
	var _t := 0.0

	func _ready() -> void:
		z_index = 15

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r := 11.0 + sin(_t * 8.0)
		var c := Color(1.0, 0.35, 0.35, 0.9)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, c, 1.0)
		for k in 4:
			var d := Vector2.from_angle(k * PI / 2.0)
			draw_line(d * (r - 3.0), d * (r + 3.0), c, 1.0)


## Poison, fire or bleeding on an enemy (a child of it).
class Dot extends Node2D:
	const COLORS := {"toxin": Color(0.6, 1.0, 0.2, 0.8), "burn": Color(1.0, 0.5, 0.15, 0.9),
		"bleed": Color(0.85, 0.1, 0.15, 0.85)}
	var kind := "toxin"
	## Total damage a second: per_stack x stacks.
	var dps := 1.0
	var per_stack := 1.0
	var stacks := 1
	var max_stacks := 1
	var left := 3.0
	var spread := 0.0
	var heals := false
	var explode := 0.0
	var source: Node
	## What its damage counts as on the DAMAGE page (DamageStats).
	var credit_as := DamageStats.CLASS_MOD
	var fx: Node
	var _tick := 0.0
	var _owed := 0.0

	func _ready() -> void:
		var host := get_parent()
		if (spread > 0.0 or heals or explode > 0.0) and host.has_signal("died"):
			host.died.connect(_on_host_died, CONNECT_ONE_SHOT)

	func _physics_process(delta: float) -> void:
		left -= delta
		_owed += dps * delta
		_tick += delta
		if _tick >= 0.5 and _owed >= 1.0:
			_tick = 0.0
			var host := get_parent()
			var amount := floori(_owed)
			_owed -= amount
			if host.has_method("take_damage") and not host.is_dead():
				DamageStats.push(credit_as)
				host.take_damage(amount, source if is_instance_valid(source) else null)
				DamageStats.pop()
		queue_redraw()
		if left <= 0.0:
			queue_free()

	func _on_host_died(_killer: Node, at: Vector2) -> void:
		if not is_instance_valid(fx):
			return
		var src: Node = source if is_instance_valid(source) else null
		if spread > 0.0:
			DamageStats.push(credit_as)
			for e: Node2D in fx.get_tree().get_nodes_in_group("enemies"):
				if e != get_parent() and not e is BossBody and e.global_position.distance_to(at) <= spread:
					fx.poison(e, dps, maxf(left, 2.0), spread, src, heals, kind, explode)
			DamageStats.pop()
		if heals:
			fx.heal_nearest(at, src)
		if explode > 0.0:
			fx.call_deferred("_area", at, explode, maxi(roundi(dps * 3.0), 1), src)
			Visuals.blast(fx.game, at, explode)

	func _draw() -> void:
		# assets/class_mods/dot_<kind>-N.png over the host, upright, sized
		# to it (an elite or Brute gets bigger flames), each host on its own
		# beat. Fire burns brighter and bigger with more stacks.
		var t := Time.get_ticks_msec() / 1000.0 + float(get_instance_id() % 97) * 0.013
		var tex := ModArt.frame_at("dot_" + kind, t, 0.08)
		var host := get_parent()
		var he: float = host.half_extent() if host.has_method("half_extent") else 8.0
		var k := clampf(he / 8.0, 1.0, 2.5)
		if kind == "burn":
			k *= 1.0 + 0.04 * (stacks - 1)
		draw_set_transform(Vector2.ZERO, -global_rotation, Vector2.ONE / global_scale.abs().max(Vector2(0.01, 0.01)))
		if tex == null:
			draw_circle(Vector2.ZERO, 2.0, COLORS.get(kind, Color.WHITE))
			return
		var size := tex.get_size() * roundf(k * 2.0) / 2.0
		draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -size.y * 0.62), size), false)


## A spike trap left by a Nailer rivet.
class Spike extends Node2D:
	var left := 5.0
	var damage := 1
	## x speed for enemies on it (1 = no slow).
	var slow := 1.0
	var source: Node
	## Another game's trap, shown here (braid_link.gd): it hurts nothing
	## (its own game's does, through our enemies' mirrors there).
	var cosmetic := false
	var _tick := 0.0
	var _age := 0.0

	func _ready() -> void:
		z_index = -8
		add_to_group("deployables")

	func _physics_process(delta: float) -> void:
		left -= delta
		_age += delta
		if _age < 0.2 or left < 0.4:
			queue_redraw()
		_tick -= delta
		if _tick <= 0.0 and not cosmetic:
			_tick = SPIKE_TICK
			DamageStats.push(DamageStats.CLASS_MOD)
			for e: Node2D in get_tree().get_nodes_in_group("enemies"):
				if e is BossBody or not e.has_method("take_damage"):
					continue
				var reach: float = SPIKE_RADIUS + (e.half_extent() if e.has_method("half_extent") else 8.0)
				if e.global_position.distance_to(global_position) <= reach:
					e.take_damage(damage, source if is_instance_valid(source) else null)
					if slow < 1.0 and is_instance_valid(e) and not e.is_dead():
						e.apply_slow(slow, SPIKE_TICK + 0.1)
			DamageStats.pop()
		if left <= 0.0:
			queue_free()

	func _draw() -> void:
		# The nails pop up (frames 1-2) and rest (3); they sink away over
		# the last 0.4 s. A slowing trap (Nailer III) sits in a tar stain.
		var f := ModArt.frames("spike_trap")
		if f.is_empty():
			return
		var tex: Texture2D = f[0 if _age < 0.06 else (1 if _age < 0.12 else 2)]
		if left < 0.4:
			tex = f[0 if left < 0.15 else 1]
		if slow < 1.0:
			draw_circle(Vector2(0.5, 0.5), 9.0, Color(0.08, 0.06, 0.07, 0.35))
		draw_texture(tex, -tex.get_size() / 2.0)


## A Void vortex (Void III): drags enemies within `radius` into its middle
## until it's spent, then collapses (crush_damage within `crush` of its
## middle, through the effects node's _area: the mod's damage), drawn as
## the Gravity Well's swirl, small and fading.
class Vortex extends Node2D:
	const TEXTURE := preload("res://assets/weapons/equipment/gravity_well.png")
	## The middle, where the pull eases off (as the Gravity Well's CORE).
	const CORE := 10.0
	const SPIN := -3.0
	var radius := 56.0
	var left := 1.5
	var pull := 100.0
	var crush := 0.0
	var crush_damage := 0
	var source: Node
	## The effects node (its _area deals the collapse).
	var fx: Node
	## Another game's vortex, shown here (braid_link.gd): it pulls nothing.
	var cosmetic := false
	var _life := 1.5
	var _age := 0.0

	func _ready() -> void:
		z_index = -7
		_life = maxf(left, 0.01)

	func _physics_process(delta: float) -> void:
		left -= delta
		_age += delta
		queue_redraw()
		if left <= 0.0:
			if not cosmetic:
				_collapse()
			queue_free()
			return
		if cosmetic:
			return
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if e is BossBody or not e.has_method("apply_pull"):
				continue
			var to_me := global_position - e.global_position
			var dist := to_me.length()
			if dist > radius or dist < 1.0:
				continue
			e.apply_pull(to_me / dist * pull * minf(dist / CORE, 1.0))

	## Void III's end: what it dragged in takes the pop's damage again.
	func _collapse() -> void:
		if crush <= 0.0 or crush_damage <= 0 or not is_instance_valid(fx) \
				or not is_instance_valid(source):
			return
		fx._area(global_position, crush, crush_damage, source)
		Visuals.ring(get_parent(), global_position, crush, TINTS["void"])
		ModArt.play(get_parent(), "arcane_pop", global_position, 0.05)

	func _draw() -> void:
		# Grows in fast, fades over the last third.
		var k := minf(_age / 0.15, 1.0)
		var a := clampf(left / (_life / 3.0), 0.0, 1.0) * 0.8
		var s := radius * 2.0 * k / TEXTURE.get_width()
		draw_set_transform(Vector2.ZERO, _age * SPIN, Vector2(s, s))
		draw_texture(TEXTURE, -TEXTURE.get_size() / 2.0, Color(1, 1, 1, a))


## A burning line (Rail III): hurts enemies on it every TICK.
class Hazard extends Node2D:
	const TICK := 0.4
	## The far end, relative to the start.
	var to := Vector2.ZERO
	var radius := 6.0
	var left := 3.0
	var damage := 1
	var source: Node
	var color := Color.WHITE
	## Another game's line, shown here (braid_link.gd): it hurts nothing.
	var cosmetic := false
	var _life := 3.0
	var _tick := 0.0

	func _ready() -> void:
		z_index = -7
		_life = left

	func _physics_process(delta: float) -> void:
		left -= delta
		_tick -= delta
		if _tick <= 0.0 and not cosmetic:
			_tick = TICK
			var a := global_position
			var b := global_position + to
			DamageStats.push(DamageStats.CLASS_MOD)
			for e: Node2D in get_tree().get_nodes_in_group("enemies"):
				if e is BossBody or not e.has_method("take_damage"):
					continue
				var reach: float = radius + (e.half_extent() if e.has_method("half_extent") else 8.0)
				if Geometry2D.get_closest_point_to_segment(e.global_position, a, b).distance_to(e.global_position) <= reach:
					e.take_damage(damage, source if is_instance_valid(source) else null)
			DamageStats.pop()
		queue_redraw()
		if left <= 0.0:
			queue_free()

	func _draw() -> void:
		var fade := clampf(left / _life, 0.0, 1.0)
		var c := Color(color, 0.45 * fade + 0.1)
		# A burning line (Rail III): the ember ribbon tiled along it, and
		# small flames stood upright along it, dying down as it burns out.
		var t := Time.get_ticks_msec() / 1000.0
		var strip := ModArt.frame_at("burn_strip", t, 0.09)
		if strip == null:
			draw_line(Vector2.ZERO, to, c, radius * 2.0)
			return
		var length := to.length()
		var w := strip.get_width()
		var h := strip.get_height()
		var tint := Color(1, 1, 1, minf(1.0, fade * 2.5))
		draw_set_transform(Vector2.ZERO, to.angle(), Vector2.ONE)
		var x := 0.0
		while x < length:
			var seg := minf(w, length - x)
			draw_texture_rect_region(strip, Rect2(x, -h / 2.0, seg, h), Rect2(0, 0, seg, h), tint)
			x += w
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var flames := ModArt.frames("burn_flame")
		if flames.is_empty():
			return
		var dir := to / maxf(length, 0.001)
		var step := 9.0
		var n := int(length / step)
		# Flames go out from the ends first, the middle last.
		for i in n + 1:
			var along := float(i) / maxf(n, 1)
			var keep := 1.0 - absf(along - 0.5) * 2.0
			if fade < 0.35 * (1.0 - keep):
				continue
			var tex: Texture2D = flames[(int(t / 0.08) + i * 3) % flames.size()]
			var s := clampf(fade * 1.6, 0.35, 1.0) * (0.8 + 0.2 * float((i * 7) % 3) / 2.0)
			var size := tex.get_size() * s
			var at := dir * (along * length)
			draw_texture_rect(tex, Rect2(at + Vector2(-size.x / 2.0, 1.0 - size.y), size), false, tint)
