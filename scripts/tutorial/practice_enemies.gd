extends Node
## Enemies to practise on in one of the tutorial's lessons
## (scripts/tutorial/lesson.gd, send_enemies): keeps `alive` of them coming
## into one stretch of a lane for as long as it's there. They come through
## the lane's doors that are on screen, or walk in from just off it. When it
## goes, whoever's left fades away.

const TutorialGame := preload("res://scripts/tutorial/tutorial_game.gd")
const Lesson := preload("res://scripts/tutorial/lesson.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const GRUNT := preload("res://scenenodethings/enemy.tscn")

## Never appear closer than this to a player.
const KEEP_OFF := 90.0
## Seconds one takes to fade away.
const FADE_TIME := 0.35
## One that's been off screen this long is lost (stuck behind something): it
## goes, and another comes.
const LOST_AFTER := 9.0

var game: TutorialGame
## Hears of every hit on them (Lesson.enemy_hurt, enemy_down).
var lesson: Lesson
## The lane, and the stretch of it (progress), they come into.
var lane := 0
var from := 0.0
var to := 0.0
## How many are around at once, and the seconds between one and the next.
var alive := 2
var every := 0.9
## Grunts are slow: this much faster, so nobody waits long for one.
var speed := 1.35
var health := 1.0
## Who they go after, as Enemy.target_picker (unset: the nearest player).
var target := Callable()

var _enemies: Array = []
## Enemy -> how long it's been off screen.
var _unseen := {}
## On their way through a door: {"at": Vector2, "left": seconds}.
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


## Everyone it sent who's still up.
func enemies() -> Array:
	return _enemies.filter(func(e: Variant) -> bool:
		return is_instance_valid(e) and not e.is_queued_for_deletion() and not e.is_dead())


## One that's there already, at `at` (or the nearest open spot to it).
func place(at: Vector2) -> void:
	_add(game.level.nearest_open(at), true)


## No more come, and whoever's left fades away.
func stop() -> void:
	set_physics_process(false)  # (we're still here till the end of the frame: none on that last step)
	for enemy: Enemy in enemies():
		_fade_away(enemy)
	queue_free()


func _fade_away(enemy: Enemy) -> void:
	enemy.remove_from_group("enemies")  # (shots fly past, touching is safe)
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


## How far `at` is from the nearest player.
func _room(at: Vector2) -> float:
	var nearest := INF
	for player: Node2D in game.all_players:
		nearest = minf(nearest, at.distance_to(player.global_position))
	return nearest


## A shut door into this stretch that's on screen and not in anyone's face.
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
