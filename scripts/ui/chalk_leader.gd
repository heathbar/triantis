extends Control
## Chalk dot leaders, like a menu board's: a dotted line from the end of a
## shop row's name to its price (scripts/ui/shop.gd). Lies over the name
## label (`label`), filling it, and dots the space the text leaves; nothing
## for centred text (the READY row) or when there's no room for a few dots.
##
## Dots are one chalk texel (TEXEL, as the shop art in chalk_style.gd) on
## the text's baseline, every third texel, each a little fainter or
## stronger, like chalk-soft's strokes.
##
## `struck` (a SOLD row): no leaders; a quick chalk line through the name
## instead, rising a texel along its length like a hand's.

const TEXEL := 5.0
const GAP := 16.0
## Fewer than this many dots' worth of room: no leader at all.
const MIN_DOTS := 3
const COLOR := Color(0.93, 0.93, 0.88)

var label: Label
var struck := false:
	set(value):
		if struck != value:
			struck = value
			queue_redraw()

var _drawn_text := ""


func _init(for_label: Label) -> void:
	label = for_label
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Names change on every refresh without a signal: redraw when the text does.
func _process(_delta: float) -> void:
	if label.text != _drawn_text:
		queue_redraw()


func _draw() -> void:
	_drawn_text = label.text
	if label.text.is_empty() or label.horizontal_alignment != HORIZONTAL_ALIGNMENT_LEFT:
		return
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := global_position
	if struck:
		_draw_strike(minf(text_width, size.x), font.get_ascent(font_size), origin)
		return
	var start := text_width + GAP
	var end := size.x - GAP * 0.5
	var step := TEXEL * 3.0
	# On the shop art's texel grid, so the dots line up with the chalk rules.
	var y := snappedf(origin.y + font.get_ascent(font_size) - TEXEL, TEXEL) - origin.y
	var x := ceilf((origin.x + start) / step) * step - origin.x
	if end - x < step * MIN_DOTS:
		return
	while x + TEXEL <= end:
		var n := absf(sin((x + origin.x) * 12.9898 + y * 78.233) * 43758.5453)
		draw_rect(Rect2(x, y, TEXEL, TEXEL), Color(COLOR, lerpf(0.55, 0.95, n - floorf(n))))
		x += step


## A line of chalk through the text (`width` wide, `ascent` its cap top to
## baseline): a texel thick, a texel past each end, stepping up a texel
## halfway; a few faint skips.
func _draw_strike(width: float, ascent: float, origin: Vector2) -> void:
	var y := snappedf(origin.y + ascent * 0.62, TEXEL) - origin.y
	var x := snappedf(origin.x - TEXEL, TEXEL) - origin.x
	var end := width + TEXEL
	var half := x + (end - x) * 0.5
	while x + TEXEL <= end + 0.01:
		var n := absf(sin((x + origin.x) * 7.31 + y * 3.17) * 24634.6345)
		n -= floorf(n)
		var alpha := 0.45 if n > 0.86 else lerpf(0.78, 0.95, n)
		draw_rect(Rect2(x, y - (TEXEL if x >= half else 0.0), TEXEL, TEXEL), Color(COLOR, alpha))
		x += TEXEL
