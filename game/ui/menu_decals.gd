extends Control
## The meadow's floor decals (weeds, flower patches, rocks, a puddle...)
## scattered over a menu's grass, as the Campaign's strips have them. Add it
## as a child of the grass TextureRect (attach()): it fills the grass and
## draws in the grass's own texels, so the decals come out at the in-game
## pixel size and scroll with it (the title screen's panning strip).
##
## Placement is a jittered grid: each CELL-texel square of the grass gets at
## most one decal, chosen from the square's coordinates and `layout_seed`, so
## the layout never changes when the window resizes or the strip pans, and
## decals never crowd each other. No art for a variant: it's skipped.

const ActTheme := preload("res://game/visuals/act_theme.gd")
## Grid square size, in texels (1 texel = 1 in-game pixel; a screen is
## about 640x360 of them).
const CELL := 128.0
## Chance a square has a decal: about 8 a screen.
const CHANCE := 0.6
## Keeps decal centres this far in from their square's edges, so neighbours
## stay apart.
const MARGIN := 28.0
## Decal variant -> weight. The colourful flower patches (6) and rocks (7)
## come up most, then the wildflowers and weeds.
const WEIGHTS := {1: 2, 2: 3, 3: 1, 4: 1, 5: 1, 6: 5, 7: 3}

## A different layout per menu screen.
var layout_seed := 0
## [[variant textures], ...] with each entry repeated by its weight.
var _pool: Array = []


## Adds decals over `grass` (a TextureRect drawn at the in-game pixel scale).
static func attach(grass: Control, layout_seed_value: int) -> Control:
	var decals: Control = new()
	decals.name = "Decals"
	decals.layout_seed = layout_seed_value
	grass.add_child(decals)
	return decals


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for variant: int in WEIGHTS:
		var options := ActTheme.theme_environment_options("meadow", "decal", variant)
		if options.is_empty():
			continue
		for i in WEIGHTS[variant]:
			_pool.append(options)
	resized.connect(queue_redraw)


func _draw() -> void:
	if _pool.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	for cy in range(0, ceili(size.y / CELL)):
		for cx in range(0, ceili(size.x / CELL)):
			rng.seed = hash([cx, cy, layout_seed])
			if rng.randf() > CHANCE:
				continue
			var options: Array = _pool[rng.randi() % _pool.size()]
			var tex: Texture2D = options[rng.randi() % options.size()]
			var centre := Vector2(cx, cy) * CELL + Vector2(rng.randf_range(MARGIN, CELL - MARGIN),
				rng.randf_range(MARGIN, CELL - MARGIN))
			var half := (tex.get_size() / 2.0).floor()
			if rng.randf() < 0.5:
				# Mirrored left to right, as the strips' flip_h does.
				draw_set_transform(centre.round(), 0.0, Vector2(-1, 1))
			else:
				draw_set_transform(centre.round())
			draw_texture(tex, -half)
	draw_set_transform(Vector2.ZERO)
