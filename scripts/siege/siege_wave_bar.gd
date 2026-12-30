extends Control

const SIZE := Vector2(640, 30)
const EDGE := 5.0
const BACK := Color(0.05, 0.05, 0.08, 0.85)

var _share := 0.0
var _color := Color.WHITE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE + Vector2(0, 40)


func show_share(share: float, color: Color) -> void:
	share = clampf(share, 0.0, 1.0)
	if share == _share and color == _color:
		return
	_share = share
	_color = color
	queue_redraw()


func _draw() -> void:
	var bar := Rect2(((size - SIZE) / 2.0).round(), SIZE)
	draw_rect(bar.grow(EDGE), Color.BLACK)
	draw_rect(bar, BACK)
	var width := roundf(SIZE.x * _share)
	draw_rect(Rect2(bar.position, Vector2(width, SIZE.y)), _color)
	draw_rect(Rect2(bar.position, Vector2(width, roundf(SIZE.y * 0.3))), Color(1, 1, 1, 0.25))
