extends Enemy
## Grenadier: keeps its distance and lobs grenades (scripts/enemyai/
## enemy_grenade.gd) at where its target is standing. It walks in until it's
## within THROW_RANGE, backs off if a player gets closer than KEEP_AWAY, and
## otherwise stands its ground. Before each throw it stops for WINDUP seconds
## with the grenade held up over its head, blinking; the grenade then sails
## FLIGHT_TIME seconds to the spot, a target marking where it'll land, and
## blows up there. It lobs over fences and solid structures, but not over
## walls (it needs a line to its target with no wall in it). Grenades only
## hurt players. Frozen, it doesn't throw; slowed, its timers run slower too.
## Touching it still hurts (contact_damage).
##
## Art (pixel-art/<act>/grenadier_hd.py builds it): walk frames that play
## while it moves (it holds the first standing still), a throw pose shown
## through the wind-up, and its grenade's tumbling frames. The meadow's is
## the default (preloaded here): a red squirrel lobbing pinecones. Other
## themes: their ActTheme.ENEMY_LOOKS "grenadier", "grenadier-throw" and
## "grenadier-shell" art (ocean octopus + sea urchin, junkyard toaster +
## burning toast, robot cyberpunk droid + plasma grenade). Art faces
## right and is mirrored to face its aim. The scene's ColorRect is only a
## fallback.

const ActTheme := preload("res://scripts/act_theme.gd")
const EnemyGrenade := preload("res://scripts/enemyai/enemy_grenade.gd")

## Throws at targets this close (pixels, centre to centre).
const THROW_RANGE := 270.0
## Backs away from targets closer than this.
const KEEP_AWAY := 180.0
## Seconds of warning (standing still, grenade up, blinking) before each throw.
const WINDUP := 0.4
## Seconds between throws (plus up to RELOAD_JITTER at random, so a crowd of
## them doesn't throw in step).
const RELOAD := 1.6
const RELOAD_JITTER := 0.8
## Seconds after spawning before its first throw can start.
const FIRST_THROW := 1.5
## Seconds a grenade is in the air.
const FLIGHT_TIME := 0.8
## How far (pixels) each grenade's blast reaches.
const BLAST_RADIUS := 24.0
## What stops it throwing: walls only (it lobs over the rest).
const LINE_BLOCKERS := PhysicsLayers.WALLS
## Grenades thrown by a mirror (which can't be told how far) land at the
## nearest player within this angle of its aim, or at MIRROR_DEFAULT_DISTANCE.
const MIRROR_AIM_SLACK := 0.35
const MIRROR_DEFAULT_DISTANCE := 150.0
## Aim directions sent to mirrors (net_state has 5 bits for it).
const AIM_STEPS := 32
const BLINK_COLOR := Color(1.0, 0.95, 0.7)
## Where its grenade leaves from, per ActTheme.current: where that act's
## throw pose holds it (pixels from its centre, facing right; measured from
## the art, see pixel-art/<act>/grenadier_hd.py).
const HELD_GRENADE := {
	"": Vector2(3, -14),
	"ocean": Vector2(3, -15),
	"junkyard": Vector2(0, -8),
	"robot": Vector2(-4, -13),
}
## The default (meadow) squirrel: hopping, the wind-up, the pinecone.
const WALK_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/grenadier-1a.png"),
	preload("res://assets/meadow/enemies/grenadier-1b.png"),
	preload("res://assets/meadow/enemies/grenadier-1c.png"),
	preload("res://assets/meadow/enemies/grenadier-1d.png"),
]
const THROW_LOOK := preload("res://assets/meadow/enemies/grenadier-throw-1.png")
const SHELL_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/grenadier-shell-1a.png"),
	preload("res://assets/meadow/enemies/grenadier-shell-1b.png"),
	preload("res://assets/meadow/enemies/grenadier-shell-1c.png"),
	preload("res://assets/meadow/enemies/grenadier-shell-1d.png"),
]
## Seconds per walk frame; moving slower than this (px/s) counts as standing.
const FRAME_TIME := 0.12
const MOVING_SPEED := 4.0
## Seconds it still counts as walking after it last moved: it moves in
## physics frames, so drawn frames in between (a fast screen) see no motion.
const MOVING_HOLD := 0.15

## Half hearts each grenade's blast costs.
@export var blast_damage := 1

var _reload := FIRST_THROW
## Seconds left of the wind-up (0 = not winding up).
var _windup := 0.0
var _aim := Vector2.RIGHT
## Counts throws (mod 4) so mirrors see each new one.
var _throws := 0
var _blink := 0.0
var _sprite: Sprite2D
## Mirrors: false until the owner's first state (its throw count then is
## where we start counting, not a new throw).
var _synced := false
## This act's look: walk frames, throw pose, grenade frames.
var _walk_frames: Array = WALK_FRAMES
var _throw_look: Texture2D = THROW_LOOK
var _shell_frames: Array = SHELL_FRAMES
var _held: Vector2 = HELD_GRENADE[""]
var _anim := 0.0
## Where its last frame left it (mirrors are moved for them: they can't
## trust velocity), to tell standing from moving.
var _last_position := Vector2.ZERO
var _moving := 0.0


