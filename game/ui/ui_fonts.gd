class_name UiFonts
## The "8" cuts are drawn on an 8-pixel grid, so use them at exactly WORLD_SMALL
## in the 640x360 world: each font pixel is then one world pixel. Bigger world
## text uses the regular cuts at WORLD_LARGE.

const REGULAR: Font = preload("res://assets/ui/pixel_operator/PixelOperator.ttf")
const BOLD: Font = preload("res://assets/ui/pixel_operator/PixelOperator-Bold.ttf")
const SMALL: Font = preload("res://assets/ui/pixel_operator/PixelOperator8.ttf")
const SMALL_BOLD: Font = preload("res://assets/ui/pixel_operator/PixelOperator8-Bold.ttf")

const HEADING_SIZE := 96

const WORLD_SMALL := 8
const WORLD_LARGE := 16


static func for_size(font_size: int) -> Font:
	return BOLD if font_size >= HEADING_SIZE else REGULAR


static func apply(control: Control, font_size: int) -> void:
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_font_override("font", for_size(font_size))


static func label(text: String, color: Color, font_size: int, outline := -1, font: Font = null) -> Label:
	var made := Label.new()
	made.text = text
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	apply(made, font_size)
	if font:
		made.add_theme_font_override("font", font)
	made.add_theme_color_override("font_color", color)
	if outline >= 0:
		made.add_theme_color_override("font_outline_color", Color.BLACK)
		made.add_theme_constant_override("outline_size", outline)
	return made
