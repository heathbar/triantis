@tool
extends Node2D
## The host decides the lights in a squads game, so every lane shows the same.
## The neon and the LEDs don't go through the act's colour grade: they're lights,
## and the LEDs are signals.

const ROOF := preload("res://assets/meadow/environment/roof-1.png")
const MAT := preload("res://assets/meadow/environment/store-mat-1.png")
const SIGN := preload("res://assets/misc/store-sign.png")
const SIGN_TILES := 4
const ActTheme := preload("res://game/visuals/act_theme.gd")

## A squad that's down doesn't hold anyone up.
enum Light { WAITING, ON_PLATE, OUT }

const PLATE_SIZE := Vector2(48, 96)
const PLATE_GAP := 4.0

const EAVE := Color(0.22, 0.12, 0.1)
const SHADOW := Color(0, 0, 0, 0.3)
const HALF_SHADE := Color(0, 0, 0, 0.5)
const BOARD_EDGE := Color(0.24, 0.15, 0.08)
const LETTERS := Color.WHITE
const NEON := Color(1.0, 0.22, 0.45)
const NEON_CLOSED := Color(1.0, 0.22, 0.12)
const DOOR := Color(0.36, 0.24, 0.14)
const DOOR_OPEN := Color(0.08, 0.06, 0.05)
const RED := Color(0.95, 0.2, 0.15)
const GREEN := Color(0.3, 1.0, 0.35)
const GREY := Color(0.4, 0.4, 0.42)

const GLYPHS := {
	"S": ["111", "100", "111", "001", "111"],
	"H": ["101", "101", "111", "101", "101"],
	"O": ["111", "101", "101", "101", "111"],
	"P": ["111", "101", "111", "100", "100"],
	"L": ["100", "100", "100", "100", "111"],
	"C": ["111", "100", "100", "100", "111"],
	"K": ["101", "101", "110", "101", "101"],
	"E": ["111", "100", "110", "100", "111"],
	"D": ["110", "101", "101", "101", "110"],
	"N": ["111", "101", "101", "101", "101"],
}

@export var size := Vector2(128, 328):
	set(value):
		size = value
		queue_redraw()

var squads: Array = [0]
var colors: Array = [Color.WHITE]
var states := {}
var opened := false
## False once the level casts its shadow with its walls'
## (BraidLevel.light_walls).
var own_shadow := true:
	set(value):
		own_shadow = value
		queue_redraw()


func _ready() -> void:
	z_index = -8
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func set_squads(squad_list: Array, color_list: Array) -> void:
	squads = squad_list.duplicate()
	colors = color_list.duplicate()
	queue_redraw()


func set_lights(new_states: Dictionary) -> void:
	states = new_states.duplicate()
	queue_redraw()


func open() -> void:
	opened = true
	queue_redraw()


func unlocked() -> bool:
	for squad in squads:
		if states.get(squad, Light.WAITING) == Light.WAITING:
			return false
	return true


func plate_rect() -> Rect2:
	return Rect2(position + Vector2(-PLATE_SIZE.x - PLATE_GAP, (size.y - PLATE_SIZE.y) / 2.0), PLATE_SIZE)


