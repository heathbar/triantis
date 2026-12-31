extends Enemy
## Sprayer: never hurts by touch. Its body stays upright (mirrored to face
## left or right) and only its nozzle turns, to point the straw at its target,
## so it sprays in any direction: it walks to a spot
## STANDOFF from its target (on whichever side it's already on) and, once in
## range and aimed, sprays straight away (no warning): a thick stream straight
## out of the straw for a moment. While spraying it stands still but keeps
## turning toward its target at SPRAY_TURN_RATE, so the stream sweeps after
## a player who runs. Players in the stream take spray_damage; walls, fences
## and solid structures stop the stream (STREAM_BLOCKERS). The art faces right; it's mirrored to face left, and the
## nozzle turns up to about 100 degrees either way from there.
##
## Art (meadow, the default: a frog; "the straw" below is its mouth): it
## hops along on its lily pad (sprayer-1a/b, 34x27), spits with its mouth
## open (sprayer-open-1) and shuts it as the stream winds down
## (sprayer-shut-1). The frog has no separate nozzle: its stream turns
## round the back of its mouth (MOUTH_BACK) and starts there, behind the
## body, so the water shows through its open (see-through) mouth. In Braid act 3 the body is a fire extinguisher and in act
## 4 a robot canister instead (THEMED_LAYOUTS), each with a separate nozzle
## image (sprayer-nozzle.png, pointing right) that turns round a pivot.
## sprayer-spray-1..9.png (131x26) are the water stream (every theme's),
## drawn pointing right from its left edge: 1-3 start, 4-6 flow (looped),
## 7-9 wind down.

enum Phase { CHASE, SPRAY }

const ActTheme := preload("res://game/visuals/act_theme.gd")

