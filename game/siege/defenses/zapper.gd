extends "res://game/siege/siege_defense.gd"

const BOLT_TIME := 0.16
const BOLT_COLOR := Color(0.55, 0.8, 1.0)
const SKY := Vector2(18, -150)
const KINK := 5.0

var _bolts: Array = []
var _bolt_left := 0.0


func _tip() -> Vector2:
	return Vector2(0, -stat("head"))


func _animate(delta: float) -> void:
	_bolt_left = maxf(_bolt_left - delta, 0.0)


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var hit := _strike() if item.has("strikes") else _chain()
	if hit.is_empty():
		return
	_cooldown = stat("interval")
	_bolt_left = BOLT_TIME
	for enemy: Enemy in hit:
		_hurt(enemy, _damage())


func _chain() -> Array:
	var next := _called_in_reach()
	if next == null:
		next = game.crowd.nearest(global_position, stat("range"))
	var hit := []
	var path := PackedVector2Array([global_position + _tip()])
	while next != null and hit.size() <= int(stat("chain")):
		hit.append(next)
		var at := next.global_position
		path.append(at)
		next = null
		var next_d := INF
		for enemy: Enemy in game.crowd.within(at, stat("chain_range")):
			var d := at.distance_to(enemy.global_position)
			if d < next_d and enemy not in hit:
				next_d = d
				next = enemy
	_bolts = [path]
	return hit


func _strike() -> Array:
	var seen: Array = game.crowd.within(global_position, stat("range"))
	seen.shuffle()
	seen = seen.slice(0, int(stat("strikes")))
	_bolts = []
	for enemy: Enemy in seen:
		var at := enemy.global_position
		_bolts.append(PackedVector2Array([at + Vector2(randf_range(-1, 1) * SKY.x, SKY.y), at]))
	return seen


func _frame() -> int:
	return 1 if _bolt_left > 0.0 else 0


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	if _bolt_left <= 0.0 or rubble:
		return
	var fade := _bolt_left / BOLT_TIME
	for bolt: PackedVector2Array in _bolts:
		var line := PackedVector2Array()
		for i in bolt.size() - 1:
			var a := to_local(bolt[i])
			var b := to_local(bolt[i + 1])
			var side := a.direction_to(b).orthogonal()
			var parts := maxi(roundi(a.distance_to(b) / 14.0), 2)
			for k in parts:
				line.append(a.lerp(b, float(k) / parts) + side * (randf_range(-KINK, KINK) if k > 0 else 0.0))
		line.append(to_local(bolt[-1]))
		var color: Color = item.get("bolt", BOLT_COLOR)
		canvas.draw_polyline(line, Color(color, 0.35 * fade), 5.0)
		canvas.draw_polyline(line, Color(color, fade), 2.0)
		canvas.draw_polyline(line, Color(1, 1, 1, fade), 1.0)
