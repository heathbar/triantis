class_name Enemy
extends CharacterBody2D
## Base for every enemy type (scripts/enemyai/): walks at its target (a lure,
## an objective after it, or the nearest player), takes damage and knockback,
## and dies with `died`. Enemy scenes set the stats below; types override
## _desired_velocity, _after_move, _on_death and the squads-game mirror hooks.

## Emitted once when this enemy's health reaches 0 (just before it's removed).
## `killer` is the player whose shot finished it off (null if unknown), and
## `at` is where the enemy was when it died.
signal died(killer: Node, at: Vector2)
## A hit by `source` (a player, or null if unknown) just hurt it: before
## `died`, if it was the last one, and inside the hit, as that is.
signal hurt(source: Node)

const STOP_DISTANCE = 9.0
## How fast a shove dies away (per second). A knockback of N pixels starts at
## N * KNOCKBACK_DECAY px/s and slows exponentially, so it covers ~N pixels.
const KNOCKBACK_DECAY := 12.0
const ELITE_COLOR := Color(0.55, 0.0, 0.2)
## Half hearts an elite's hits always take, at least (a full heart): its
## contact_damage here, and its subclass's bullets, spray or blast.
const ELITE_DAMAGE := 2
const EliteCrown := preload("res://scripts/enemyai/elite_crown.gd")
const SleepMoon := preload("res://scripts/enemyai/sleep_moon.gd")
const IceBlock := preload("res://scripts/enemyai/ice_block.gd")
const InvisibilityCloak := preload("res://scripts/equipment/invisibility_cloak.gd")
## Tint while slowed (see apply_slow). Frozen solid (slowed to 0, the Freeze
## Ray) it isn't tinted: it sits in an ice cube (ice_block.gd) instead.
const SLOW_TINT := Color(0.55, 0.8, 1.0)
## Stuck checks (Braid, see _track_stuck): every STUCK_SAMPLE seconds, it's
## stuck if it moved less than STUCK_PROGRESS of the way it meant to walk; it
## then steers carefully for UNSTICK_TIME seconds. Not when it's within
## STUCK_NEAR of what it's after (pressing on a player is the point).
const STUCK_SAMPLE := 0.25
const STUCK_PROGRESS := 0.3
const UNSTICK_TIME := 1.5
const STUCK_NEAR := 40.0
const STUCK_COUNT_MAX := 20
const NO_REMOTE_KILLER := Vector2i(-1, -1)
const OUR_SQUAD := -1
const NetFollow := preload("res://scripts/net/net_follow.gd")
## net_status() bits: what slows it shows (a mirror shows its owner's).
const STATUS_SLOWED := 1
const STATUS_FROZEN := 2
const STATUS_ASLEEP := 4
## Mirror: a slow or sleep that's still running is passed on to its owner
## again only once it would last this much longer (seconds), or when it's
## stronger. (The Freeze Ray reapplies itself every frame.)
const FORWARD_EVERY := 0.15
## Mirror: seconds after one of our hits in which its owner's reports can't
## raise its health back (a report sent before our hit got there). About a
## round trip online, with room to spare.
const MIRROR_HOLD := 0.6
## Hit flash: like the player's (character_body.gd FLASH_COLOR, FLASH_HOLD,
## FLASH_FADE; player_sprite.gd FLASH_STRENGTH), when a hit doesn't kill it.
const HIT_FLASH_SHADER := preload("res://scripts/enemyai/hit_flash.gdshader")
const HIT_FLASH_COLOR := Color(1, 0, 0)
const HIT_FLASH_HOLD := 0.1
const HIT_FLASH_FADE := 0.2
const HIT_FLASH_STRENGTH := 0.8

## How enemies keep out of each other's way (see `crowding`).
## SOFT (the game's): the physics lets them through each other, and instead
## every pair that overlaps is eased apart once a physics frame
## (_ease_crowd_apart). In a big wave that costs far less than SOLID, where
## they bump into each other in the physics, and crowds flow through doors
## instead of jamming. OFF: they pass through each other and pile up.
## Players, walls, fences, solid structures, boss bodies and nests stop them
## whichever it is.
enum Crowding { SOLID, SOFT, OFF }
## SOFT: the pull (pixels per second) easing two enemies apart when they're
## right on top of each other, falling to 0 as they come apart. Pressing
## crowds settle about a tenth overlapped; stronger squeezes them less.
const CROWD_PUSH := 240.0
## SOFT: neighbours are found on a grid of cells this size: at least the
## widest two enemies' half sizes added together (brutes are 39 x 35).
const CROWD_CELL := 40.0
## Grid keys are cell x * CROWD_KEY_X + cell y. Each cell is checked against
## itself and the four cells after it, so each pair of cells comes up once.
const CROWD_KEY_X := 65536
const CROWD_NEIGHBOURS := [0, CROWD_KEY_X, 1 - CROWD_KEY_X, 1, CROWD_KEY_X + 1]

