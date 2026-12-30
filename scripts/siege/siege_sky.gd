extends CanvasLayer

const TEXTURE := preload("res://assets/siege/skybox-1.png")
const FOLLOW := 0.12
const HAZE := Color(0.55, 0.72, 0.85, 0.35)

var camera: Camera2D
var _picture := Node2D.new()


func _ready() -> void:
	layer = -1
	process_priority = 100  # After the camera has moved.
	_picture.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_picture.draw.connect(_draw_picture)
	add_child(_picture)


func _process(_delta: float) -> void:
	_picture.queue_redraw()


# In screen space, so zooming out leaves it alone too: that's what makes it
# look far below.
func _draw_picture() -> void:
	var view := Vector2(get_viewport().size)
	var texel := view.y / Global.PIXEL_ART_RESOLUTION.y
	var seen := view / texel
	var tile := TEXTURE.get_size()
	var from := camera.get_screen_center_position() * FOLLOW - seen / 2.0
	_picture.draw_texture_rect_region(TEXTURE, Rect2(Vector2.ZERO, view), Rect2(from.posmodv(tile), seen))
	_picture.draw_rect(Rect2(Vector2.ZERO, view), HAZE)
