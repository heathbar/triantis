extends RefCounted
## Looks save their fronts up and draw them in finish(), so they're on top of
## every fill. This plain murk is what every look falls back to when its art is
## missing.

const ActTheme := preload("res://game/visuals/act_theme.gd")

const BODY := Color(0.16, 0.06, 0.22, 0.92)
const FRONT := Color(0.55, 0.25, 0.75, 0.95)
const FOAM := Color(0.85, 0.6, 1.0, 0.9)
const BODY_TINT := Color(1, 1, 1, 0.94)

var tide: Node2D
var time := 0.0
## So things left behind by the front can stay put in the world as it moves on.
var speed := 0.0


func _init(on: Node2D) -> void:
	tide = on


func load_art() -> bool:
	return true


func begin(t: float, front_speed: float) -> void:
	time = t
	speed = front_speed


func edge_steps() -> int:
	return 24


func bulge(y: float) -> float:
	return sin(y * 0.045 + time * 2.2) * 5.0 + sin(y * 0.11 - time * 3.1) * 3.0


func fill(points: PackedVector2Array) -> void:
	tide.draw_colored_polygon(points, BODY)


func front(edge: PackedVector2Array, forward: Vector2, _key: int) -> void:
	if edge.size() == 2:
		tide.draw_line(edge[0], edge[1], FRONT, 8.0)
		tide.draw_line(edge[0], edge[1], FOAM, 2.0)
		return
	var glow := edge.duplicate()
	for i in range(edge.size() - 1, -1, -1):
		glow.append(edge[i] - forward * 10.0)
	tide.draw_colored_polygon(glow, FRONT)
	tide.draw_polyline(edge, FOAM, 2.0)


func finish() -> void:
	pass


static func art(role: String, variant := 1) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for texture: Texture2D in ActTheme.optional_environment_options(role, variant):
		out.append(texture)
	return out


func textured(points: PackedVector2Array, texture: Texture2D, color: Color,
		shift := Vector2.ZERO) -> void:
	tide.draw_colored_polygon(points, color, world_uvs(points, texture, shift), texture)


## Wrapped to near 0 first: far-out UVs smear on the mobile renderer.
static func world_uvs(points: PackedVector2Array, texture: Texture2D,
		shift := Vector2.ZERO) -> PackedVector2Array:
	var size := texture.get_size()
	var origin := ((points[0] - shift) / size).floor() * size
	var uvs := PackedVector2Array()
	uvs.resize(points.size())
	for i in points.size():
		uvs[i] = (points[i] - shift - origin) / size
	return uvs


func band(edge: PackedVector2Array, offset: Vector2, color: Color, texture: Texture2D = null,
		shift := Vector2.ZERO) -> void:
	var points := edge.duplicate()
	var colors := PackedColorArray()
	colors.resize(edge.size() * 2)
	var clear := Color(color, 0.0)
	for i in edge.size():
		colors[i] = color
		colors[edge.size() + i] = clear
	for i in range(edge.size() - 1, -1, -1):
		points.append(edge[i] + offset)
	if texture:
		tide.draw_polygon(points, colors, world_uvs(points, texture, shift), texture)
	else:
		tide.draw_polygon(points, colors)


func ribbon(edge: PackedVector2Array, forward: Vector2, back: float, ahead: float,
		texture: Texture2D, slide := 0.0, color := Color.WHITE) -> void:
	var period := float(texture.get_width())
	var behind := -forward * back
	var front_of := forward * ahead
	var colors := PackedColorArray([color, color, color, color])
	# Start the texture near 0 (see world_uvs), but in step with the slide.
	var u := fposmod(slide, period) / period
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		var u2 := u + a.distance_to(b) / period
		tide.draw_primitive(PackedVector2Array([a + behind, b + behind, b + front_of, a + front_of]),
			colors, PackedVector2Array([Vector2(u, 0), Vector2(u2, 0), Vector2(u2, 1), Vector2(u, 1)]),
			texture)
		u = u2


## It stays put along the lane as the front moves on.
func rising(textures: Array[Texture2D], at: Vector2, forward: Vector2, h: int, life: float,
		rise: float, alpha: float, lift := 0.0, color := Color.WHITE) -> void:
	if textures.is_empty():
		return
	life *= 0.8 + 0.4 * float((h >> 2) % 10) / 10.0
	var phase := fposmod(time / life + float((h >> 5) % 100) / 100.0, 1.0)
	var age := phase * life
	var tex := textures[clampi(int((1.0 - phase) * textures.size()), 0, textures.size() - 1)]
	var spot := at - forward * (speed * age + 10.0) + Vector2(sin(age * 1.6 + h) * 3.0,
		-lift - age * rise)
	color.a *= alpha * minf(phase * 5.0, 1.0) * (1.0 - phase)
	tide.draw_texture(tex, (spot - tex.get_size() / 2.0).floor(), color)


static func along(edge: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var next := gap * 0.5
	var walked := 0.0
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		var length := a.distance_to(b)
		while next <= walked + length:
			out.append(a.lerp(b, (next - walked) / length) if length > 0.0 else a)
			next += gap
		walked += length
	return out


static func hash_of(n: int) -> int:
	n = (n ^ (n >> 16)) * 0x45d9f3b
	n = (n ^ (n >> 16)) * 0x45d9f3b
	return (n ^ (n >> 16)) & 0x7fffffff