## Where the frog's stream starts and turns round, from the enemy's centre,
## facing right: the back of its mouth (open-mouth art x 21, with the sprite
## offset by SPRITE_OFFSET), on the row the stream has always come out at.
## Then the art's offset and the frog's collision rectangle (centred on the
## enemy).
const MOUTH_BACK := Vector2(4.0, -1.0)
const SPRITE_OFFSET := Vector2(-17.0, -14.0)
const BODY := Vector2(26.0, 24.0)
## The frog: hopping on its lily pad, mouth open, mouth shut.
const WALK_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/sprayer-1a.png"),
	preload("res://assets/meadow/enemies/sprayer-1b.png"),
]
const OPEN_LOOK := preload("res://assets/meadow/enemies/sprayer-open-1.png")
const SHUT_LOOK := preload("res://assets/meadow/enemies/sprayer-shut-1.png")
## Seconds per walk frame, and per frame of act-themed frames.
const WALK_FRAME_TIME := 0.25
const THEMED_FRAME_TIME := 0.15
## Act-themed bodies (ActTheme), by theme: where the body art sits
## ("offset"), the collision rectangle ("body", centred on the enemy), the
## nozzle image ("nozzle"), the body-art pixel it turns round ("pivot") and
## the nozzle-art pixel that sits there ("nozzle_pivot", on the barrel's
## middle row: the stream comes out of the nozzle art's right edge on that
## row; "flip": the nozzle art is mirrored first, and "nozzle_pivot" is in
## the mirrored art; "body_flip": the body art faces away from the spray,
## "offset" and "pivot" still being in the unmirrored art). The nozzle and
## the stream (its child) draw behind the body: the nozzle comes first in the
## scene. The stream art stays the same.
## Junkyard (act 3, 18x44): the extinguisher is x 0-15; the hose (15x8,
## coupling x 0-3, tube rows 2-5) is flipped so the water comes out of the
## wide coupling, and turns round its thin end, fixed to the valve's left side
## (where the old one-piece art's hose came out). The body faces away from the
## spray, so its red handles point back.
## Robot (act 4, 24x55): the canister is x 2-23, y 8-54; the cannon (23x11,
## base x 0-11, barrel rows 1-7) sits where the old one-piece art had it
## (its top-left at x 17, y 24) and turns round the middle of its base.
## Themed frames play while it walks; it holds the first one while spraying.
## A frame drawn lower than the first (its top row of pixels lower: the
## robot's bob) carries the nozzle down with it.
const THEMED_LAYOUTS := {
	
	"junkyard": {
		"offset": Vector2(-7.0, -24.0), "body": Vector2(16.0, 40.0),
		"nozzle": preload("res://assets/junkyard/enemies/sprayer-nozzle.png"),
		"pivot": Vector2(2.0, 8.0), "nozzle_pivot": Vector2(1.0, 4.0), "flip": true,
		"body_flip": true,
	},
	"robot": {
		"offset": Vector2(-13.0, -31.0), "body": Vector2(22.0, 44.0),
		"nozzle": preload("res://assets/robot/enemies/sprayer-nozzle.png"),
		"pivot": Vector2(22.0, 28.5), "nozzle_pivot": Vector2(5.0, 4.5),
	},
}
## The stream art's row that lines up with the straw (middle of its root).
const SPRAY_ROOT_Y := 12.5
## Where it stands: this many pixels of gap between the straw tip and its
## target's centre.
const STANDOFF := 70.0
## It sprays when the straw points within AIM_TOLERANCE (radians) of its
## target and the target is between these gaps from the straw tip.
const AIM_TOLERANCE := 0.12
const MIN_GAP := 8.0
const MAX_GAP := 115.0
## How fast it turns its aim (radians a second): walking, and while spraying
## (slower, so a running player can outpace the sweep).
const AIM_TURN_RATE := 6.0
const SPRAY_TURN_RATE := 0.8
## What the stream can't pass (as the Shooter's bullets): Braid walls and
## fences, and solid structures.
const STREAM_BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES | PhysicsLayers.BARRICADES
## Aim angle steps sent to mirrors (net_state).
const AIM_STEPS := 64
## Close enough to the spot it wants: stands still.
const ARRIVED := 3.0
## Its target has to be this far past its middle before it turns round (so
## it doesn't flicker back and forth while a player stands on top of it).
const TURN_MARGIN := 10.0
## Seconds per start / flow / wind-down frame, and how long the flow lasts.
const START_FRAME_TIME := 0.07
const FLOW_FRAME_TIME := 0.08
const END_FRAME_TIME := 0.07
const FLOW_TIME := 1.1
## Walking time after a spray before it can spray again.
const SPRAY_COOLDOWN := 1.4
## Each stream frame's wet part, in art pixels: x from, x to (from the
## straw). Its height is SPRAY_HALF_HEIGHT either side of the straw.
const SPRAY_SPANS := [
	Vector2(0, 56), Vector2(0, 85), Vector2(0, 108),
	Vector2(0, 131), Vector2(0, 130), Vector2(0, 125),
	Vector2(31, 125), Vector2(57, 131), Vector2(95, 131),
]
const SPRAY_HALF_HEIGHT := 7.0
## A player's body counts as reaching this far from their centre.
const PLAYER_HALF := Vector2(13.0, 12.0)
const SPRAY_FRAMES := [
	preload("res://assets/meadow/enemies/sprayer-spray-1.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-2.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-3.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-4.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-5.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-6.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-7.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-8.png"),
	preload("res://assets/meadow/enemies/sprayer-spray-9.png"),
]

## Half hearts the stream costs a player it hits (once per hit: a player
## standing in it is hit again whenever their post-hit invulnerability ends).
@export var spray_damage := 1

var _phase: int = Phase.CHASE
var _timer := 0.0
## Seconds since the spray began (picks its frame).
var _spray_t := 0.0
var _cooldown := 0.8  # Lines up a little before its first spray.
## 1 facing right, -1 facing left.
var _facing := 1.0
## Which way the straw points (global, unit length). _facing follows its x.
var _aim := Vector2.RIGHT
## How far the stream gets this frame before a wall or structure stops it
## (art pixels; see _spray_reach).
var _reach := 131.0
var _visual: Node2D
var _sprite: Sprite2D
var _nozzle_sprite: Sprite2D
var _spray: Sprite2D
## What the nozzle turns round, from the enemy's centre, facing right (the
## back of the frog's mouth, MOUTH_BACK), and how far out along the aim the
## straw's tip is from there (0 for the frog: the water starts in its mouth).
var _pivot := MOUTH_BACK
var _tip_length := 0.0
## Drawn as the frog (default art), not a still act-themed body.
var _animated := true
var _walk := 0.0
## Act-themed body's frames (one for a still image).
var _themed_frames: Array = []
## Each body texture's top row of pixels (see _top_row).
static var _top_rows := {}