## Per-type stats. A new enemy type can be a scene that overrides these.
@export var max_health := 10
@export var speed := 30.0
@export var points_value := 10
## Resource pickups dropped when it dies.
@export var resource_drops := 1
## Chance it drops them at all (rolled once, when it spawns).
@export_range(0.0, 1.0, 0.05) var drop_chance := 1.0
## Knockback is divided by this (elites are heavier: see make_elite).
@export var mass := 1.0
## Half hearts a player loses when this touches them (1 = half a heart).
@export var contact_damage := 1
## Its colour as an elite (see make_elite).
@export var elite_color := ELITE_COLOR

var health := 0
## The health multiplier it was spawned with (apply_modifiers), for types
## whose damage to other enemies should keep up with the wave.
var health_scale := 1.0
## Elites are tougher, bigger, darker versions (see make_elite).
var is_elite := false

# --- Squads game (see scripts/net/squad_link.gd) ---
## The area (our squad's map) this enemy must stay inside. Empty = no limit.
var move_bounds := Rect2()
## Identifies this enemy to the other squads' games.
var net_id := -1
## Which enemy scene (and whether elite), for other squads to mirror it.
var net_kind := 0
## Who landed the final blow, when it was another squad's player:
## Vector2i(squad, player slot). Check it when `died` fires (killer is null).
var remote_killer := NO_REMOTE_KILLER
## Damage taken by Vector2i(squad, slot) of whoever dealt it. Slots rather than
## nodes, because lane-mates' players only exist in their own games.
var _damage_from := {}
## True for a mirror: a copy of another squad's enemy that's near our map.
## It doesn't move on its own (mirror_report does that) and hits on it go to
## forward_hit (amount, source, knockback) instead of being applied here. Set before it
## enters the tree.
var is_mirror := false
var forward_hit := Callable()
## Mirror: slows and sleeps put on it go here (kind "slow" or "sleep", mult,
## seconds) for its owner's game to apply as well; it shows them at once
## itself, and then for as long as its owner's reports (mirror_status) say.
var forward_status := Callable()
## Mirror only: called with a shove (Vector2, as apply_knockback takes) one of
## our players gave it outside a hit (a Class Mod's pull or throw), for its
## owner to apply. Set before it enters the tree.
var forward_shove := Callable()
## Mirror: its owner's net_status().
var _mirror_status := 0
## Mirror: kind -> [mult, _status_clock it runs to], as last passed on.
var _forwarded := {}
var _status_clock := 0.0
## Mirror: the damage its owner's copy still needs to die (their
## damage_to_kill(), less the hits we've sent since), or -1 before the first
## report. At 0 we take it for dead: it leaves "enemies" so shots (overkill
## ones especially) fly on past it while the news of its death is on its way.
var _mirror_needed := -1
## Mirror: seconds left in which reports may lower _mirror_needed but not
## raise it (ones sent before our hits reached the owner).
var _mirror_hold := 0.0
var _follow: NetFollow
## Velocity from being shoved by hits; decays each physics frame.
var _knockback_velocity := Vector2.ZERO
## x speed now (0 while frozen or asleep): subclasses scale their own
## movement and attack timers by it. Set by _refresh_slow.
var _slow_mult := 1.0
## Freeze Ray (scripts/equipment/freeze_ray.gd) and other slows: x speed
## while slowed, and seconds the slow has left.
var _chill_mult := 1.0
var _slow_left := 0.0
## Anesthesia (apply_sleep): seconds it stays asleep, and the moon over it.
var _sleep_left := 0.0
var _moon: Node2D
## The ice cube it sits in while frozen (ice_block.gd), else null.
var _ice: Node2D
## Gravity Well (scripts/equipment/gravity_well.gd): velocity it adds this
## physics frame (see apply_pull).
var _pull := Vector2.ZERO
## See base_color.
var _base_color := Color.WHITE
## Its own walking velocity this physics frame (before knockback and pulls),
## so sprites face where it's going rather than where a hit shoved it.
var walk_velocity := Vector2.ZERO
## Mirrors: x last time facing_x() was asked (see there).
var _facing_last_x := NAN
## Objective waves: a 0..1 roll fixed for this enemy's life, which objectives
## use to split enemies between their targets (scripts/objectives/).
var objective_roll := randf()
## Braid mode (scripts/braid/braid_game.gd): which way to walk to reach a
## target around walls, as func(enemy, target: Node2D) -> Vector2 (a unit
## vector). Unset (the arena game): straight at it.
var steering := Callable()
## Braid mode: called after every move as func(enemy, from: Vector2) (`from`
## = where it was before the move), to undo a move that shoved it through a
## wall or out of the level. Unset (the arena game): nothing.
var confine := Callable()
## Siege mode (scripts/siege/siege_targeting.gd): picks what to go after
## (the crystal, a defense, a player) as func(enemy) -> Node2D, after decoys.
## Unset: objectives, then the nearest player.
var target_picker := Callable()
## Braid mode (only while `steering` is set): seconds left of steering more
## carefully round walls, set whenever it's found to be stuck (pushing on but
## hardly moving: see _track_stuck), and how many times in a row that's been.
var unstick_left := 0.0
var stuck_count := 0
## The steering's notes while it's unsticking: where it's heading, and the
## physics frame it picked that.
var unstick_waypoint := Vector2.INF
var unstick_planned := -1000
var _stuck_from := Vector2.INF
var _stuck_clock := 0.0
var _stuck_want := 0.0
## Damage it takes is multiplied by this (Class Mod marks and shred,
## scripts/class_mods/class_mod_fx.gd _refresh_taken).
var damage_taken_multiplier := 1.0
## Whose marks and shred those are, {player: weight}: the extra they make it
## take goes to them on the DAMAGE page (DamageStats.credit_bonus). Empty
## for another squad's mark: nobody here gets its extra.
var damage_taken_by := {}
## Where it last saw the player it was after, while that player is out of
## sight (an Invisibility Cloak: scripts/equipment/invisibility_cloak.gd):
## it walks there and then waits. INF: nowhere. _lost_marker is a top-level
## child at that spot, for `steering` (which wants a Node2D).
var _last_seen := Vector2.INF
## It can't see anyone to go after and is searching where it last saw
## someone (an Invisibility Cloak went on): the Peekaboo challenge.
var lost_track := false
var _lost_marker: Node2D
## The hit flash material (made on the first hit) and its fade.
var _flash_material: ShaderMaterial
var _flash_tween: Tween
## The CollisionShape2D child, looked up once (see _collision_shape).
var _shape_node: CollisionShape2D
var _shape_looked_up := false

