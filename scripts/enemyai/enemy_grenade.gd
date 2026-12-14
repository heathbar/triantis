extends Node2D
## A Grenadier's grenade (scripts/enemyai/grenadier.gd): lobbed in an arc
## from `from` to `to` (world positions) over `flight_time` seconds, over
## anything in the way, with a target (TargetMarker) on the landing spot the
## whole time, blinking faster as it comes down. It blows up on landing:
## `damage` half hearts to each of our players within `radius` (armor and
## shields can block it, as with any hit). Enemies are never hurt.
## Squads games: mirrors throw these too, so each squad's game hurts its own
## players (as the shooter's bullets and bomber blasts do).
## Drawn as its thrower's act art (`frames`: the grenade tumbling a quarter
## turn a frame), over a shadow on the ground; a plain ball without them.

const TargetMarker := preload("res://scripts/target_marker.gd")
const Blast := preload("res://scripts/equipment/blast.gd")

## Peak height of the arc (pixels) for a throw of ARC_REFERENCE pixels;
## shorter throws go lower (never under ARC_MIN).
const ARC_HEIGHT := 40.0
const ARC_REFERENCE := 200.0
const ARC_MIN := 16.0
const BALL_RADIUS := 3.0
## A player's body counts as reaching this far from their centre (as the
## bomber's blast sees them).
const PLAYER_HALF := 12.0
const BALL_COLOR := Color(0.2, 0.3, 0.12)
const BALL_SHINE := Color(0.55, 0.65, 0.35)
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.3)
## The target's tint, blinking to MARKER_DIM: slowly at first, quickly
## just before it lands.
const MARKER_DIM := Color(1.0, 1.0, 1.0, 0.35)
## Seconds per tumble frame.
const FRAME_TIME := 0.08

var from := Vector2.ZERO
var to := Vector2.ZERO
var flight_time := 1.0
var radius := 28.0
## Half hearts it costs each player in the blast.
var damage := 1
## Its look tumbling, in turn (pictures centred on it); a ball without any.
var frames: Array = []

var _age := 0.0
var _arc := ARC_HEIGHT


func _ready() -> void:
	add_to_group("enemy_bullets")  # Cleared with the rest when the wave ends.
	z_index = 10
	global_position = to  # (drawn relative to the landing spot)
	_arc = maxf(ARC_HEIGHT * from.distance_to(to) / ARC_REFERENCE, ARC_MIN)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= flight_time:
		_explode()


func _explode() -> void:
	for player: Node2D in get_tree().get_nodes_in_group("players"):
		if player is Player and to.distance_to(player.global_position) - PLAYER_HALF <= radius:
			player.hurt_by(damage, to)
	# (Siege mode: defenses, gates and the crystal, scripts/siege/.)
	for thing: Node2D in get_tree().get_nodes_in_group("blast_takers"):
		if thing.edge_distance(to) <= radius:
			thing.take_enemy_hit(damage, to)
	var world := get_parent() as Node2D
	if world:
		Blast.spawn(world, to, radius)
	# (The Great Mole's second stage: pinecones land burning.)
	for listener in get_tree().get_nodes_in_group("grenade_landings"):
		listener.grenade_landed(to)
	queue_free()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / maxf(flight_time, 0.01), 0.0, 1.0)
	# The landing spot: blinks every 0.25 s at first, every 0.06 s at the end.
	var period := lerpf(0.25, 0.06, t)
	var on := fmod(_age, period * 2.0) < period
	TargetMarker.draw(self, Vector2.ZERO, radius, Color.WHITE if on else MARKER_DIM)
	# The ball, over its shadow on the ground.
	var ground := (from - to) * (1.0 - t)
	var height := 4.0 * _arc * t * (1.0 - t)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, BALL_RADIUS, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var at := (ground - Vector2(0.0, height)).round()
	if frames.is_empty():
		draw_circle(at, BALL_RADIUS, BALL_COLOR)
		draw_circle(at + Vector2(-1.0, -1.0), 1.0, BALL_SHINE)
		return
	var texture: Texture2D = frames[int(_age / FRAME_TIME) % frames.size()]
	draw_texture(texture, at - (texture.get_size() / 2.0).floor())
