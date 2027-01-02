extends "res://game/siege/siege_defense.gd"

const TurretArt := preload("res://game/equipment/turret_art.gd")
const TargetMarker := preload("res://game/visuals/target_marker.gd")
const Blast := preload("res://game/equipment/blast.gd")
const ROUND_FRAMES := 16
const PUSH := 20.0
# Counting everyone round everyone else is too much for a big wave.
const MOST_COUNTED := 24

var _aim := -PI / 2.0
var _shells: Array = []


func set_rubble(on: bool) -> void:
	super(on)
	_shells.clear()


func _animate(delta: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var shell: Dictionary = _shells[i]
		shell["left"] -= delta
		if shell["left"] <= 0.0:
			_shells.remove_at(i)
			_land(shell["at"], shell["damage"])


func _act(_delta: float) -> void:
	if _cooldown > 0.0:
		return
	var target := _called_in_reach()
	if target == null:
		target = _thickest() if item.get("aims_at", "") == "crowd" else _furthest_along()
	if target:
		_cooldown = stat("interval")
		var at := _ahead(target, stat("flight"))
		_aim = (global_position + Vector2(0, -stat("head"))).angle_to_point(at)
		_throw(at)


func _throw(at: Vector2, wait := 0.0) -> Dictionary:
	var shell := {"at": at, "left": stat("flight") + wait, "damage": _damage()}
	_shells.append(shell)
	return shell


func _in_reach() -> Array:
	return game.crowd.within(global_position, stat("range")).filter(func(enemy: Enemy) -> bool:
		return global_position.distance_to(enemy.global_position) >= stat("min_range"))


func _furthest_along() -> Enemy:
	var best: Enemy = null
	var best_left := INF
	for enemy: Enemy in _in_reach():
		var left := float(game.flow_dist(enemy.global_position))
		if left < best_left:
			best_left = left
			best = enemy
	return best


func _thickest() -> Enemy:
	var seen := _in_reach()
	var step := maxi(ceili(float(seen.size()) / MOST_COUNTED), 1)
	var best: Enemy = null
	var most := 0
	for i in range(0, seen.size(), step):
		var near: int = game.crowd.within(seen[i].global_position, stat("radius")).size()
		if near > most:
			most = near
			best = seen[i]
	return best


func _land(at: Vector2, damage: int) -> void:
	for enemy: Enemy in game.crowd.within(at, stat("radius")):
		_hurt(enemy, damage, at.direction_to(enemy.global_position) * PUSH)
	Blast.spawn(get_parent(), at, stat("radius"))


func _frame() -> int:
	return posmod(roundi(_aim / TAU * _frames()), _frames())


func _muzzle() -> Vector2:
	return Vector2(0, -stat("head")) + TurretArt.muzzle(_aim, stat("tip"))


func _where(shell: Dictionary, t: float) -> Vector2:
	return _muzzle().lerp(to_local(shell["at"]), t) + Vector2(0, -sin(t * PI) * stat("arc"))


func _draw_under(canvas: CanvasItem) -> void:
	super(canvas)
	for shell: Dictionary in _shells:
		TargetMarker.draw(canvas, to_local(shell["at"]), stat("radius"), Color.WHITE, true)


func _draw_over(canvas: CanvasItem) -> void:
	super(canvas)
	for shell: Dictionary in _shells:
		var t: float = 1.0 - shell["left"] / stat("flight")
		if t < 0.0:
			continue
		var at := _where(shell, t)
		var heading := _where(shell, t - 0.02).angle_to_point(_where(shell, t + 0.02))
		draw_art(canvas, item["round"], ROUND_FRAMES, posmod(roundi(heading / TAU * ROUND_FRAMES), ROUND_FRAMES), at)