## The player whose melee attack is landing right now, or null: set around
## melee damage (a swing, and Class Mod melee rings, counters, blades and
## throws) and put back after, so it nests. A bomber it kills spares them
## (Bomber._explode).
static var melee_striker: Node = null

## Every enemy looks for its targets each physics frame. The groups it reads
## are fetched once per physics frame for all of them (see _group).
const FrameGroups := preload("res://scripts/frame_groups.gd")
## Our players and other squads' players on our map ("players", then
## "remote_players"), as one list per physics frame (see _chase_targets).
static var _chase_frame := -1
static var _chase_list: Array = []
## Every enemy's crowding (set it with set_crowding). SOFT unless changed
## for testing with F3 while the HUD's debug menu is open
## (scripts/ui/health_hud.gd); back to SOFT when the game restarts.
static var crowding := Crowding.SOFT
## The physics frame the crowd was last eased apart (see _ease_crowd_apart).
static var _crowd_frame := -1


func _ready() -> void:
	# Top-down: no floors. In the default (platformer) mode an enemy pushed
	# from below thinks it's standing on that player and rides along with them.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	add_to_group("enemies")
	var rect := get_node_or_null("ColorRect") as ColorRect
	if rect:
		_base_color = rect.color  # (already the elite colour, for an elite)
	# A soft shadow at its feet in a photo-real act (its art has none). Every
	# enemy's _ready sets its look before calling this, so the shadow fits it.
	# (Preloaded inline: the subclasses have their own ActTheme constant.)
	preload("res://scripts/act_theme.gd").add_contact_shadow(self)
	if is_mirror:
		collision_mask = 0  # Moved by its owner's updates, never by physics.
	else:
		collision_mask |= PhysicsLayers.BARRICADES | PhysicsLayers.ENEMY_SOLIDS
		apply_crowding()
		if randf() >= drop_chance:
			resource_drops = 0


## Sets `crowding` for every enemy, including those already out.
static func set_crowding(mode: Crowding, tree: SceneTree) -> void:
	crowding = mode
	for enemy in tree.get_nodes_in_group(&"enemies"):
		if enemy is Enemy:
			enemy.apply_crowding()


## Bumps into other enemies in the physics only while crowding is SOLID.
func apply_crowding() -> void:
	if is_mirror:
		return
	if crowding == Crowding.SOLID:
		collision_mask |= PhysicsLayers.ENEMIES
	else:
		collision_mask &= ~PhysicsLayers.ENEMIES