func _ready() -> void:
	super()
	_visual = get_node_or_null("Visual") as Node2D
	_sprite = get_node_or_null("Visual/Sprite2D") as Sprite2D
	_nozzle_sprite = get_node_or_null("Visual/Nozzle") as Sprite2D
	_spray = get_node_or_null("Visual/Nozzle/Spray") as Sprite2D
	var sprite_offset := SPRITE_OFFSET
	var body := BODY
	var frames := ActTheme.enemy_frames("sprayer")
	var layout: Dictionary = THEMED_LAYOUTS.get(ActTheme.current, {})
	if not frames.is_empty() and not layout.is_empty():
		_animated = false
		_themed_frames = frames
		var look: Texture2D = frames[0]
		sprite_offset = layout["offset"]
		body = layout["body"]
		var nozzle_look: Texture2D = layout["nozzle"]
		var nozzle_pivot: Vector2 = layout["nozzle_pivot"]
		_pivot = sprite_offset + layout["pivot"]
		if layout.get("body_flip", false):
			# Mirror the body about the enemy's centre (the nozzle side flips too).
			sprite_offset.x = -(sprite_offset.x + look.get_width())
			_pivot.x = -_pivot.x
			if _sprite:
				_sprite.flip_h = true
		_tip_length = nozzle_look.get_width() - nozzle_pivot.x
		if _sprite:
			_sprite.texture = look
		if _nozzle_sprite:
			_nozzle_sprite.texture = nozzle_look
			_nozzle_sprite.offset = -nozzle_pivot
			_nozzle_sprite.flip_h = layout.get("flip", false)
	elif _sprite:
		_sprite.texture = WALK_FRAMES[0]
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node:
		var rect := RectangleShape2D.new()  # Own copy: the scene's is shared.
		rect.size = body
		shape_node.shape = rect
		shape_node.position = Vector2.ZERO
	if _sprite:
		_sprite.offset = sprite_offset
	if _nozzle_sprite:
		_nozzle_sprite.position = _pivot
	if _spray:
		_spray.position = Vector2(_tip_length, 0.0)
		_spray.offset = Vector2(0.0, -SPRAY_ROOT_Y)
		_spray.visible = false
	# Its body sprite is under Visual and set up after Enemy._ready.
	ActTheme.add_contact_shadow(self, _sprite)


func make_elite(scaling: PlayerScaling) -> void:
	super(scaling)
	spray_damage = maxi(spray_damage, ELITE_DAMAGE)
	# Elites tint the sprite (no ColorRect for the base class to recolour).
	# self_modulate, so it stacks with the Freeze Ray's modulate.
	for path in ["Visual/Sprite2D", "Visual/Nozzle"]:
		var sprite := get_node_or_null(path) as Sprite2D
		if sprite:
			sprite.self_modulate = elite_color


## Only the body and nozzle flash when hit, not the spray.
func _flash_targets() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	if _sprite:
		out.append(_sprite)
	if _nozzle_sprite and _nozzle_sprite.texture:
		out.append(_nozzle_sprite)
	return out


## The sprayer is after players (or a Decoy) only: objectives are left to the
## enemies that can touch them.
func _objective_target() -> Node2D:
	return null


## The nozzle's rotation inside the (mirrored) Visual, so it points along
## _aim whichever way the body faces.
func _nozzle_turn() -> float:
	return Vector2(_aim.x * _facing, _aim.y).angle()


## The straw's tip, in global coordinates.
func _nozzle() -> Vector2:
	var local := Vector2(_pivot.x * _facing, _pivot.y) + _aim * _tip_length
	return global_position + local * scale


