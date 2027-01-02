extends Node2D

const TutorialGame := preload("res://game/tutorial/tutorial_game.gd")
const PracticeEnemies := preload("res://game/tutorial/practice_enemies.gd")
const BraidTuning := preload("res://game/braid/braid_tuning.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")

var title := ""
var picture := ""
var text: Array[String] = []
var task := ""
var keyboard := ""

var goal := 1
var starts := 0.0
var barrier_at := 0.0

var game: TutorialGame
var number := 0
var barrier: Node
var running := false
var skipped := false
var _done := {}
var _hit_by := {}
var _over: Node2D

const POINTER_COLOR := Color(1, 0.86, 0.35)


func _ready() -> void:
	z_index = -9  # On the ground, under the players and enemies.
	_over = Node2D.new()
	_over.z_as_relative = false
	_over.z_index = 61  # Over players, walls and the X bubbles.
	_over.draw.connect(func() -> void: draw_over(_over))
	add_child(_over)


func _process(_delta: float) -> void:
	queue_redraw()
	_over.queue_redraw()


func prepare() -> void:
	pass


func begin() -> void:
	pass


func end() -> void:
	pass


## Called from inside the hit, so HitContext says what it is.
func counts(_player: Player, _enemy: Enemy) -> bool:
	return false


func player_revived(_player: Player, _reviver: Node) -> void:
	pass


func airstrike_called(_player: Player, _pad: Node2D) -> void:
	pass


func note_for(_player: Player) -> String:
	return ""


func draw_over(_canvas: CanvasItem) -> void:
	pass


func run() -> void:
	await get_there()
	if not skipped:
		prepare()
		await game.show_card(self)
		await practise()
	game.level.open_barrier(barrier)


func get_there() -> void:
	while not skipped and not game.everyone_past(starts):
		game.tutorial_hud.show_go(true)
		await game.ticked
	game.tutorial_hud.show_go(false)


func practise() -> void:
	running = true
	game.tutorial_hud.show_task(self)
	begin()
	while not is_finished():
		await game.ticked
	running = false
	for child in get_children():
		if child is PracticeEnemies:
			child.stop()
	end()
	game.tutorial_hud.hide_task()
	if not skipped:
		await game.well_done()


func is_finished() -> bool:
	return skipped or (goal > 0 and game.all_players.all(has_finished))


func done(player: Node) -> int:
	return _done.get(player, 0)


func has_finished(player: Node) -> bool:
	return done(player) >= goal


func count(player: Node) -> void:
	set_done(player, done(player) + 1)


func set_done(player: Node, times: int) -> void:
	times = mini(times, goal)
	if not running or not player in game.all_players or times <= done(player):
		return
	_done[player] = times
	game.tutorial_hud.show_tally()
	game.play_tick(float(times) / goal)


func enemy_hurt(source: Node, enemy: Enemy) -> void:
	if not running or not source in game.all_players or not counts(source, enemy):
		return
	var who: Array = _hit_by.get_or_add(enemy, [])
	if not source in who:
		who.append(source)


## Whoever got it in the end, so a slow gun gets its share beside a fast one.
func enemy_down(_killer: Node, _at: Vector2, enemy: Enemy) -> void:
	for player: Player in _hit_by.get(enemy, []):
		count(player)
	_hit_by.erase(enemy)


func anyone_near(at: Vector2, reach: float) -> bool:
	return game.all_players.any(func(p: Player) -> bool: return p.global_position.distance_to(at) <= reach)


## Twice the size while the camera's zoomed out, like draw_words.
func draw_pointer(canvas: CanvasItem, at: Vector2) -> void:
	var k := 2.0 if _is_zoomed_out() else 1.0
	at = (at - Vector2(0, absf(sin(game.time * 5.0)) * 5.0 * k)).round()
	var shape := PackedVector2Array([at, at + Vector2(-7, -8) * k, at + Vector2(-3, -8) * k,
		at + Vector2(-3, -15) * k, at + Vector2(3, -15) * k, at + Vector2(3, -8) * k, at + Vector2(7, -8) * k])
	var border := shape.duplicate()
	border.append(at)
	canvas.draw_polyline(border, Color.BLACK, 3.0 * k)
	canvas.draw_colored_polygon(shape, POINTER_COLOR)


func draw_mat_pointer(canvas: CanvasItem) -> void:
	var mat := game.level.plate_rect(game.segment, game.OURS).get_center()
	if not anyone_near(mat, 40.0):
		draw_pointer(canvas, mat)


func draw_words(canvas: CanvasItem, at: Vector2, words: String, color: Color) -> void:
	var font := UiFonts.REGULAR if _is_zoomed_out() else UiFonts.SMALL
	var size := UiFonts.WORLD_LARGE if _is_zoomed_out() else UiFonts.WORLD_SMALL
	var from := (at - Vector2(100, 0)).round()
	canvas.draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_CENTER, 200.0, size, 4, Color.BLACK)
	canvas.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_CENTER, 200.0, size, color)


func _is_zoomed_out() -> bool:
	return game.world_zoom().x < 0.75


func send_enemies(lane: int, from: float, to: float, alive: int) -> PracticeEnemies:
	var enemies := PracticeEnemies.new()
	enemies.game = game
	enemies.lesson = self
	enemies.lane = lane
	enemies.from = from
	enemies.to = to
	enemies.alive = alive
	add_child(enemies)
	return enemies


static func by_melee(player: Node) -> bool:
	return Enemy.melee_striker == player and HitContext.kind() != &"blast"


## Burning has no hit of its own, and comes from guns.
static func by_gun(player: Node) -> bool:
	if by_melee(player):
		return false
	if HitContext.kind() == &"shot":
		var shot := HitContext.by()
		return shot != null and not shot.get("from_equipment") and str(shot.get("source_kind")) == ""
	return HitContext.kind() in [&"", &"blast"]
