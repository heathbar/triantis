extends Node2D
## One lesson of the tutorial (scripts/tutorial/tutorial_game.gd): a card that
## explains something (lesson_card.gd), then something for every player to do.
##
## Each lesson is a script in scripts/tutorial/lessons/ that extends this,
## says what's on its card in _init(), and fills in what it needs of:
##   prepare()       sets up its stretch of the lane, just before the card
##   begin()         the card's gone: start
##   end()           everyone's done it (or it was skipped): tidy up
##   counts()        which hits on the enemies it sends (send_enemies) are
##                   the sort it's after: once one of them's down, that's one
##                   for everyone who hit it like that
##   player_revived(), airstrike_called()
##                   one of our players did that
##   _draw(), draw_over()
##                   marks on the ground, and over everyone
## calling count(player) each time a player does what they're asked to (for
## enemies that's done here).
##
## run() is its whole course: everyone gets there, the card, the doing, and
## the barrier at its far end opening. A lesson that goes differently (the
## shop, the Class Mods) has its own run().

const TutorialGame := preload("res://scripts/tutorial/tutorial_game.gd")
const PracticeEnemies := preload("res://scripts/tutorial/practice_enemies.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")

# --- The card (_init) ---
var title := ""
## Its cartoon: a TutorialScene kind.
var picture := ""
## Its text, a paragraph each ({A} etc. become button icons).
var text: Array[String] = []
## What to do now: on the card, then on the HUD.
var task := ""
## The same buttons on the keyboard, for anyone playing on it.
var keyboard := ""

# --- The doing (_init) ---
## How many times each player has to do it. 0: it's one thing for the whole
## squad (is_finished says when).
var goal := 1
## It starts once everyone is this far along the lane (progress).
var starts := 0.0
## Where the barrier that keeps everyone in it stands (progress), 0 = none.
var barrier_at := 0.0

var game: TutorialGame
## Its place in the tutorial (0-based).
var number := 0
var barrier: Node
## From the card closing until everyone's done it.
var running := false
## "Skip Lesson" on the pause menu.
var skipped := false
## Player -> how many times they've done it.
var _done := {}
## Enemy -> our players who've hit it in the way that counts.
var _hit_by := {}
## What draw_over() draws on.
var _over: Node2D

const POINTER_COLOR := Color(1, 0.86, 0.35)


func _ready() -> void:
	z_index = -9  # on the ground: under the players and enemies
	_over = Node2D.new()
	_over.z_as_relative = false
	_over.z_index = 61  # over players, walls and the X bubbles
	_over.draw.connect(func() -> void: draw_over(_over))
	add_child(_over)


func _process(_delta: float) -> void:
	queue_redraw()
	_over.queue_redraw()


# --- For the lessons to fill in -----------------------------------------------------

func prepare() -> void:
	pass


func begin() -> void:
	pass


func end() -> void:
	pass


## Whether the hit `player`, one of ours, is landing on `enemy` right now is
## the sort this lesson's after. Called from inside it, so HitContext says
## what it is.
func counts(_player: Player, _enemy: Enemy) -> bool:
	return false


## `player` (one of ours, or a practice player) was revived by `reviver`.
func player_revived(_player: Player, _reviver: Node) -> void:
	pass


## `player` called an airstrike from `pad`.
func airstrike_called(_player: Player, _pad: Node2D) -> void:
	pass


## Something to tell `player` on the card, under their name ("" = nothing).
func note_for(_player: Player) -> String:
	return ""


## Draws on `canvas` (world pixels), over the players and walls.
func draw_over(_canvas: CanvasItem) -> void:
	pass


# --- Its course ---------------------------------------------------------------------

func run() -> void:
	await get_there()
	if not skipped:
		prepare()
		await game.show_card(self)
		await practise()
	game.level.open_barrier(barrier)


## Everyone walks to where it starts.
func get_there() -> void:
	while not skipped and not game.everyone_past(starts):
		game.tutorial_hud.show_go(true)
		await game.ticked
	game.tutorial_hud.show_go(false)


## Everyone does it.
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


