@tool
extends Node2D
## A Braid checkpoint, drawn: the shop the lane runs into at the end of each
## segment (game/braid/braid_level.gd puts one across every lane, over the
## solid gate block that stops players walking past it).
##
## Seen from above: a building (its roof, roof-1.png) with a SHOP sign, a front
## door on the left with a welcome mat (store-mat-1.png, the checkpoint plate)
## in front of it, and a back door on the right that squads leave by after the
## shop. Both signs are the store-sign tile (assets/misc/store-sign.png, 24x24,
## or the act's own store-sign-1.png)
## tiled 4 wide: the SHOP sign 2 high with white letters; under it a neon OPEN
## sign, 2 high with one squad, 3 high with 2+ squads, when it also has an LED
## per squad under the word (ringed in the squad's colour): red while none of
## that squad is on its plate, green once one of them is, grey if the squad is
## down (it doesn't hold anyone up). Once squads have been through and left
## by the back door (open()), it's a red neon CLOSED sign, 2 high, no LEDs. braid_game.gd decides the lights (the host does, in a
## squads game, so every lane shows the same) and sets them with set_lights.
##
## In an act with a colour grade (ActTheme.GRADES) the colours drawn here go
## through it, so the building matches the act's art; the neon and the LEDs
## don't (they're lights, and the LEDs are signals).
##
## The node's position is the building's top-left corner; it is `size` big.
## The plate is outside it, to its left (plate_rect).

## The building's roof and the door mat, tiled.
const ROOF := preload("res://assets/meadow/environment/roof-1.png")
const MAT := preload("res://assets/meadow/environment/store-mat-1.png")
## Both signs' background, tiled SIGN_TILES wide (the act's store-sign-1.png
## replaces it, when it has one).
const SIGN := preload("res://assets/misc/store-sign.png")
const SIGN_TILES := 4
## Act-themed replacements for ROOF and MAT, when the act has them.
const ActTheme := preload("res://game/visuals/act_theme.gd")

## Light states (set_lights): nobody on the plate, someone on it, squad down.
enum Light { WAITING, ON_PLATE, OUT }

const PLATE_SIZE := Vector2(48, 96)
## The plate stands this far out from the front wall.
const PLATE_GAP := 4.0

const EAVE := Color(0.22, 0.12, 0.1)
const SHADOW := Color(0, 0, 0, 0.3)
## Darkens the building's bottom half (the old roof's slopes were 0.62 / 0.48 red).
const HALF_SHADE := Color(0, 0, 0, 0.5)
const BOARD_EDGE := Color(0.24, 0.15, 0.08)
const LETTERS := Color.WHITE
## The OPEN sign's neon tube (its hot centre is this, lightened).
const NEON := Color(1.0, 0.22, 0.45)
## The CLOSED sign's neon.
const NEON_CLOSED := Color(1.0, 0.22, 0.12)
const DOOR := Color(0.36, 0.24, 0.14)
const DOOR_OPEN := Color(0.08, 0.06, 0.05)
const RED := Color(0.95, 0.2, 0.15)
const GREEN := Color(0.3, 1.0, 0.35)
const GREY := Color(0.4, 0.4, 0.42)

## 3x5 pixel letters, rows top to bottom.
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

## The squads with a light, in order, and their colours.
var squads: Array = [0]
var colors: Array = [Color.WHITE]
## {squad: Light}; squads not in it are WAITING.
var states := {}
## Squads have been through: the doors stand open and the lights are off.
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


## Which squads get a light (and their colours).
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


## Every squad on its plate (or down).
func unlocked() -> bool:
	for squad in squads:
		if states.get(squad, Light.WAITING) == Light.WAITING:
			return false
	return true


## The checkpoint plate, relative to the building's parent.
func plate_rect() -> Rect2:
	return Rect2(position + Vector2(-PLATE_SIZE.x - PLATE_GAP, (size.y - PLATE_SIZE.y) / 2.0), PLATE_SIZE)


func _draw() -> void:
	_draw_plate(plate_rect().position - position)
	var mid := size.y / 2.0
	# Shadow, then the building's roof with a dark edge.
	if own_shadow:
		draw_rect(Rect2(Vector2(4, 6), size), ActTheme.grade(SHADOW))
	draw_texture_rect_region(ActTheme.environment("roof", ROOF), Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
	# The bottom half in shade (as the old roof's far slope was).
	draw_rect(Rect2(Vector2(0, mid), Vector2(size.x, size.y - mid)), ActTheme.grade(HALF_SHADE))
	draw_rect(Rect2(Vector2.ZERO, size), ActTheme.grade(EAVE), false, 2.0)

	# Front door (left) and back door (right): squads go in the front and
	# leave by the back.
	var door := Vector2(6, 40)
	var front := Rect2(Vector2(-2, mid - door.y / 2.0), door)
	var back := Rect2(Vector2(size.x - door.x + 2, mid - door.y / 2.0), door)
	for r in [front, back]:
		draw_rect(r, ActTheme.grade(DOOR_OPEN if opened else DOOR))
		draw_rect(r, ActTheme.grade(BOARD_EDGE), false, 1.0)

	# The SHOP sign.
	var tile := _sign().get_size()
	var left := (size.x - tile.x * SIGN_TILES) / 2.0
	var board := _draw_sign(Vector2(left, mid - 64.0), 2)
	_draw_text("SHOP", board.get_center(), 4, ActTheme.grade(LETTERS))

	# Squads have left: CLOSED (smaller, to fit its six letters).
	if opened:
		var closed := _draw_sign(Vector2(left, mid + 14.0), 2)
		_draw_text("CLOSED", closed.get_center(), 3, NEON_CLOSED, true)
		return
	# The OPEN sign: a neon word, and an LED per squad under it when there's
	# more than one squad.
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


## A sign: the store-sign tile, SIGN_TILES wide and `rows` high, top-left at
## `at`, on a drop shadow. Returns its rectangle.
func _draw_sign(at: Vector2, rows: int) -> Rect2:
	var board_tile := _sign()
	var r := Rect2(at, board_tile.get_size() * Vector2(SIGN_TILES, rows))
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), ActTheme.grade(SHADOW))
	draw_texture_rect(board_tile, r, true)
	return r


## The sign board tile: the act's own, or the shared one.
func _sign() -> Texture2D:
	return ActTheme.environment("store-sign", SIGN)


## The welcome mat: the act's store-mat texture tiled (top-left at `at`).
func _draw_plate(at: Vector2) -> void:
	var r := Rect2(at, PLATE_SIZE)
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), ActTheme.grade(SHADOW))
	draw_texture_rect_region(ActTheme.environment("store-mat", MAT), r, Rect2(Vector2.ZERO, r.size))
	draw_rect(r, ActTheme.grade(BOARD_EDGE), false, 1.0)


## `text` in GLYPHS letters `scale` px per dot, centred on `center`. `neon`
## draws it as a lit tube: a glow round each dot and a hot centre.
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
		# The tube's hot centre runs on through to the next dot right and down.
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