## Called by game.gd before the enemy enters the tree, to scale it for the
## current wave.
func apply_modifiers(health_multiplier: float, speed_multiplier: float) -> void:
	max_health = maxi(roundi(max_health * health_multiplier), 1)
	health_scale = health_multiplier
	speed *= speed_multiplier


## Called by game.gd (after apply_modifiers, before entering the tree) to turn
## this enemy into a bigger, tougher, more rewarding elite: a full heart a
## hit (ELITE_DAMAGE), and a crown over its head (elite_crown.gd).
func make_elite(scaling: PlayerScaling) -> void:
	is_elite = true
	# (Lighter in an act whose art would turn black under it. Before the
	# subclasses use it: they tint their sprites after this.)
	elite_color = preload("res://scripts/act_theme.gd").elite_tint(elite_color)
	if contact_damage > 0:  # (some only hurt with their attack: see subclasses)
		contact_damage = maxi(contact_damage, ELITE_DAMAGE)
	add_child(EliteCrown.new())
	max_health = maxi(roundi(max_health * scaling.elite_health_multiplier), 1)
	speed *= scaling.elite_speed_multiplier
	points_value *= scaling.elite_reward_multiplier
	resource_drops *= scaling.elite_reward_multiplier
	scale *= scaling.elite_size_multiplier
	mass *= scaling.elite_size_multiplier
	var rect := get_node_or_null("ColorRect") as ColorRect
	if rect:
		rect.color = elite_color


## Its normal colour (as an elite too), for types that flash or change colour.
func base_color() -> Color:
	return _base_color


func is_dead() -> bool:
	return health <= 0


## `knockback` shoves the enemy: its direction, and its length in pixels
## (before mass).
func take_damage(amount: int, source: Node = null, knockback := Vector2.ZERO) -> void:
	if is_mirror:
		# Credit what the hit is worth here; the owner's copy gets no source.
		_credit_damage(source, amount if _mirror_needed < 0 else mini(amount, _mirror_needed))
		forward_hit.call(amount, source, knockback)
		flash_hit()  # (its owner's copy decides if it dies; if so it vanishes)
		if _mirror_needed > 0:
			_mirror_needed = maxi(_mirror_needed - amount, 0)
			_mirror_hold = MIRROR_HOLD
			if _mirror_needed == 0:
				remove_from_group("enemies")
		return
	if is_dead():
		return
	apply_knockback(knockback)
	var base := amount
	if damage_taken_multiplier != 1.0:
		amount = maxi(roundi(amount * damage_taken_multiplier), 1)
	# The hit's own damage goes to its dealer; what a mark or shred added
	# on top, to whose Class Mod that is.
	var dealt := mini(amount, health)
	var extra := clampi(dealt - base, 0, dealt)
	_credit_damage(source, dealt - extra)
	var dealer := _dealer(source)
	_count_damage(dealer, dealt - extra)
	if extra > 0:
		DamageStats.credit_bonus(damage_taken_by, extra)
		var bonus := DamageStats.split_bonus(damage_taken_by, extra)
		for player: Node in bonus:
			_count_damage(_dealer(player), bonus[player])
		if bonus.is_empty():
			_count_damage(dealer, extra)
	health = maxi(health - amount, 0)
	hurt.emit(source)
	if is_dead():
		_die(source)
	else:
		flash_hit()


## Counts `amount` toward `source`'s damage if a player dealt it (overkill
## left out), as whatever is dealing it (DamageStats).
static func _credit_damage(source: Node, amount: int) -> void:
	DamageStats.credit(source, amount)


func _dealer(source: Node) -> Vector2i:
	if is_instance_valid(source) and source is Player:
		return Vector2i(OUR_SQUAD, source.player_index)
	return remote_killer


func _count_damage(dealer: Vector2i, amount: float) -> void:
	_damage_from[dealer] = float(_damage_from.get(dealer, 0.0)) + amount


## Damage no player dealt stays in the total, so tapping an enemy that a boss
## then crushes isn't worth all of its points.
func point_shares() -> Dictionary:
	var total := 0.0
	for dealer: Vector2i in _damage_from:
		total += _damage_from[dealer]
	var shares := {}
	if total <= 0.0 or points_value <= 0:
		return shares
	for dealer: Vector2i in _damage_from:
		if dealer.y >= 0 and _damage_from[dealer] > 0.0:
			shares[dealer] = points_value * float(_damage_from[dealer]) / total
	return shares


