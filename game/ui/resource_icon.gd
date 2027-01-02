extends Control

const COLOR := Color(0.08, 0.3, 0.8)
const TEXTURE := preload("res://assets/misc/resource.png")

var art: Texture2D = TEXTURE
## Snapped to a whole multiple of the art's size, so its pixels stay square and
## even.
var icon_size := 40.0


func _init(dot_diameter: float = 30.0) -> void:
	# Room for the white rim round the dot.
	var wanted := dot_diameter + maxf(roundf(dot_diameter * 0.13), 2.0) * 2.0
	var pixels := float(TEXTURE.get_width())
	icon_size = maxf(roundf(wanted / pixels), 2.0) * pixels
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2.ONE * icon_size


func _draw() -> void:
	draw_texture_rect(art, Rect2((size - Vector2.ONE * icon_size) / 2.0, Vector2.ONE * icon_size), false)


static func draw_dot(canvas: CanvasItem, center: Vector2, diameter: float) -> void:
	canvas.draw_texture_rect(TEXTURE, Rect2(center - Vector2.ONE * diameter / 2.0, Vector2.ONE * diameter), false)