## The top row of `texture`'s drawn pixels (cached; 0 if unreadable).
static func _top_row(texture: Texture2D) -> int:
	if not _top_rows.has(texture):
		var image := texture.get_image()
		_top_rows[texture] = image.get_used_rect().position.y if image else 0
	return _top_rows[texture]


## Turns the aim toward `point` by at most `rate` * `delta` radians, and
## faces whichever side the aim is on (with a margin so it doesn't flicker
## when aiming straight up or down).
func _turn_aim(point: Vector2, rate: float, delta: float) -> void:
	var want := (point - global_position).angle()
	var diff := angle_difference(_aim.angle(), want)
	_aim = Vector2.from_angle(_aim.angle() + clampf(diff, -rate * delta, rate * delta))
	if absf(_aim.x) > 0.2 and signf(_aim.x) != _facing:
		_facing = signf(_aim.x)


func _desired_velocity(target: Node2D, delta: float) -> Vector2:
	if _slow_mult <= 0.0:
		return Vector2.ZERO  # Frozen or asleep: everything waits, the spray too.
	_timer -= delta
	match _phase:
		Phase.SPRAY:
			if target != null:
				_turn_aim(target.global_position, SPRAY_TURN_RATE, delta)
			if _timer <= 0.0:
				_set_phase(Phase.CHASE, 0.0)
				_cooldown = SPRAY_COOLDOWN
			return Vector2.ZERO
	# Phase.CHASE
	_cooldown -= delta
	if target == null:
		return Vector2.ZERO
	var to_target := target.global_position - global_position
	if to_target.length() > TURN_MARGIN * scale.x:
		_turn_aim(target.global_position, AIM_TURN_RATE, delta)
	var nozzle := _nozzle()
	var gap := nozzle.distance_to(target.global_position)
	var off_aim := absf(angle_difference(_aim.angle(), (target.global_position - nozzle).angle()))
	if _cooldown <= 0.0 and off_aim <= AIM_TOLERANCE \
			and gap >= MIN_GAP and gap <= MAX_GAP * scale.x:
		_set_phase(Phase.SPRAY, _spray_length())
		return Vector2.ZERO
	# The spot: STANDOFF (plus the straw) out from the target, on our side.
	var away := -to_target.normalized() if to_target.length() > 0.01 else Vector2(-_facing, 0.0)
	var spot := target.global_position + away * (STANDOFF + _pivot.x + _tip_length) * scale.x
	var to_spot := spot - global_position
	if to_spot.length() <= ARRIVED:
		return Vector2.ZERO
	if steering.is_valid() and to_spot.length() > STANDOFF:
		return super(target, delta)  # Braid mode: round walls first.
	# Ease in on the last few pixels so it doesn't jitter past the spot.
	var step := minf(speed * _slow_mult, to_spot.length() / maxf(delta, 0.001))
	return to_spot.normalized() * step


func _set_phase(phase: int, seconds: float) -> void:
	_phase = phase
	_timer = seconds
	if phase == Phase.SPRAY:
		_spray_t = 0.0


static func _spray_length() -> float:
	return 3.0 * START_FRAME_TIME + FLOW_TIME + 3.0 * END_FRAME_TIME


## Which stream frame (0-8) shows `t` seconds into a spray, or -1 once it's
## over.
static func _spray_frame(t: float) -> int:
	var start := 3.0 * START_FRAME_TIME
	if t < start:
		return int(t / START_FRAME_TIME)
	t -= start
	if t < FLOW_TIME:
		return 3 + int(t / FLOW_FRAME_TIME) % 3
	t -= FLOW_TIME
	if t < 3.0 * END_FRAME_TIME:
		return 6 + int(t / END_FRAME_TIME)
	return -1