## Washes its sprites red for a moment, then fades back (as a hurt player
## does). The flash is a shader on each of _flash_targets(), so it stacks with the slow tint (modulate) and elite or
## wind-up colours (self_modulate). Children that have their own material
## are left alone.
func flash_hit() -> void:
	if not is_inside_tree():
		return
	if _flash_material == null:
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = HIT_FLASH_SHADER
		_flash_material.set_shader_parameter("flash_color", HIT_FLASH_COLOR)
	# Checked every hit: some types add sprites after spawning.
	for item in _flash_targets():
		if item.material == null:
			item.material = _flash_material
	if _flash_tween:
		_flash_tween.kill()
	_set_flash(HIT_FLASH_STRENGTH)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(HIT_FLASH_HOLD)
	_flash_tween.tween_method(_set_flash, HIT_FLASH_STRENGTH, 0.0, HIT_FLASH_FADE)


func _set_flash(amount: float) -> void:
	_flash_material.set_shader_parameter("flash_amount", amount)


## What flash_hit washes red: its Sprite2D / AnimatedSprite2D / ColorRect
## children. Types that keep their body art elsewhere override this.
func _flash_targets() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D or child is ColorRect:
			out.append(child)
	return out


## Removes it, announcing `died` (killer = `source`). Subclasses hook in
## through _on_death.
func _die(source: Node) -> void:
	health = 0
	# Leave the group right away so players stop taking contact damage
	# from it this frame, then disappear.
	remove_from_group("enemies")
	_on_death(source)
	died.emit(source, global_position)
	queue_free()


## Called once as it dies, before `died` is emitted (owner's copy only).
func _on_death(_killer: Node) -> void:
	pass


## Mirror: its owner says it died at `at` (our coordinates). Types with a
## death effect players nearby should feel (e.g. the bomber's blast) play it
## here for our side of the strip.
func mirror_died(_at: Vector2) -> void:
	pass


## Squads game: a small number (0-255) describing what it's doing right now,
## sent along with its position so mirrors can show it (e.g. a charger
## winding up). 0 = nothing special.
func net_state() -> int:
	return 0


## Mirror: the owner's net_state() for it.
func mirror_state(_state: int) -> void:
	pass


## The damage (before damage_taken_multiplier) that would kill it now; 0 once
## dead. A mirror goes by its owner's reports (see _mirror_needed; -1 if it
## hasn't had one).
func damage_to_kill() -> int:
	if is_mirror:
		return _mirror_needed
	if is_dead():
		return 0
	return ceili(health / maxf(damage_taken_multiplier, 0.01))


## Mirror: its owner's damage_to_kill() for it.
func mirror_health(needed: int) -> void:
	if _mirror_hold > 0.0 and _mirror_needed >= 0:
		needed = mini(needed, _mirror_needed)
	_mirror_needed = needed
	# We took it for dead but it isn't (a hit was weaker there than we thought).
	if needed > 0 and _mirror_hold <= 0.0 and not is_in_group("enemies") \
			and not is_queued_for_deletion():
		add_to_group("enemies")


## Squads game: a hit from another squad's player, sent by their game.
func take_remote_damage(amount: int, squad: int, slot: int,
		knockback := Vector2.ZERO) -> void:
	remote_killer = Vector2i(squad, slot)
	take_damage(amount, null, knockback)
	if not is_dead():
		remote_killer = NO_REMOTE_KILLER


## Shoves the enemy `knockback.length()` pixels (divided by mass) along it.
func apply_knockback(knockback: Vector2) -> void:
	if knockback == Vector2.ZERO:
		return
	if is_mirror:
		# Its owner moves it: a shove outside a hit goes there (a hit's
		# knockback already went with the hit: take_damage).
		if forward_shove.is_valid():
			forward_shove.call(knockback)
		return
	_knockback_velocity += knockback / maxf(mass, 0.01) * KNOCKBACK_DECAY


## Slows the enemy to `mult` x its speed for `seconds` (the strongest slow
## wins while several overlap). A mirror passes it on to its owner (who
## moves it) and shows it meanwhile.
func apply_slow(mult: float, seconds: float) -> void:
	if is_dead():
		return
	if is_mirror:
		_forward("slow", mult, seconds)
	_chill_mult = mult if _slow_left <= 0.0 else minf(_chill_mult, mult)
	_slow_left = maxf(_slow_left, seconds)
	_refresh_slow()


## Puts the enemy to sleep for `seconds` (Anesthesia, the Medic's melee Class
## Mod): like being frozen, it can't move or attack, but it keeps its colour
## and a moon (sleep_moon.gd) floats over its head instead. Hits don't wake
## it. A mirror passes it on, as it does slows.
func apply_sleep(seconds: float) -> void:
	if is_dead():
		return
	if is_mirror:
		_forward("sleep", 0.0, seconds)
	_sleep_left = maxf(_sleep_left, seconds)
	_refresh_slow()


