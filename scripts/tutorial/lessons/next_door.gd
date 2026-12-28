extends "res://scripts/tutorial/lesson.gd"
## What the lessons about the lane next door share (fences, airstrike pads,
## turrets): a player of another squad over there, walking up and down with
## enemies after them, for ours to help.

## Where enemies already are when it starts, from the middle of the beat.
const AT_FIRST: Array[Vector2] = [Vector2(110, 60), Vector2(-120, 90), Vector2(30, 130), Vector2(-50, 150)]

## The stretch of their lane they walk (progress), and the row they walk in.
var beat_from := 0.0
var beat_to := 0.0
var row := 44.0
## The stretch enemies come into.
var enemies_from := 0.0
var enemies_to := 0.0

var neighbour: Player
var enemies: PracticeEnemies


func prepare() -> void:
	var a := game.level.point_at(game.NEXT_DOOR, beat_from, row)
	var b := game.level.point_at(game.NEXT_DOOR, beat_to, row)
	neighbour = game.add_extra(game.spare_characters()[0], a.lerp(b, 0.5), "")
	neighbour.damage = 1  # (the kills are for ours)
	neighbour.bot.path = [a, b] as Array[Vector2]
	neighbour.bot.shoots = true
	enemies = send_enemies(game.NEXT_DOOR, enemies_from, enemies_to, 2 + 2 * game.all_players.size())
	enemies.every = 0.8 / game.all_players.size()
	enemies.target = func(_enemy: Enemy) -> Node2D: return neighbour
	for off in AT_FIRST:
		enemies.place(a.lerp(b, 0.5) + off)


func end() -> void:
	game.remove_extra(neighbour)


func draw_over(canvas: CanvasItem) -> void:
	if is_instance_valid(neighbour) and not neighbour.is_queued_for_deletion():
		draw_words(canvas, neighbour.global_position - Vector2(0, 18),
			"%s squad" % Squads.team_name(game.NEXT_DOOR), Squads.team_color(game.NEXT_DOOR))