# --- Keeping count ------------------------------------------------------------------

func done(player: Node) -> int:
	return _done.get(player, 0)


func has_finished(player: Node) -> bool:
	return done(player) >= goal


## `player` has done it once more.
func count(player: Node) -> void:
	set_done(player, done(player) + 1)


## `player` has now done it `times` times (never fewer than before).
func set_done(player: Node, times: int) -> void:
	times = mini(times, goal)
	if not running or not player in game.all_players or times <= done(player):
		return
	_done[player] = times
	game.tutorial_hud.show_tally()
	game.play_tick(float(times) / goal)


## `source` is hurting `enemy`, one of those we sent.
func enemy_hurt(source: Node, enemy: Enemy) -> void:
	if not running or not source in game.all_players or not counts(source, enemy):
		return
	var who: Array = _hit_by.get_or_add(enemy, [])
	if not source in who:
		who.append(source)


## `enemy`'s down: one for everyone who hit it, whoever got it in the end. (So
## a slow gun gets its share beside a fast one.)
func enemy_down(_killer: Node, _at: Vector2, enemy: Enemy) -> void:
	for player: Player in _hit_by.get(enemy, []):
		count(player)
	_hit_by.erase(enemy)


# --- Helpers ------------------------------------------------------------------------

## True if one of our players is within `reach` px of `at`.
func anyone_near(at: Vector2, reach: float) -> bool:
	return game.all_players.any(func(p: Player) -> bool: return p.global_position.distance_to(at) <= reach)


## A little arrow hopping over `at`: this one here. (Twice the size while
## the camera's zoomed out, like draw_words.)
func draw_pointer(canvas: CanvasItem, at: Vector2) -> void:
	var k := 2.0 if _is_zoomed_out() else 1.0
	at = (at - Vector2(0, absf(sin(game.time * 5.0)) * 5.0 * k)).round()
	var shape := PackedVector2Array([at, at + Vector2(-7, -8) * k, at + Vector2(-3, -8) * k,
		at + Vector2(-3, -15) * k, at + Vector2(3, -15) * k, at + Vector2(3, -8) * k, at + Vector2(7, -8) * k])
	var border := shape.duplicate()
	border.append(at)
	canvas.draw_polyline(border, Color.BLACK, 3.0 * k)
	canvas.draw_colored_polygon(shape, POINTER_COLOR)


## A pointer to the mat by the shop's door, until someone's there.
func draw_mat_pointer(canvas: CanvasItem) -> void:
	var mat := game.level.plate_rect(game.segment, game.OURS).get_center()
	if not anyone_near(mat, 40.0):
		draw_pointer(canvas, mat)


## `words` centred on `at` (the middle of its baseline).
func draw_words(canvas: CanvasItem, at: Vector2, words: String, color: Color) -> void:
	var font := UiFonts.REGULAR if _is_zoomed_out() else UiFonts.SMALL
	var size := UiFonts.WORLD_LARGE if _is_zoomed_out() else UiFonts.WORLD_SMALL
	var from := (at - Vector2(100, 0)).round()
	canvas.draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_CENTER, 200.0, size, 4, Color.BLACK)
	canvas.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_CENTER, 200.0, size, color)


func _is_zoomed_out() -> bool:
	return game.world_zoom().x < 0.75


## Enemies start coming into lane `lane` between progress `from` and `to`,
## `alive` at once; they stop with the lesson. (The caller can tune the
## PracticeEnemies it gets back.)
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


## True if the hit being dealt right now (counts) is one of `player`'s melee
## swings.
static func by_melee(player: Node) -> bool:
	return Enemy.melee_striker == player and HitContext.kind() != &"blast"


## True if it's `player`'s own gun: not a swing, their equipment or a wall
## turret. (Burning, which has no hit of its own, comes from guns.)
static func by_gun(player: Node) -> bool:
	if by_melee(player):
		return false
	if HitContext.kind() == &"shot":
		var shot := HitContext.by()
		return shot != null and not shot.get("from_equipment") and str(shot.get("source_kind")) == ""
	return HitContext.kind() in [&"", &"blast"]