## Mirror: passes a slow or sleep on to its owner, unless what was last
## passed on already covers it (see FORWARD_EVERY).
func _forward(kind: String, mult: float, seconds: float) -> void:
	if not forward_status.is_valid():
		return
	var until := _status_clock + seconds
	var last: Array = _forwarded.get(kind, [])
	if not last.is_empty() and _status_clock < float(last[1]):
		if mult >= float(last[0]) and until < float(last[1]) + FORWARD_EVERY:
			return
		mult = minf(mult, float(last[0]))
		until = maxf(until, float(last[1]))
	_forwarded[kind] = [mult, until]
	forward_status.call(kind, mult, seconds)


## Squads game: which slows it's under (STATUS_* bits), for its mirrors.
func net_status() -> int:
	var status := 0
	if _slow_left > 0.0:
		status |= STATUS_FROZEN if _chill_mult <= 0.0 else STATUS_SLOWED
	if _sleep_left > 0.0:
		status |= STATUS_ASLEEP
	return status


## Mirror: its owner's net_status() for it.
func mirror_status(status: int) -> void:
	if status != _mirror_status:
		_mirror_status = status
		_refresh_slow()


## True while it's frozen solid (slowed to 0: the Freeze Ray). Frozen, it
## doesn't hurt players who touch it (character_body.gd _touching_enemy), and
## its animations hold still (anim_delta).
func is_frozen() -> bool:
	return (_slow_left > 0.0 and _chill_mult <= 0.0) or _mirror_status & STATUS_FROZEN != 0


## True while Anesthesia has it asleep.
func is_asleep() -> bool:
	return _sleep_left > 0.0 or _mirror_status & STATUS_ASLEEP != 0


## How far its animations move on this frame: `delta`, or nothing while
## it's frozen (they carry on where they stopped once it thaws).
func anim_delta(delta: float) -> float:
	return 0.0 if is_frozen() else delta


## Works out _slow_mult and the look from the slow and the sleep: asleep
## stops it whatever the slow; slowed it's tinted blue, frozen it's in ice,
## asleep a moon floats over it. A mirror shows its owner's (mirror_status)
## as well as its own.
func _refresh_slow() -> void:
	var frozen := is_frozen()
	var asleep := is_asleep()
	var chilled := _slow_left > 0.0 or _mirror_status & STATUS_SLOWED != 0
	_slow_mult = 0.0 if asleep or frozen else (_chill_mult if _slow_left > 0.0 else 1.0)
	_set_tint(SLOW_TINT if chilled and not frozen else Color.WHITE)
	if frozen and _ice == null:
		_ice = IceBlock.new()
		add_child(_ice)
	elif not frozen and _ice != null:
		_ice.queue_free()
		_ice = null
	if asleep and _moon == null:
		_moon = SleepMoon.new()
		add_child(_moon)
	elif not asleep and _moon != null:
		_moon.queue_free()
		_moon = null


## Sets the slow/freeze tint, keeping the current alpha (Braid fades enemies).
func _set_tint(tint: Color) -> void:
	modulate = Color(tint, modulate.a)


## Drags the enemy along `pull` (pixels per second) for the next physics
## frame, on top of its own movement. Call every frame to keep pulling.
## Mirrors ignore it: their owner moves them.
func apply_pull(pull: Vector2) -> void:
	if not is_mirror:
		_pull += pull


func _update_slow(delta: float) -> void:
	if _slow_left <= 0.0 and _sleep_left <= 0.0:
		return
	var changed := false
	if _slow_left > 0.0:
		_slow_left -= delta
		changed = _slow_left <= 0.0
	if _sleep_left > 0.0:
		_sleep_left -= delta
		changed = changed or _sleep_left <= 0.0
	if changed:
		_refresh_slow()


## Mirror: its owner says it's now at `pos` (in our coordinates).
func mirror_report(pos: Vector2) -> void:
	if _follow == null:
		_follow = NetFollow.new()
	if _follow.report(pos):
		position = pos


func _physics_process(delta: float) -> void:
	if is_mirror:
		_mirror_hold = maxf(_mirror_hold - delta, 0.0)
		_status_clock += delta
		_update_slow(delta)  # (the slows we put on it, shown till its owner's word comes)
		if _follow:
			global_position = _follow.step(global_position, delta)
		return

	if crowding == Crowding.SOFT:
		_ease_crowd_apart()
	_update_slow(delta)
	var target := _pick_target()
	walk_velocity = _desired_velocity(target, delta)
	lost_track = target == null and _last_seen != Vector2.INF
	if target != null:
		var is_player := target.is_in_group(&"players") or target.is_in_group(&"remote_players")
		_last_seen = target.global_position if is_player else Vector2.INF
	elif _last_seen != Vector2.INF and walk_velocity == Vector2.ZERO:
		target = _lost_target()
		walk_velocity = _walk_to(target)
	velocity = walk_velocity

	velocity += _knockback_velocity + _pull
	_pull = Vector2.ZERO
	_knockback_velocity *= exp(-KNOCKBACK_DECAY * delta)
	if _knockback_velocity.length_squared() < 1.0:
		_knockback_velocity = Vector2.ZERO

	var from := global_position
	move_and_slide()
	_stay_in_bounds()
	if confine.is_valid():
		confine.call(self, from)
	if steering.is_valid():
		_track_stuck(target, delta)
	_after_move(delta)


