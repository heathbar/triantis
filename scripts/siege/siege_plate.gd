extends Node2D

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const TEXTURE := preload("res://assets/siege/build-plate-1.png")
const LIT_TEXTURE := preload("res://assets/siege/build-plate-lit-1.png")
const LEVEL_TEXTURES := [
	preload("res://assets/siege/build-plate-level-1.png"),
	preload("res://assets/siege/build-plate-level-2.png"),
	preload("res://assets/siege/build-plate-level-3.png"),
]

var lane := 0
var defense: Node = null:
	set(value):
		defense = value
		queue_redraw()
var user: Node = null
var lit := false:
	set(value):
		if lit != value:
			lit = value
			queue_redraw()


func _ready() -> void:
	z_index = -3  # Under the traps.


func rect() -> Rect2:
	return Rect2(global_position - Vector2.ONE * SiegeTuning.FOOTPRINT / 2.0, Vector2.ONE * SiegeTuning.FOOTPRINT)


func edge_distance(at: Vector2) -> float:
	var r := rect()
	return at.distance_to(at.clamp(r.position, r.end))


func texture() -> Texture2D:
	if defense != null and not defense.rubble:
		return LEVEL_TEXTURES[defense.level - 1]
	return LIT_TEXTURE if lit else TEXTURE


func _draw() -> void:
	_draw_row(self, texture(), 0)


## A defense draws this over its shadow, which would put the light out.
static func draw_level_light(canvas: CanvasItem, level: int) -> void:
	_draw_row(canvas, LEVEL_TEXTURES[level - 1], 1)


static func _draw_row(canvas: CanvasItem, from: Texture2D, row: int) -> void:
	var cell := Vector2.ONE * from.get_width()
	canvas.draw_texture_rect_region(from, Rect2(-cell / 2.0, cell), Rect2(Vector2(0.0, row * cell.y), cell))