func _physics_process(delta: float) -> void:
	super(delta)
	if _phase != Phase.SPRAY:
		return
	if is_mirror:  # Its owner doesn't send timings: play the spray ourselves.
		_spray_t += delta if _slow_mult > 0.0 else 0.0
	elif not is_dead():
		_spray_t = _spray_length() - maxf(_timer, 0.0)
	_reach = _spray_reach()
	# Frozen or asleep, the stream holds still and does no harm.
	if _slow_mult > 0.0:
		_spray_hits()


## How far the stream can go before a wall or structure stops it (art
## pixels; 0 when the straw's tip is inside one).
func _spray_reach() -> float:
	var from := _nozzle()
	var to := from + _aim * 131.0 * scale.x
	var query := PhysicsRayQueryParameters2D.create(from, to, STREAM_BLOCKERS)
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 131.0
	return from.distance_to(hit.position) / maxf(scale.x, 0.01)


## Hurts our players in this frame's stream. Mirrors do it too: each
## squad's game sprays its own players (as bomber blasts do).
func _spray_hits() -> void:
	var frame := _spray_frame(_spray_t)
	if frame < 0:
		return
	var span: Vector2 = SPRAY_SPANS[frame]
	var reach := _reach
	if span.x >= reach:
		return
	var nozzle := _nozzle()
	var near := span.x * scale.x
	var far := minf(span.y, reach) * scale.x
	var half := SPRAY_HALF_HEIGHT * scale.y
	# The player's box, measured along the stream and across it.
	var c := absf(_aim.x)
	var sn := absf(_aim.y)
	var along_half := c * PLAYER_HALF.x + sn * PLAYER_HALF.y
	var across_half := sn * PLAYER_HALF.x + c * PLAYER_HALF.y
	for player: Node2D in get_tree().get_nodes_in_group("players"):
		if not player is Player:
			continue
		var rel := player.global_position - nozzle
		var along := rel.dot(_aim)
		var across := absf(rel.cross(_aim))
		if along + along_half >= near and along - along_half <= far \
				and across - across_half <= half:
			player.hurt_by(spray_damage, nozzle + _aim * clampf(along, near, far))


func net_state() -> int:
	var step := posmod(roundi(_aim.angle() / TAU * AIM_STEPS), AIM_STEPS)
	return _phase | (int(_facing < 0.0) << 2) | (step << 3)


func mirror_state(state: int) -> void:
	var phase := state & 3
	_facing = -1.0 if state & 4 else 1.0
	_aim = Vector2.RIGHT.rotated(float((state >> 3) & (AIM_STEPS - 1)) / AIM_STEPS * TAU)
	if phase != _phase:
		_set_phase(phase, 0.0)


func _process(delta: float) -> void:
	if _visual:
		_visual.scale.x = _facing
	if _nozzle_sprite:
		_nozzle_sprite.rotation = _nozzle_turn()
	var frame := _spray_frame(_spray_t) if _phase == Phase.SPRAY else -1
	if _animated and _sprite:
		# Mouth open while the stream flows, shut as it winds down, else hopping.
		_walk += anim_delta(delta)
		if frame >= 6:
			_sprite.texture = SHUT_LOOK
		elif frame >= 0:
			_sprite.texture = OPEN_LOOK
		else:
			_sprite.texture = ActTheme.frame_at(WALK_FRAMES, _walk, WALK_FRAME_TIME)
	elif _sprite and _themed_frames.size() > 1:
		# Walking frames; holds still (the first, which the layout matches)
		# while it sprays.
		_walk += anim_delta(delta)
		_sprite.texture = _themed_frames[0] if frame >= 0 \
				else ActTheme.frame_at(_themed_frames, _walk, THEMED_FRAME_TIME)
		if _nozzle_sprite:  # Bobs with the body.
			var bob := _top_row(_sprite.texture) - _top_row(_themed_frames[0])
			_nozzle_sprite.position = _pivot + Vector2(0.0, bob)
	if _spray == null:
		return
	_spray.visible = frame >= 0
	if frame >= 0:
		_spray.texture = SPRAY_FRAMES[frame]
		# Cut the stream off at a wall or structure.
		_spray.region_enabled = true
		_spray.region_rect = Rect2(0.0, 0.0, ceilf(_reach), 26.0)