func _draw() -> void:
	_draw_plate(plate_rect().position - position)
	var mid := size.y / 2.0
	if own_shadow:
		draw_rect(Rect2(Vector2(4, 6), size), ActTheme.grade(SHADOW))
	draw_texture_rect_region(ActTheme.environment("roof", ROOF), Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(0, mid), Vector2(size.x, size.y - mid)), ActTheme.grade(HALF_SHADE))
	draw_rect(Rect2(Vector2.ZERO, size), ActTheme.grade(EAVE), false, 2.0)

	var door := Vector2(6, 40)
	var front := Rect2(Vector2(-2, mid - door.y / 2.0), door)
	var back := Rect2(Vector2(size.x - door.x + 2, mid - door.y / 2.0), door)
	for r in [front, back]:
		draw_rect(r, ActTheme.grade(DOOR_OPEN if opened else DOOR))
		draw_rect(r, ActTheme.grade(BOARD_EDGE), false, 1.0)

	var tile := _sign().get_size()
	var left := (size.x - tile.x * SIGN_TILES) / 2.0
	var board := _draw_sign(Vector2(left, mid - 64.0), 2)
	_draw_text("SHOP", board.get_center(), 4, ActTheme.grade(LETTERS))

	# Smaller, to fit its six letters.
	if opened:
		var closed := _draw_sign(Vector2(left, mid + 14.0), 2)
		_draw_text("CLOSED", closed.get_center(), 3, NEON_CLOSED, true)
		return
	var lights := squads.size() if squads.size() > 1 else 0
	var plaque := _draw_sign(Vector2(left, mid + 14.0), 3 if lights > 0 else 2)
	var word_y := plaque.position.y + 22.0 if lights > 0 else plaque.get_center().y
	_draw_text("OPEN", Vector2(plaque.get_center().x, word_y), 4, NEON, true)
	var spacing := 20.0
	var lx := plaque.get_center().x - spacing * (lights - 1) / 2.0
	for k in lights:
		var at := Vector2(lx + k * spacing, plaque.end.y - 20.0)
		var state: int = states.get(squads[k], Light.WAITING)
		var lit: Color = GREY if state == Light.OUT else (GREEN if state == Light.ON_PLATE else RED)
		if state != Light.OUT:
			draw_circle(at, 8.0, Color(lit, 0.3))
		draw_circle(at, 6.0, colors[k] if k < colors.size() else Color.WHITE)
		draw_circle(at, 4.0, lit)
		draw_rect(Rect2(at + Vector2(-2, -3), Vector2(2, 2)), Color(1, 1, 1, 0.6))


func _draw_sign(at: Vector2, rows: int) -> Rect2:
	var board_tile := _sign()
	var r := Rect2(at, board_tile.get_size() * Vector2(SIGN_TILES, rows))
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), ActTheme.grade(SHADOW))
	draw_texture_rect(board_tile, r, true)
	return r


func _sign() -> Texture2D:
	return ActTheme.environment("store-sign", SIGN)


func _draw_plate(at: Vector2) -> void:
	var r := Rect2(at, PLATE_SIZE)
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), ActTheme.grade(SHADOW))
	draw_texture_rect_region(ActTheme.environment("store-mat", MAT), r, Rect2(Vector2.ZERO, r.size))
	draw_rect(r, ActTheme.grade(BOARD_EDGE), false, 1.0)


func _draw_text(text: String, center: Vector2, dot_size: int, color: Color, neon := false) -> void:
	var advance := 4 * dot_size
	var width := text.length() * advance - dot_size
	var origin := (center - Vector2(width, 5 * dot_size) / 2.0).round()
	var dots: Array[Rect2] = []
	for i in text.length():
		var glyph: Array = GLYPHS.get(text[i], [])
		for gy in glyph.size():
			var line: String = glyph[gy]
			for gx in line.length():
				if line[gx] == "1":
					dots.append(Rect2(origin + Vector2(i * advance + gx * dot_size, gy * dot_size),
						Vector2(dot_size, dot_size)))
	if neon:  # The glow first, so it never covers a neighbouring dot.
		for dot in dots:
			draw_rect(dot.grow(2.0), Color(color, 0.12))
	for dot in dots:
		draw_rect(dot, color)
	if neon and dot_size > 2:
		var hot := color.lerp(Color.WHITE, 0.65)
		var taken := {}
		for dot in dots:
			taken[dot.position] = true
		for dot in dots:
			var core := dot.grow(-1.0)
			if taken.has(dot.position + Vector2(dot_size, 0)):
				core.size.x += dot_size
			draw_rect(core, hot)
			if taken.has(dot.position + Vector2(0, dot_size)):
				draw_rect(Rect2(core.position, Vector2(dot_size - 2.0, dot_size * 2.0 - 2.0)), hot)
