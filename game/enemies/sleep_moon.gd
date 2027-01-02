extends Node2D
## A plain Node2D, not a Sprite2D, so enemy code that looks through its sprites
## (hit flash, tints) leaves it alone.

const EliteCrown := preload("res://game/enemies/elite_crown.gd")
const GAP := 2.0
const BOB_HEIGHT := 1.0
const BOB_PERIOD := 2.2
const FILL := Color(1.0, 0.93, 0.55)
const SHADE := Color(0.86, 0.7, 0.3)
const OUTLINE := Color(0.13, 0.1, 0.22)
const ART := [
	"..###..",
	".##+...",
	"##+....",
	"##+....",
	"##+....",
	".##+...",
	"..###..",
]

static var _texture: Texture2D

var _top := NAN
var _time := randf() * BOB_PERIOD


func _ready() -> void:
	z_index = 2
	if _texture == null:
		_texture = _make_texture()


func _process(delta: float) -> void:
	var enemy := get_parent() as Node2D
	if enemy == null:
		return
	if is_nan(_top):
		_top = EliteCrown._sprite_top(enemy)
		for child in enemy.get_children():
			if child is EliteCrown:
				_top -= EliteCrown.GAP + EliteCrown.TEXTURE.get_height()
	_time += delta
	var bob := roundf(sin(_time * TAU / BOB_PERIOD) * BOB_HEIGHT)
	var lift := _top - GAP - _texture.get_height() / 2.0 + bob
	var size := enemy.scale.abs()
	scale = Vector2(1.0 / maxf(size.x, 0.01), 1.0 / maxf(size.y, 0.01))
	# Mirrored enemies (facing left) would mirror it too: undo that.
	if enemy.scale.x < 0.0:
		scale.x = -scale.x
	position = Vector2(0.0, lift * scale.y)


func _draw() -> void:
	draw_texture(_texture, (-_texture.get_size() / 2.0).floor())


static func _make_texture() -> Texture2D:
	var h := ART.size()
	var w: int = ART[0].length()
	var image := Image.create_empty(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h:
		var row: String = ART[y]
		for x in w:
			if row[x] == ".":
				continue
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if image.get_pixel(x + 1 + ox, y + 1 + oy).a == 0.0:
						image.set_pixel(x + 1 + ox, y + 1 + oy, OUTLINE)
	for y in h:
		var row: String = ART[y]
		for x in w:
			if row[x] != ".":
				image.set_pixel(x + 1, y + 1, FILL if row[x] == "#" else SHADE)
	return ImageTexture.create_from_image(image)