## SOFT crowding: the first enemy to move each physics frame (before any has
## moved) pulls every overlapping pair of enemies apart with apply_pull, so
## walls and the like still stop them. The pull grows with the overlap and
## the lighter of the two gets more of it. Other squads' enemies on our map
## (mirrors) push ours aside but aren't moved.
func _ease_crowd_apart() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _crowd_frame:
		return
	_crowd_frame = frame
	var crowd: Array[Enemy] = []
	var pos := PackedVector2Array()
	var size := PackedFloat32Array()
	var give := PackedFloat32Array()  # 1 / mass, 0 for a mirror
	var grid := {}
	for node in _group(&"enemies"):
		if not is_instance_valid(node) or not node is Enemy:
			continue  # (bosses and nests: the physics keeps enemies out of them)
		var enemy: Enemy = node
		var i := crowd.size()
		crowd.append(enemy)
		var at := enemy.global_position
		pos.append(at)
		size.append(enemy.half_extent())
		give.append(0.0 if enemy.is_mirror else 1.0 / maxf(enemy.mass, 0.01))
		var key := floori(at.x / CROWD_CELL) * CROWD_KEY_X + floori(at.y / CROWD_CELL)
		var cell: Variant = grid.get(key)
		if cell == null:
			grid[key] = [i]
		else:
			cell.append(i)
	var push := PackedVector2Array()
	push.resize(crowd.size())
	for key: int in grid:
		var cell: Array = grid[key]
		for side in CROWD_NEIGHBOURS.size():
			var others: Variant = cell if side == 0 else grid.get(key + CROWD_NEIGHBOURS[side])
			if others == null:
				continue
			for a in cell.size():
				var i: int = cell[a]
				var at := pos[i]
				# (Within its own cell, only the ones after it: each pair once.)
				for b in range(a + 1 if side == 0 else 0, others.size()):
					var j: int = others[b]
					var apart := pos[j] - at
					var touch := size[i] + size[j]
					var d2 := apart.length_squared()
					var share := give[i] + give[j]
					if d2 >= touch * touch or share == 0.0:
						continue
					var dist := sqrt(d2)
					# Right on top of each other: any way apart will do, as long
					# as it isn't the same way for every pair.
					var away := apart / dist if dist > 0.01 else Vector2.from_angle(i * 2.39996)
					var amount := (touch - dist) / touch * 2.0 / share
					push[i] -= away * (amount * give[i])
					push[j] += away * (amount * give[j])
	for i in crowd.size():
		if push[i] != Vector2.ZERO:
			crowd[i].apply_pull(push[i] * CROWD_PUSH)


## See unstick_left.
func _track_stuck(target: Node2D, delta: float) -> void:
	unstick_left = maxf(unstick_left - delta, 0.0)
	if _stuck_from == Vector2.INF:
		_stuck_from = global_position
	_stuck_want += walk_velocity.length() * delta
	_stuck_clock += delta
	if _stuck_clock < STUCK_SAMPLE:
		return
	var near := target != null \
		and global_position.distance_squared_to(target.global_position) < STUCK_NEAR * STUCK_NEAR
	if not near and _stuck_want > 2.0 \
			and global_position.distance_to(_stuck_from) < _stuck_want * STUCK_PROGRESS:
		unstick_left = UNSTICK_TIME
		stuck_count = mini(stuck_count + 1, STUCK_COUNT_MAX)
	elif unstick_left <= 0.0:
		stuck_count = 0
	_stuck_from = global_position
	_stuck_clock = 0.0
	_stuck_want = 0.0


## How it wants to move this frame (before knockback and pulls), given what
## it's after (`target` may be null). Subclasses override this for new
## behaviour; the default walks straight at the target.
func _desired_velocity(target: Node2D, _delta: float) -> Vector2:
	return _walk_to(target)


## Walking straight at `target` (round walls with `steering`), stopping
## within STOP_DISTANCE of it. Zero for null.
func _walk_to(target: Node2D) -> Vector2:
	if target == null:
		return Vector2.ZERO
	if global_position.distance_to(target.global_position) <= STOP_DISTANCE:
		return Vector2.ZERO
	var dir := global_position.direction_to(target.global_position)
	if steering.is_valid():
		dir = steering.call(self, target)
	return dir * speed * _slow_mult


