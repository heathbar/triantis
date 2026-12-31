extends Control
## The resource symbol: assets/misc/resource.png (an 8 x 8 pixel blue dot
## with a white rim), the same art as the pickups in the world
## (game/items/resource_pickup.gd). COLOR is the colour resource numbers are
## written in (the dot's blue).

const COLOR := Color(0.08, 0.3, 0.8)
const TEXTURE := preload("res://assets/misc/resource.png")

## What's drawn: another currency's icon has its own 8 x 8 art (Siege's build
## points: game/siege/bp_icon.gd).
var art: Texture2D = TEXTURE
## Width of the icon in UI pixels, snapped to a whole multiple of the art's
## size so its pixels stay square and even.
var icon_size := 40.0


## `dot_diameter`: roughly how big the icon should be (it is snapped up or
## down to a multiple of the art's 8 pixels, and never smaller than 8 x 2).
func _init(dot_diameter: float = 30.0) -> void:
	# The old drawn dot added a white rim around this diameter.
	var wanted := dot_diameter + maxf(roundf(dot_diameter * 0.13), 2.0) * 2.0
	var pixels := float(TEXTURE.get_width())
	icon_size = maxf(roundf(wanted / pixels), 2.0) * pixels
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2.ONE * icon_size


func _draw() -> void:
	draw_texture_rect(art, Rect2((size - Vector2.ONE * icon_size) / 2.0, Vector2.ONE * icon_size), false)


## The resource art, `diameter` pixels across, centred on `center`.
static func draw_dot(canvas: CanvasItem, center: Vector2, diameter: float) -> void:
	canvas.draw_texture_rect(TEXTURE, Rect2(center - Vector2.ONE * diameter / 2.0, Vector2.ONE * diameter), false)
