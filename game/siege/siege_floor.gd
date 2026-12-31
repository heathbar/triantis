@tool
extends Node2D

const TEXTURE := preload("res://assets/meadow/environment/background-1.png")
const EDGE := Color(1, 1, 1, 0.3)

@export var size := Vector2(320, 160):
	set(value):
		size = value
		queue_redraw()


func _ready() -> void:
	z_index = -1111  # Under the walls' shadows (braid_block.gd's SHADOW_Z).
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _draw() -> void:
	draw_texture_rect(TEXTURE, Rect2(Vector2.ZERO, size), true)
	draw_rect(Rect2(Vector2.ZERO, size), EDGE, false, 1.0)
