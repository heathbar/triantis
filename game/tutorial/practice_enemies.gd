extends Node

const TutorialGame := preload("res://game/tutorial/tutorial_game.gd")
const Lesson := preload("res://game/tutorial/lesson.gd")
const BraidTuning := preload("res://game/braid/braid_tuning.gd")
const GRUNT := preload("res://game/enemies/enemy.tscn")

const KEEP_OFF := 90.0
const FADE_TIME := 0.35
## One that's been off screen this long is lost, stuck behind something.
const LOST_AFTER := 9.0

var game: TutorialGame
var lesson: Lesson
var lane := 0
var from := 0.0
var to := 0.0
var alive := 2
var every := 0.9
## Grunts are slow, and nobody should wait long for one.
var speed := 1.35
var health := 1.0
var target := Callable()

var _enemies: Array = []
var _unseen := {}
var _coming: Array[Dictionary] = []
var _wait := 0.0


func _physics_process(delta: float) -> void:
	_enemies = enemies()
	_drop_lost(delta)
	for i in range(_coming.size() - 1, -1, -1):
		_coming[i]["left"] -= delta
		if _coming[i]["left"] <= 0.0:
			_add(_coming[i]["at"], true)
			_coming.remove_at(i)
	_wait -= delta
	if _wait <= 0.0 and _enemies.size() + _coming.size() < alive:
		_wait = every
		_send()


func enemies() -> Array:
	return _enemies.filter(func(e: Variant) -> bool:
		return is_instance_valid(e) and not e.is_queued_for_deletion() and not e.is_dead())


func place(at: Vector2) -> void:
	_add(game.level.nearest_open(at), true)


func stop() -> void:
	# We're still here till the end of the frame: none on that last step.
	set_physics_process(false)
	for enemy: Enemy in enemies():
		_fade_away(enemy)
	queue_free()


func _fade_away(enemy: Enemy) -> void:
	enemy.remove_from_group("enemies")  # Shots fly past them, and touching them is safe.
	enemy.set_physics_process(false)
	var fade := enemy.create_tween()
	fade.tween_property(enemy, "modulate:a", 0.0, FADE_TIME)
	fade.tween_callback(enemy.queue_free)


func _drop_lost(delta: float) -> void:
	var seen := game.view_rect()
	for enemy: Enemy in _enemies.duplicate():
		if seen.has_point(enemy.global_position):
			_unseen.erase(enemy)
			continue
		_unseen[enemy] = float(_unseen.get(enemy, 0.0)) + delta
		if _unseen[enemy] > LOST_AFTER:
			_unseen.erase(enemy)
			_enemies.erase(enemy)
			_fade_away(enemy)


func _send() -> void:
	var door := _pick_door()
	if door:
		door.open(BraidTuning.DOOR_WARNING)
		_coming.append({"at": door.exit_point(), "left": BraidTuning.DOOR_WARNING})
		return
	# Just off screen, at either end; else (the whole stretch is on screen)
	# somewhere in it, away from everyone.
	var ends := []
	for side in [-1, 1]:
		var s: float = game._view_edge(side) + side * BraidTuning.SPAWN_SCREEN_MARGIN
		if s > from and s < to:
			ends.append(s)
	if not ends.is_empty():
		var at := game.level.random_open_point_at(lane, ends.pick_random())
		if at != Vector2.INF:
			_add(at, false)
			return
	var best := Vector2.INF
	for i in 12:
		var at := game.level.random_open_point_at(lane, randf_range(from, to))
		if at != Vector2.INF and (best == Vector2.INF or _room(at) > _room(best)):
			best = at
	if best != Vector2.INF:
		_add(best, true)


func _room(at: Vector2) -> float:
	var nearest := INF
	for player: Node2D in game.all_players:
		nearest = minf(nearest, at.distance_to(player.global_position))
	return nearest


func _pick_door() -> Node2D:
	var seen := game.view_rect().grow(-BraidTuning.FLOW_CELL)
	var choices := []
	for door: Node2D in game.level.doors_between(lane, from, to):
		if not door.is_busy() and seen.has_point(door.exit_point()) and _room(door.exit_point()) >= KEEP_OFF:
			choices.append(door)
	return choices.pick_random() if not choices.is_empty() else null


func _add(at: Vector2, emerge: bool) -> void:
	var enemy: Enemy = game._add_enemy(GRUNT, at, health, speed, false)
	enemy.hurt.connect(lesson.enemy_hurt.bind(enemy))
	enemy.died.connect(lesson.enemy_down.bind(enemy))
	if target.is_valid():
		enemy.target_picker = target
	if emerge:
		game._spawns._emerge(enemy)
	_enemies.append(enemy)
