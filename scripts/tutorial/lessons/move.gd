extends "res://scripts/tutorial/lesson.gd"
## Walking: everyone runs through three rings of their own colour, one after
## the other.

## Where along the lane (progress) a player's rings are, and the rows across
## it they can be in: each player has a row of their own each time.
const ALONG: Array[float] = [290.0, 395.0, 560.0]
const ROWS: Array[float] = [72.0, 144.0, 216.0, 288.0]
const ROW_STEPS: Array[int] = [1, 3, 0]
const RADIUS := 12.0
## A player's centre this close to it is through it.
const REACH := 16.0
## Seconds a ring takes to burst.
const BURST := 0.35

## Player -> the centres of their rings.
var _rings := {}
## Rings someone's just run through: {"at", "color", "age"}.
var _bursts: Array[Dictionary] = []


func _init() -> void:
	title = "Move"
	picture = "move"
	text = ["{LS} moves you.",
		"Touching an enemy costs half a heart, and big enemies take a whole one. Keep moving and keep your distance."]
	task = "Run through your rings"
	keyboard = "W A S D or the arrow keys"
	goal = 3
	barrier_at = 624.0


func prepare() -> void:
	for i in game.all_players.size():
		var spots: Array[Vector2] = []
		for k in goal:
			spots.append(game.level.nearest_open(game.level.point_at(game.OURS, ALONG[k],
				ROWS[(i + ROW_STEPS[k]) % ROWS.size()])))
		_rings[game.all_players[i]] = spots


func note_for(player: Player) -> String:
	return "You're the %s" % CharacterClasses.class_name_of(player.class_id)


func _physics_process(delta: float) -> void:
	for burst in _bursts:
		burst["age"] += delta
	_bursts = _bursts.filter(func(b: Dictionary) -> bool: return b["age"] < BURST)
	if not running:
		return
	for player: Player in _rings:
		if has_finished(player):
			continue
		var at: Vector2 = _rings[player][done(player)]
		if player.global_position.distance_to(at) <= REACH:
			_bursts.append({"at": at, "color": player.color, "age": 0.0})
			count(player)


func _draw() -> void:
	for player: Player in _rings:
		for k in range(done(player), goal):
			var at: Vector2 = _rings[player][k]
			var next := k == done(player)
			var color: Color = player.color if next else Color(player.color, 0.3)
			draw_circle(at, RADIUS, Color(0, 0, 0, 0.35 if next else 0.15))
			draw_arc(at, RADIUS + (sin(game.time * 5.0) if next else 0.0), 0.0, TAU, 24, color, 2.0)
	for burst in _bursts:
		var k: float = burst["age"] / BURST
		draw_arc(burst["at"], RADIUS + k * 12.0, 0.0, TAU, 24, Color(burst["color"], 1.0 - k), 2.0)


func draw_over(canvas: CanvasItem) -> void:
	for player: Player in _rings:
		if has_finished(player):
			continue
		var at: Vector2 = _rings[player][done(player)]
		if game.all_players.size() > 1:
			draw_words(canvas, at + Vector2(0, 3), "P%d" % (player.player_index + 1), player.color)
		else:
			draw_pointer(canvas, at - Vector2(0, RADIUS + 4.0))
