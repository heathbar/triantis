extends Deployable

const COLOR := Color(0.55, 0.8, 1.0)
const BOLT_TIME := 0.18
const TEXTURE := preload("res://assets/weapons/equipment/tesla_coil.png")
const BASE := Vector2(11, 28)
const TOROID := Vector2(0, -20)
const TOROID_HALF := 7.0
const SPARKS := 3
const SPARK_TIME := 0.09
const SPARK_REACH := Vector2(4.0, 9.0)
const SIZE := 18.0
## Matched to the guns' loudness (player_gun.gd SHOT_SOUNDS).
const ZAP_SOUND := preload("res://assets/weapons/equipment/tesla.wav")
const ZAP_VOLUME := 0.48
const ZAP_POLYPHONY := 2

var _cooldown := 0.0
var _bolt: PackedVector2Array = []
var _bolt_age := 0.0
var _anim := 0.0
var _sparks := []
var _sound: AudioStreamPlayer


func _ready() -> void:
	super()
	if ghost:
		return
	_sound = AudioStreamPlayer.new()
	_sound.stream = ZAP_SOUND
	_sound.volume_linear = ZAP_VOLUME
	_sound.bus = Global.SFX_BUS
	_sound.max_polyphony = ZAP_POLYPHONY
	add_child(_sound)


func _ghost_tick(delta: float) -> void:
	_anim += delta
	_crackle(delta)
	queue_redraw()


func can_hurry() -> bool:
	return true


func _tick(delta: float) -> void:
	_anim += delta
	_crackle(delta)
	_bolt_age += delta
	_cooldown = maxf(_cooldown - _recharge(delta), 0.0)
	if _cooldown == 0.0:
		_zap()
	queue_redraw()


func _zap() -> void:
	var path := PackedVector2Array([global_position + TOROID])
	var hit: Array[Node2D] = []
	var from := global_position
	var reach: float = stats["range"]
	for i in int(stats.get("chains", 0)) + 1:
		var next := _nearest(from, reach, hit)
		if next == null:
			break
		hit.append(next)
		path.append(next.global_position)
		from = next.global_position
		reach = stats["chain_range"]
	if hit.is_empty():
		return
	_cooldown = stats["interval"]
	for enemy in hit:
		if is_instance_valid(enemy):
			BossBody.deal(enemy, int(stats["damage"]), credit(), Vector2.ZERO, global_position, true)
	_bolt = path
	_bolt_age = 0.0
	_sound.play()


func _nearest(from: Vector2, reach: float, exclude: Array[Node2D]) -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for enemy in enemies_within(from, reach):
		if enemy in exclude:
			continue
		var d := from.distance_squared_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func _crackle(delta: float) -> void:
	for spark in _sparks:
		spark[2] -= delta
	_sparks = _sparks.filter(func(spark: Array) -> bool: return spark[2] > 0.0)
	var interval: float = stats.get("interval", 1.0)
	var charge := 1.0 - (_cooldown / interval if interval > 0.0 else 0.0)
	if _sparks.size() < SPARKS and randf() < delta * (4.0 + 14.0 * charge):
		var side := Vector2.from_angle(randf() * TAU)
		var start := TOROID + Vector2(side.x * TOROID_HALF, side.y * TOROID_HALF * 0.45)
		var out := Vector2(side.x, side.y * 0.6 - 0.5).normalized()
		var end := start + out * randf_range(SPARK_REACH.x, SPARK_REACH.y)
		_sparks.append([start, end, SPARK_TIME])


func _draw() -> void:
	var range_color := COLOR
	range_color.a = 0.15
	draw_arc(Vector2.ZERO, stats.get("range", 0.0), 0.0, TAU, 64, range_color, 1.0)
	draw_time_ring(SIZE + 3.0, Color(1, 1, 1, 0.5), 1.0)
	draw_pack_up_hint()
	draw_texture(TEXTURE, -BASE)
	draw_hurry(TOROID, TOROID_HALF + 5.0)
	var glow := 0.18 + 0.08 * sin(_anim * 12.0)
	draw_circle(TOROID, TOROID_HALF + 2.0, Color(COLOR, glow * 0.5))
	for spark in _sparks:
		var points := _jagged(spark[0], spark[1], 2, 2.0)
		draw_polyline(points, Color(COLOR, 0.8), 2.0)
		draw_polyline(points, Color.WHITE, 1.0)
	if _bolt.size() >= 2 and _bolt_age < BOLT_TIME:
		var fade := 1.0 - _bolt_age / BOLT_TIME
		for i in _bolt.size() - 1:
			var points := _jagged(to_local(_bolt[i]), to_local(_bolt[i + 1]))
			draw_polyline(points, Color(COLOR, fade), 3.0)
			draw_polyline(points, Color(1, 1, 1, fade), 1.0)


func _jagged(a: Vector2, b: Vector2, steps := 6, wiggle := 5.0) -> PackedVector2Array:
	var points := PackedVector2Array([a])
	var side := (b - a).orthogonal().normalized()
	for i in range(1, steps):
		points.append(a.lerp(b, i / float(steps)) + side * randf_range(-wiggle, wiggle))
	points.append(b)
	return points