## Nobody it can see to go after: the spot it last saw someone (as a node, for
## steering), or null once it's there (then it waits where it is).
func _lost_target() -> Node2D:
	if global_position.distance_to(_last_seen) <= STOP_DISTANCE:
		_last_seen = Vector2.INF
		return null
	if _lost_marker == null:
		_lost_marker = Node2D.new()
		_lost_marker.top_level = true
		add_child(_lost_marker)
	_lost_marker.global_position = _last_seen
	return _lost_marker


## Which way its sprite should face along x: -1 left, 1 right, 0 no clear
## direction (keep facing as is). Goes by its walk, so knockback and pulls
## don't turn it around. Mirrors have no walk of their own (their owner moves
## them), so they go by how they moved since the last call; call it once a
## frame.
func facing_x() -> float:
	var dx := walk_velocity.x
	if is_mirror:
		dx = 0.0 if is_nan(_facing_last_x) else global_position.x - _facing_last_x
		_facing_last_x = global_position.x
	return signf(dx) if absf(dx) > 0.1 else 0.0


## Called after it has moved each physics frame (owner's copy only).
func _after_move(_delta: float) -> void:
	pass


## Its CollisionShape2D child (looked up once), or null if it has none.
func _collision_shape() -> CollisionShape2D:
	if not _shape_looked_up:
		_shape_node = get_node_or_null("CollisionShape2D") as CollisionShape2D
		_shape_looked_up = true
	return _shape_node


## Roughly half its size (its collision rectangle, scaled for elites).
func half_extent() -> float:
	var shape_node := _collision_shape()
	if shape_node and shape_node.shape is RectangleShape2D:
		var size: Vector2 = (shape_node.shape as RectangleShape2D).size * scale.abs()
		return (size.x + size.y) / 4.0
	return 12.0


## Squads game: keep the whole enemy on its own squad's map.
func _stay_in_bounds() -> void:
	if not move_bounds.has_area():
		return
	var half := Vector2.ZERO
	var shape_node := _collision_shape()
	if shape_node and shape_node.shape is RectangleShape2D:
		half = (shape_node.shape as RectangleShape2D).size / 2.0 * scale.abs()
	global_position = global_position.clamp(move_bounds.position + half, move_bounds.end - half)


## A Decoy luring us (scripts/equipment/decoy.gd), the nearest if several
## are; otherwise an objective after us (the nearest), otherwise the nearest
## player.
func _pick_target() -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	for decoy in _group(&"decoys"):
		if is_instance_valid(decoy) and decoy.lures(global_position):
			var d := global_position.distance_squared_to(decoy.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = decoy
	if nearest:
		return nearest
	if target_picker.is_valid():
		return target_picker.call(self)
	var goal := _objective_target()
	return goal if goal else _nearest_player()


## Objective waves: the nearest thing in the "objective_targets" group whose
## lures(enemy) says it wants us (the crystal, the VIP, ...), or null.
func _objective_target() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for thing in _group(&"objective_targets"):
		if is_instance_valid(thing) and thing.lures(self):
			var d := global_position.distance_squared_to(thing.global_position)
			if d < best_dist:
				best_dist = d
				best = thing
	return best


## Distance to the nearest player (ours or another squad's), or INF.
func nearest_player_distance() -> float:
	var player := _nearest_player()
	return global_position.distance_to(player.global_position) if player else INF


## Our own players, and (squads game) other squads' players on our map.
func _nearest_player() -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	var here := global_position
	for player in _chase_targets():
		if not is_instance_valid(player):
			continue
		var d := here.distance_squared_to(player.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = player
	return nearest


## "players" then "remote_players" (_group's), joined once per physics frame
## for every enemy, less anyone under an Invisibility Cloak (InvisibilityCloak.hides).
func _chase_targets() -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _chase_frame:
		_chase_frame = frame
		_chase_list = _group(&"players") + _group(&"remote_players")
		var ghosts := _group(&"cloak_ghosts")
		if not ghosts.is_empty() or not _group(&"cloaked").is_empty():
			_chase_list = _chase_list.filter(func(p: Variant) -> bool:
				return is_instance_valid(p) and not InvisibilityCloak.hides(p, ghosts))
	return _chase_list


## The nodes in `group` as of the start of this physics frame (shared by every
## enemy, so each frame fetches each group once instead of once per enemy).
## A node that left the group this frame may still be listed, and one freed
## with free() may be invalid: callers check. (Untyped, so a freed node can
## be looped over and checked.)
func _group(group: StringName) -> Array:
	return FrameGroups.nodes(get_tree(), group)
