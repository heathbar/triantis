class_name UiFonts
## The game's Pixel Operator fonts (assets/ui/pixel_operator), one place to pick
## them from.
##
## Regular is the default everywhere: the project's custom font
## (gui/theme/custom_font) and the menu theme's default font, so every Label,
## draw_string and ThemeDB.fallback_font uses it without asking. Bold is for
## buttons (menu theme) and headings: anything at HEADING_SIZE or bigger.
##
## The "8" cuts are drawn on an 8-pixel grid: use them for small text in the
## 640x360 world, at exactly WORLD_SMALL (8) so each font pixel is one world
## pixel. Bigger world text uses the regular cuts at WORLD_LARGE (16).

const REGULAR: Font = preload("res://assets/ui/pixel_operator/PixelOperator.ttf")
const BOLD: Font = preload("res://assets/ui/pixel_operator/PixelOperator-Bold.ttf")
const SMALL: Font = preload("res://assets/ui/pixel_operator/PixelOperator8.ttf")
const SMALL_BOLD: Font = preload("res://assets/ui/pixel_operator/PixelOperator8-Bold.ttf")

## UI text this size or bigger (titles, banners, big counters) is bold.
const HEADING_SIZE := 96

## World text sizes, in world pixels: the fonts' native grids.
const WORLD_SMALL := 8
const WORLD_LARGE := 16


## The font for UI text of `font_size`: bold for headings, regular otherwise.
static func for_size(font_size: int) -> Font:
	return BOLD if font_size >= HEADING_SIZE else REGULAR


## Sets `control`'s font size and the matching font (see for_size).
static func apply(control: Control, font_size: int) -> void:
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_font_override("font", for_size(font_size))


## A centred Label in the font for `font_size` (or `font`, if given), coloured
## `color`, with a black outline `outline` pixels wide. outline -1 keeps the
## theme's outline; 0 turns it off. Most screens build their text with this.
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
