@tool
extends Node2D

const TEXTURE := preload("res://assets/siege/build-plate-1.png")


func _draw() -> void:
	var cell := Vector2.ONE * TEXTURE.get_width()
	draw_texture_rect_region(TEXTURE, Rect2(-cell / 2.0, cell), Rect2(Vector2.ZERO, cell))