func _ready() -> void:
	var themed := ActTheme.enemy_frames("grenadier")
	if not themed.is_empty():
		_walk_frames = themed
		_throw_look = ActTheme.enemy_look("grenadier-throw")
		_shell_frames = ActTheme.enemy_frames("grenadier-shell")
		_held = HELD_GRENADE.get(ActTheme.current, _held)
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	add_child(_sprite)
	# Every frame shares one canvas, so the first frame's placement fits all.
	ActTheme.apply_look(self, _walk_frames[0])
	var rect := get_node_or_null("ColorRect") as CanvasItem
	if rect:
		rect.visible = false
	_anim = randf() * FRAME_TIME * _walk_frames.size()
	_last_position = global_position
	super()  # (after the sprite: Enemy._ready gives it a contact shadow)


func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	blast_damage = maxi(blast_damage, ELITE_DAMAGE)
	if _sprite:
		_sprite.self_modulate = elite_color


## Players (or a Decoy) only: objectives are left to enemies that can touch them.
func _objective_target() -> Node2D:
	return null


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	if target == null:
		_windup = 0.0
		return Vector2.ZERO
	if global_position.distance_squared_to(target.global_position) > 0.01:
		_aim = global_position.direction_to(target.global_position)
	# Frozen: nothing happens. Slowed: its timers run slower too.
	var pace := _slow_mult
	var dist := global_position.distance_to(target.global_position)
	# (Never at the spot it last saw a cloaked player: it's lost them.)
	var in_reach := dist <= THROW_RANGE and target != _lost_marker \
			and _clear_line(target.global_position)
	if _windup > 0.0:
		_windup -= delta * pace
		if _windup <= 0.0:
			_windup = 0.0
			if in_reach:
				_throw(target.global_position)
			_reload = RELOAD + randf() * RELOAD_JITTER
		return Vector2.ZERO
	_reload -= delta * pace
	if in_reach and _reload <= 0.0 and pace > 0.0:
		_windup = WINDUP
		return Vector2.ZERO
	if not in_reach:
		return super(target, delta)  # Walk in (round walls in Braid).
	if dist < KEEP_AWAY:
		return target.global_position.direction_to(global_position) * speed * _slow_mult
	return Vector2.ZERO


## No wall between it and `point`.
func _clear_line(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, point, LINE_BLOCKERS)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Lobs a grenade from over its head to `landing` (world position).
func _throw(landing: Vector2) -> void:
	var world := get_parent() as Node2D
	if world == null:
		return
	_throws = (_throws + 1) % 4
	var grenade := EnemyGrenade.new()
	var held := _held * Vector2(-1.0 if _aim.x < 0.0 else 1.0, 1.0)
	grenade.from = global_position + held * absf(scale.y)
	grenade.frames = _shell_frames
	grenade.to = landing
	grenade.flight_time = FLIGHT_TIME
	grenade.radius = BLAST_RADIUS
	grenade.damage = blast_damage
	world.add_child(grenade)


## Bit 0: winding up; bits 1-2: throw count (mod 4); bits 3-7: aim.
func net_state() -> int:
	var step := posmod(roundi(_aim.angle() / TAU * AIM_STEPS), AIM_STEPS)
	return int(_windup > 0.0) | (_throws << 1) | (step << 3)


## Mirrors throw their own copy of each new grenade (it hurts our players).
func mirror_state(state: int) -> void:
	_windup = WINDUP if state & 1 else 0.0
	_aim = Vector2.RIGHT.rotated(float((state >> 3) & 31) / AIM_STEPS * TAU)
	var throws := (state >> 1) & 3
	if not _synced:
		_synced = true
		_throws = throws
	elif throws != _throws:
		_throws = (throws + 3) % 4  # _throw counts it back up.
		_throw(global_position + _aim * _mirror_throw_distance())


## Mirror: how far its owner's throw went, best guess. The owner aimed at a
## player, so: the nearest player (ours or another squad's) roughly along
## the aim, within range.
func _mirror_throw_distance() -> float:
	var best := INF
	for group in ["players", "remote_players"]:
		for player: Node2D in get_tree().get_nodes_in_group(group):
			var offset := player.global_position - global_position
			var dist := offset.length()
			if dist <= 0.01 or dist > THROW_RANGE + 20.0:
				continue
			if absf(_aim.angle_to(offset)) <= MIRROR_AIM_SLACK and dist < best:
				best = dist
	return best if best < INF else MIRROR_DEFAULT_DISTANCE


func _process(delta: float) -> void:
	if _sprite == null:
		return
	var tint := elite_color if is_elite else Color.WHITE
	var moved := global_position.distance_to(_last_position) / maxf(delta, 0.001)
	_last_position = global_position
	if moved > MOVING_SPEED * absf(scale.x):
		_moving = MOVING_HOLD
	else:
		_moving = maxf(_moving - delta, 0.0)
	if _windup > 0.0:
		# Grenade up over its head, blinking.
		_blink += anim_delta(delta)
		_sprite.self_modulate = BLINK_COLOR if fmod(_blink, 0.12) < 0.06 else tint
		_sprite.texture = _throw_look
	else:
		_blink = 0.0
		_sprite.self_modulate = tint
		if _moving > 0.0:
			_anim += anim_delta(delta)
			_sprite.texture = ActTheme.frame_at(_walk_frames, _anim, FRAME_TIME)
		else:
			_sprite.texture = _walk_frames[0]
	if _aim.x != 0.0:
		_sprite.flip_h = _aim.x < 0.0
