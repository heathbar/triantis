@tool
extends StaticBody2D
## A solid wall block in a Braid level piece (tiled with the act's block texture). Its top-left corner is
## at the node's position and it is `size` big. Players, enemies and shots
## can't pass it (BraidTuning.WALL_LAYER).
##
## In the editor: drag it to move it, set `size` in the inspector.
##
## `style`: "wall" (solid), "fence" (a pane in a fence between lanes, or a
## gun port under its turret: bodies can't pass, shots can,
## BraidTuning.FENCE_LAYER; drawn with the act's fence-1.png tiled from the
## block's top-left, or as a plain see-through pane if the act has none) or
## "seal" (a junction exit closed to this squad only: like a fence running up
## and down, or a force field in `tint` if the act has no fence art).
## A fence running up and down is drawn with the act's fence-side-1.png (the
## same fence seen from its end, so its posts stand up), or with fence-1.png
## turned 90 degrees clockwise if the act has none. If it's much slimmer than
## the block, it can stand on the act's fence-bed-1.png, which fills that.

const BraidTuning := preload("res://game/braid/braid_tuning.gd")

## The last-resort wall tile (the meadow's own lettered tiles are normally
## used: see ActTheme.environment_options), repeated on a world-aligned grid
## so the bricks line up across blocks that touch.
const TEXTURE := preload("res://assets/meadow/environment/block-1a.png")
## Lettered block art is mixed per cell of this size (TEXTURE's size).
const TILE := 24.0
## The act's own block texture replaces TEXTURE, when it has one.
const ActTheme := preload("res://game/visuals/act_theme.gd")
## Above the floor and its decals (-1111, -1110), under everything else.
const SHADOW_Z := -1105
## Every act is lit as one scene (ActTheme.SUNLIT), so a wall stands up out of
## the ground: the edges facing the sun (top, left) catch its light, the front
## along the bottom edge and the right side are in shade, and grass, seagrass
## or whatever else gathers there (the act's tuft-1.png) lies along its foot,
## only where no other wall, fence or shop stands against it (open_edges). Its
## shadow is game/visuals/sun_shadows.gd's, one for the whole level. Pictures
## (variants 2 and 3), fences and seals cast one each, made with their art
## (block-shadow-2a.png for block-2a.png, fence-shadow-1.png,
## fence-side-shadow-1.png). Fences only get that shadow, and grass along
## their foot, where ActTheme.SUNLIT has a "fence_foot" for them; what else
## differs from act to act is there too.
const SunShadows := preload("res://game/visuals/sun_shadows.gd")
## A fence's bed (fence-bed-1.png) casts one only as long as the stones round
## it are high: its rectangle at each offset, at that alpha.
const BED_SHADOW := [[Vector2(2, 2), 0.32], [Vector2(3, 3), 0.2]]
## Stone (an act can have its own: "stone" in ActTheme.SUNLIT): how strongly
## the edges facing the sun are lit ("top", "left") and the right side is
## shaded, how tall its front is (px) and how shaded. Optional: "cap", light on
## the whole top course, and "foot", more shade on the bottom one. No "front"
## where the act has a picture of it instead (block-front-1.png).
const STONE_LIGHT := {"front": 8.0, "front_shade": 0.46, "top": 0.26, "left": 0.18, "right": 0.3}
## The same for the act's own wall art (a hedge, a coral reef), which already
## rounds itself off, and whose sunny edge is drawn lit (wall-edge-1a.png ...):
## it only needs a little shade.
const HEDGE_LIGHT := {"front": 4.0, "front_shade": 0.24, "top": 0.0, "left": 0.0, "right": 0.16}
## wall-edge-1a.png ...: the upper rows of wall-1a.png ... for where they meet
## open ground: this many px past the wall, and down to here in it.
const EDGE_OVER := 3.0
const EDGE_JOIN := 8.0
## Grass tufts: tuft-1.png is a row of them, each rooted at the middle of its
## bottom edge. One every TUFT_STEP px or so along an edge, this often. The
## two flowering ones, at the end of the row, are picked one time in ten.
const TUFT := Vector2(16, 12)
const TUFT_STEP := 7.0
const TUFT_CHANCE := {SIDE_BOTTOM: 0.74, SIDE_LEFT: 0.4, SIDE_RIGHT: 0.4, SIDE_TOP: 0.45}
const TUFT_FLOWERS := 2
## Tufts on the sides away from the sun stand in the wall's shadow.
const TUFT_SHADE := Color(0.66, 0.7, 0.68)
## A fence's plain pane, in an act with no fence art.
const PANE := Color(0.55, 0.8, 1.0, 0.28)
const PANE_SHINE := Color(0.85, 0.95, 1.0, 0.6)

@export var size := Vector2(64, 64):
	set(value):
		size = value.max(Vector2(4, 4)).round()
		_update_shape()
		queue_redraw()
		_make_floor_shadow()

@export_enum("wall", "fence", "seal") var style: String = "wall":
	set(value):
		style = value
		_update_layer()
		queue_redraw()
		_make_floor_shadow()
## Which of the act's block textures a wall uses: 1 = block-1.png,
## 2 = block-2.png, 3 = block-3.png (assets/<theme>/environment; if lettered
## ones like block-1a.png .. block-1d.png exist, a random mix of those: one
## per 24px cell for variant 1, one per picture for variants 2 and 3). Only
## the look changes; a missing file falls back to the meadow's, then block-1.
## Variant 1 tiles on the world grid (bricks line up across blocks);
## variants 2 and 3 start at the block's own top-left corner (a picture,
## tiling right and down if the block is bigger than it).
## A `lane_wall` uses the act's wall art instead (wall-1.png, or lettered
## wall-1a.png ..., 64x16) when it has some: see _draw_wall_tiles.
@export_range(1, 3) var variant := 1:
	set(value):
		variant = value
		queue_redraw()
		_make_floor_shadow()
## A seal's colour.
@export var tint := Color(1, 1, 1)
## True for the walls the level builds round and between the lanes (set by
## braid_level.gd), not the blocks inside a strip or junction: these draw
## with the act's wall art when it has some.
var lane_wall := false

## The stretches of each edge with open ground beside them, by
## Side, as [Vector2(from, to), ...] px along it. Worked out for a whole
## level at once (SunShadows.light_walls); a block on its own, as in a strip
## open in the editor, has none, and all its edges count as open.
var open_edges := {}:
	set(value):
		open_edges = value
		queue_redraw()
		if _art_shadow:
			_art_shadow.queue_redraw()
## False in a level, which casts one shadow for all its walls
## (SunShadows.light_walls).
var own_shadow := true:
	set(value):
		if own_shadow != value:
			own_shadow = value
			_make_floor_shadow()

var _shape: CollisionShape2D
## What draws its shadow on the floor (_make_floor_shadow), if anything...
var _floor_shadow: Array[Node2D] = []
## ...and the one of them that draws it with the act's art.
var _art_shadow: ArtShadow


## A shadow drawn with the act's art (_draw_art_shadow), under everything
## else: `paint` draws it.
class ArtShadow extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _ready() -> void:
	collision_mask = 0
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# The tiling follows the world position, so redraw when the block moves.
	set_notify_transform(true)
	_update_layer()
	_update_shape()
	_make_floor_shadow()


## Gives it its shadow on the floor (again: the block has changed), if it
## casts its own.
func _make_floor_shadow() -> void:
	if not is_inside_tree():
		return
	for part in _floor_shadow:
		part.queue_free()
	_floor_shadow = []
	_art_shadow = null
	var bricks := style == "wall" and variant == 1
	if bricks and own_shadow:
		_floor_shadow = SunShadows.wall_shadows([[Rect2(Vector2.ZERO, size), shadow_reach()]],
			ActTheme.shadow_ink(), SHADOW_Z)
	if not bricks or _hedge():
		_art_shadow = ArtShadow.new()
		_art_shadow.paint = _draw_art_shadow
		_floor_shadow.append(_art_shadow)
	for part in _floor_shadow:
		part.z_as_relative = false
		part.z_index = SHADOW_Z
		# Built at run time, never saved into the scene.
		add_child(part, false, Node.INTERNAL_MODE_FRONT)


## How far its shadow reaches (px).
func shadow_reach() -> int:
	return SunShadows.HEDGE_REACH if _hedge() else SunShadows.STONE_REACH


## True if it's drawn with the act's wall art (wall-1.png), not its stones.
func _hedge() -> bool:
	return lane_wall and variant == 1 and not ActTheme.optional_environment_options("wall", 1).is_empty()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw()
		if _art_shadow:
			_art_shadow.queue_redraw()  # (which picture it is goes by where it is)


func _update_layer() -> void:
	collision_layer = BraidTuning.WALL_LAYER if style == "wall" else BraidTuning.FENCE_LAYER


func _update_shape() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		# Built at run time (and in the editor), never saved into the scene.
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = size / 2.0


## The block's rectangle in world space.
func world_rect() -> Rect2:
	return Rect2(global_position, size)


func _draw() -> void:
	if style == "fence":
		var pane := ActTheme.optional_environment("fence")
		if pane and size.y > size.x:
			# A pane in a wall running up and down (a vertical slice).
			_draw_fence_side(pane)
			return
		if pane:
			# A fence lower than its art (24 px, inside a strip) stands on its
			# bottom edge, its posts' tops above it. (With a "fence_foot" the
			# art's feet are cut off instead: its shadow and grass go by that.)
			var cut_off := ActTheme.sunlight().has("fence_foot")
			var above := 0.0 if cut_off else maxf(pane.get_height() - size.y, 0.0)
			# (And no more of it than there is: it would start again below.)
			var shown := Vector2(size.x, minf(size.y + above, pane.get_height()))
			draw_texture_rect_region(pane, Rect2(Vector2(0.0, -above), shown), Rect2(Vector2.ZERO, shown))
			_draw_tufts(SIDE_BOTTOM)
			return
		draw_rect(Rect2(Vector2.ZERO, size), PANE)
		draw_line(Vector2(2, size.y - 3), Vector2(minf(10.0, size.x), 3), PANE_SHINE, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), PANE_SHINE, false, 1.0)
		return
	if style == "seal":
		var art := ActTheme.optional_environment("fence")
		if art:
			_draw_fence_side(art)
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.25))
		var y := 2.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(tint, 0.6), 1.0)
			y += 6.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.9), false, 1.0)
		return
	var walls := ActTheme.optional_environment_options("wall", 1) if lane_wall and variant == 1 else []
	var options := ActTheme.environment_options("block", TEXTURE, variant)
	if variant == 1:
		_draw_tufts(SIDE_TOP)  # behind it: only their tips show over the edge
	if not walls.is_empty():
		_draw_wall_tiles(walls)
	elif variant != 1 and options.size() > 1:
		_draw_pictures(options)
	elif variant != 1:
		draw_texture_rect_region(options[0], Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
	elif options.size() == 1:
		# World-aligned, the offset wrapped into the texture (see _draw_tiles).
		var tex_size: Vector2 = options[0].get_size()
		var at := Vector2(fposmod(global_position.x, tex_size.x), fposmod(global_position.y, tex_size.y))
		draw_texture_rect_region(options[0], Rect2(Vector2.ZERO, size), Rect2(at, size))
	else:
		_draw_tiles(options)
	if variant != 1:
		return
	var whole := Rect2(Vector2.ZERO, size)
	var open := {}
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		open[side] = _open(side)
	if walls.is_empty():
		paint_stone(self, whole, open)
	else:
		_paint_light(self, whole, open, HEDGE_LIGHT)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_BOTTOM]:
		_draw_tufts(side)


## The open stretches of its `side` edge (see open_edges).
func _open(side: Side) -> Array:
	if open_edges.is_empty():
		return [Vector2(0.0, size.x if side == SIDE_TOP or side == SIDE_BOTTOM else size.y)]
	return open_edges.get(side, [])


## What makes stone tiles filling `rect` on `canvas` (a block's, or the
## Vault's wall's: game/bosses/vault_art.gd) stand up out of the ground: the
## light and shade along the `open` stretches of their edges (all four sides,
## each as in open_edges), and their front, if the act has a picture of it.
static func paint_stone(canvas: CanvasItem, rect: Rect2, open: Dictionary, tint_by := Color.WHITE) -> void:
	_paint_light(canvas, rect, open, ActTheme.sunlight().get("stone", STONE_LIGHT))
	_paint_front(canvas, rect, open[SIDE_BOTTOM], tint_by)


## Light and shade along the open edges, `amounts` strong (STONE_LIGHT,
## HEDGE_LIGHT).
static func _paint_light(canvas: CanvasItem, rect: Rect2, open: Dictionary, amounts: Dictionary) -> void:
	var ink := ActTheme.shadow_ink()
	var sun: Color = ActTheme.sunlight()["sun"]
	var course: float = ActTheme.sunlight()["course"]
	var at := rect.position
	var end := rect.end
	for s: Vector2 in open[SIDE_TOP]:
		canvas.draw_rect(Rect2(at.x + s.x, at.y, s.y - s.x, 1.0), Color(sun, amounts["top"]))
		if amounts.has("cap"):
			canvas.draw_rect(Rect2(at.x + s.x, at.y + 1.0, s.y - s.x, course - 2.0), Color(sun, amounts["cap"]))
	for s: Vector2 in open[SIDE_LEFT]:
		canvas.draw_rect(Rect2(at.x, at.y + s.x, 1.0, s.y - s.x), Color(sun, amounts["left"]))
	for s: Vector2 in open[SIDE_RIGHT]:
		canvas.draw_rect(Rect2(end.x - 2.0, at.y + s.x, 2.0, s.y - s.x), Color(ink, amounts["right"]))
	for s: Vector2 in open[SIDE_BOTTOM]:
		if amounts.has("front"):
			var front: float = minf(amounts["front"], rect.size.y / 2.0)
			canvas.draw_rect(Rect2(at.x + s.x, end.y - front, s.y - s.x, front), Color(ink, amounts["front_shade"]))
		if amounts.has("foot"):
			canvas.draw_rect(Rect2(at.x + s.x, end.y - course, s.y - s.x, course), Color(ink, amounts["foot"]))


## The front of a stone wall in an act that has a picture of it
## (block-front-1.png), over the foot of its tiles and in step with them, along
## the `open` stretches of its bottom edge. A low wall shows only the top of it.
static func _paint_front(canvas: CanvasItem, rect: Rect2, open: Array, tint_by: Color) -> void:
	var art := ActTheme.optional_environment("block-front")
	if art == null:
		return
	var tall := minf(art.get_height(), floorf(rect.size.y / 2.0))
	for s: Vector2 in open:
		var x := s.x
		while x < s.y:
			var from := fmod(x, art.get_width())
			var wide := minf(art.get_width() - from, s.y - x)
			canvas.draw_texture_rect_region(art, Rect2(rect.position.x + x, rect.end.y - tall, wide, tall),
				Rect2(from, 0.0, wide, tall), tint_by)
			x += wide


## Grass tufts along the open stretches of its `side` edge, by its world
## position (so the same for every player and on every redraw).
func _draw_tufts(side: Side) -> void:
	if style == "fence" and not ActTheme.sunlight().has("fence_foot"):
		return
	var art := ActTheme.optional_environment("tuft")
	if art == null:
		return
	var kinds := int(art.get_width() / TUFT.x)
	var flat := side == SIDE_TOP or side == SIDE_BOTTOM
	var origin := global_position.round()
	var start := origin.x if flat else origin.y
	var line := (origin.y if flat else origin.x) + (size.y if side == SIDE_BOTTOM else size.x if side == SIDE_RIGHT else 0.0)
	var shade := TUFT_SHADE if side == SIDE_BOTTOM or side == SIDE_RIGHT else Color.WHITE
	var foot: float = minf(size.y, ActTheme.sunlight()["fence_foot"]) if style == "fence" else size.y
	for s: Vector2 in _open(side):
		for k in range(floori((start + s.x) / TUFT_STEP), ceili((start + s.y) / TUFT_STEP)):
			var roll := absi(hash([k, line, side]))
			if roll % 100 >= TUFT_CHANCE[side] * 100.0:
				continue
			var along := k * TUFT_STEP + (roll >> 7) % 5 - start
			if along < s.x + 1.0 or along > s.y - 1.0:
				continue
			var kind := (roll >> 11) % (kinds - TUFT_FLOWERS)
			if (roll >> 17) % 10 == 0:
				kind = kinds - 1 - (roll >> 21) % TUFT_FLOWERS
			var off := (roll >> 14) % 3
			var root: Vector2
			match side:
				SIDE_BOTTOM: root = Vector2(along, foot + off)
				SIDE_TOP: root = Vector2(along, 3.0 + off)
				SIDE_LEFT: root = Vector2(1.0 - off, along)
				SIDE_RIGHT: root = Vector2(size.x + off - 1.0, along)
			draw_texture_rect_region(art, Rect2(root - Vector2(TUFT.x / 2.0, TUFT.y - 1.0), TUFT),
				Rect2(Vector2(kind * TUFT.x, 0.0), TUFT), shade)


## A fence running up and down (a vertical slice's pane, a seal): the act's
## fence-side-1.png, tiling down from the top, centred across the block (it
## may be wider than the block: it overhangs both sides). If the act has none,
## `front` (its fence-1.png) turned 90 degrees clockwise.
func _draw_fence_side(front: Texture2D) -> void:
	var art := ActTheme.optional_environment("fence-side")
	if art:
		_draw_fence_bed(art)
		var shown := Vector2(art.get_width(), size.y)
		draw_texture_rect_region(art, Rect2(Vector2(_side_left(art), 0.0), shown), Rect2(Vector2.ZERO, shown))
		return
	var across := front.get_size().y
	var turned := Rect2(0.0, 0.0, size.y, across)
	draw_set_transform(Vector2((size.x + across) / 2.0, 0.0), PI / 2.0)
	draw_texture_rect_region(front, turned, turned)
	draw_set_transform(Vector2.ZERO)


## What a fence running up and down stands on, if the act has it
## (fence-bed-1.png, 32 px wide, tiling down with `art`, its fence-side-1.png):
## exactly as wide as the block. A narrower one gets the bed's left and right
## edges, brought together in the middle, under the fence.
func _draw_fence_bed(art: Texture2D) -> void:
	var bed := ActTheme.optional_environment("fence-bed")
	if bed == null:
		return
	var left := ceilf(size.x / 2.0)
	var right := size.x - left
	draw_texture_rect_region(bed, Rect2(0.0, 0.0, left, size.y), Rect2(0.0, 0.0, left, size.y))
	draw_texture_rect_region(bed, Rect2(left, 0.0, right, size.y),
		Rect2(bed.get_width() - right, 0.0, right, size.y))
	# The fence's shadow on it. (On the ground beside it: _draw_art_shadow.)
	var shadow := ActTheme.optional_environment("fence-side-shadow")
	if shadow:
		draw_texture_rect_region(shadow, Rect2(Vector2.ZERO, size), Rect2(Vector2(-_side_left(art), 0.0), size))


## Where the left edge of `art` (fence-side-1.png) goes, from the block's.
func _side_left(art: Texture2D) -> float:
	return roundf((size.x - art.get_width()) / 2.0)


## The shadow of a picture block, a fence or a seal, or the leafy edge of a
## hedge's, on `canvas`.
func _draw_art_shadow(canvas: Node2D) -> void:
	if style == "wall" and variant == 1:
		_draw_hedge_shadow(canvas)
		return
	if style == "wall":
		var options := ActTheme.environment_options("block", TEXTURE, variant)
		for cell: Array in _picture_cells(options):
			var picture_shadow := ActTheme.companion(options[cell[0]], "block-shadow")
			if picture_shadow:
				canvas.draw_texture(picture_shadow, cell[1])
		return
	var art := ActTheme.optional_environment("fence")
	if art == null or not ActTheme.sunlight().has("fence_foot"):
		return
	if style == "seal" or size.y > size.x:
		var side := ActTheme.optional_environment("fence-side")
		var side_shadow := ActTheme.optional_environment("fence-side-shadow")
		if side and side_shadow:
			var shown := Vector2(side_shadow.get_width(), size.y)
			canvas.draw_texture_rect_region(side_shadow, Rect2(Vector2(_side_left(side), 0.0), shown),
				Rect2(Vector2.ZERO, shown))
		if side and ActTheme.optional_environment("fence-bed"):
			for step: Array in BED_SHADOW:
				canvas.draw_rect(Rect2(step[0], size), Color(ActTheme.shadow_ink(), step[1]))
		return
	var shadow := ActTheme.optional_environment("fence-shadow")
	if shadow == null:
		return
	# One for each length of fence art, from its feet (a low block cuts them
	# off). The last is cut where the fence ends.
	var foot: float = ActTheme.sunlight()["fence_foot"]
	var lift := minf(size.y, foot) - foot
	var x := 0.0
	while x < size.x:
		var whole := x + art.get_width() <= size.x
		var part := Rect2(Vector2.ZERO, Vector2(shadow.get_width() if whole else size.x - x, shadow.get_height()))
		canvas.draw_texture_rect_region(shadow, Rect2(Vector2(x, lift), part.size), part)
		x += art.get_width()


## A hedge's shadow ends in leaves, not a ruled line: wall-shadow-1.png along
## the far edge of it (SunShadows draws the rest), past its open side.
func _draw_hedge_shadow(canvas: Node2D) -> void:
	var art := ActTheme.optional_environment("wall-shadow")
	if art == null:
		return
	var turned := size.y > size.x
	var reach := float(shadow_reach())
	var start := roundf(global_position.y if turned else global_position.x)
	for s: Vector2 in _open(SIDE_RIGHT if turned else SIDE_BOTTOM):
		var along := s.x + reach
		while along < s.y + reach:
			var from := fposmod(start + along, art.get_width())
			var width := minf(art.get_width() - from, s.y + reach - along)
			_draw_wall_piece(canvas, art, Rect2(from, 0.0, width, art.get_height()), along,
				(size.x if turned else size.y) + reach - SunShadows.RIM, turned)
			along += width


## Lettered block art (block-1a.png, ...): each TILE-sized cell of the world
## grid the block covers gets its own pick, from the cell's coordinates, so
## the mix is stable across redraws and the same for every player. Each cell
## shows its texture's world-aligned part, so the art lines up as before.
## Only drawn when the block appears or moves, not every frame.
## Where the act's stones lie in courses (ActTheme.SUNLIT) the grid is nudged
## so those start at the block's own edges, whole stones all round, not cut
## through.
## One texture at a time: that's one draw call each.
func _draw_tiles(options: Array) -> void:
	var origin := global_position.round()
	var nudge := origin.posmod(ActTheme.sunlight()["course"])
	var rect := Rect2(origin - nudge, size)
	origin = rect.position
	var first := Vector2i((origin / TILE).floor())
	var last := Vector2i(((origin + size) / TILE).ceil())
	var cells := _by_pick(options.size())
	for cy in range(first.y, last.y):
		for cx in range(first.x, last.x):
			var cell := Rect2(Vector2(cx, cy) * TILE, Vector2(TILE, TILE)).intersection(rect)
			if cell.has_area():
				cells[posmod(hash(Vector2i(cx, cy)), options.size())].append(cell)
	for pick in options.size():
		var texture: Texture2D = options[pick]
		var tex_size := texture.get_size()
		for cell: Rect2 in cells[pick]:
			# The cell's part of the texture, wrapped back into it: far from
			# the origin, sampling at world coordinates (thousands of
			# texels out, left to texture repeat) smeared some cells.
			var src := Rect2(Vector2(fposmod(cell.position.x, tex_size.x), fposmod(cell.position.y, tex_size.y)),
				cell.size)
			draw_texture_rect_region(texture, Rect2(cell.position - origin, cell.size), src)


## An empty list for each of `count` textures, to sort what's drawn by which.
static func _by_pick(count: int) -> Array[Array]:
	var out: Array[Array] = []
	for i in count:
		out.append([])
	return out


## Wall art (wall-1a.png, ... 64x16): laid in rows as tall as the art from
## the block's top edge, so a 16px lane wall is exactly one row, with the
## columns on the world grid so the tiles carry on across blocks side by
## side. A block taller than it is wide (a wall running up and down) lays
## the art transposed (mirrored across its diagonal: the art's top edge on
## the left, its left end at the top), so the light baked into it still
## comes from the top left: columns from its left edge, rows on the world
## grid. Each tile is its own pick (from its world cell, so stable and the
## same for every player); the block's edges crop the last ones.
## The art's top edge has its own version for the stretches that meet open
## ground, if the act has it (EDGE_OVER): leaves, not a ruled line. One
## texture at a time: that's one draw call each.
func _draw_wall_tiles(options: Array) -> void:
	var art: Vector2 = options[0].get_size()
	var turned := size.y > size.x
	var origin := global_position.round()
	# Work in the art's own frame: `along` runs with the art's width.
	var length := size.y if turned else size.x
	var across := size.x if turned else size.y
	var start := origin.y if turned else origin.x  # world grid along the wall
	var first := floori(start / art.x)
	var last := ceili((start + length) / art.x)
	var rows := ceili(across / art.y)
	var open := _open(SIDE_LEFT if turned else SIDE_TOP)
	var pieces := _by_pick(options.size())  # [src, along, across] of each tile's art...
	var edge_pieces := _by_pick(options.size())  # ...and of its open edge's
	for row in rows:
		for col in range(first, last):
			var from := maxf(col * art.x, start) - start
			var to := minf((col + 1) * art.x, start + length) - start
			var thick := minf(art.y, across - row * art.y)
			if to <= from or thick <= 0.0:
				continue
			var pick := posmod(hash([col, row, origin.x if turned else origin.y]), options.size())
			var at := start - col * art.x  # (px along the wall -> px along the art)
			if row > 0 or open.is_empty() or ActTheme.companion(options[pick], "wall-edge") == null:
				pieces[pick].append([Rect2(from + at, 0.0, to - from, thick), from, row * art.y])
				continue
			pieces[pick].append([Rect2(from + at, EDGE_JOIN, to - from, thick - EDGE_JOIN), from, EDGE_JOIN])
			for part: Array in _split(from, to, open):
				var width: float = part[1] - part[0]
				if part[2]:
					edge_pieces[pick].append([Rect2(part[0] + at, 0.0, width, EDGE_OVER + EDGE_JOIN), part[0], -EDGE_OVER])
				else:
					pieces[pick].append([Rect2(part[0] + at, 0.0, width, EDGE_JOIN), part[0], 0.0])
	for pick in options.size():
		for p: Array in pieces[pick]:
			_draw_wall_piece(self, options[pick], p[0], p[1], p[2], turned)
	for pick in options.size():
		for p: Array in edge_pieces[pick]:
			_draw_wall_piece(self, ActTheme.companion(options[pick], "wall-edge"), p[0], p[1], p[2], turned)


## Draws `src` of a piece of wall art on `canvas` (this block, or its shadow),
## `along` px down the wall and `across` px over it (see _draw_wall_tiles).
func _draw_wall_piece(canvas: Node2D, texture: Texture2D, src: Rect2, along: float, across: float,
		turned: bool) -> void:
	if not turned:
		canvas.draw_texture_rect_region(texture, Rect2(Vector2(along, across), src.size), src)
		return
	# Transposed: the art's x runs down the wall, its y across it (top edge on
	# the left).
	canvas.draw_set_transform_matrix(Transform2D(Vector2(0, 1), Vector2(1, 0), Vector2(across, along)))
	canvas.draw_texture_rect_region(texture, Rect2(Vector2.ZERO, src.size), src)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## `from` to `to` cut up where the `open` stretches begin and end: [from, to,
## whether it's open] each.
static func _split(from: float, to: float, open: Array) -> Array:
	var out := []
	var at := from
	for s: Vector2 in open:
		var a := clampf(s.x, at, to)
		var b := clampf(s.y, at, to)
		if b <= a:
			continue
		if a > at:
			out.append([at, a, false])
		out.append([a, b, true])
		at = b
	if to > at:
		out.append([at, to, false])
	return out


## Lettered pictures (block-2a.png, block-3a.png, ...): laid out from the block's top-left
## in cells as big as the largest of them, each cell its own pick (from the
## block's position and the cell's, so stable and the same for every player).
## A picture smaller than the cell sits centred in it; the block's edges
## crop the last row and column.
func _draw_pictures(options: Array) -> void:
	var block := Rect2(Vector2.ZERO, size)
	for cell: Array in _picture_cells(options):
		var texture: Texture2D = options[cell[0]]
		var at: Vector2 = cell[1]
		var shown := Rect2(at, texture.get_size()).intersection(block)
		if shown.has_area():
			draw_texture_rect_region(texture, shown, Rect2(shown.position - at, shown.size))


## Which picture goes where (see _draw_pictures): [its number in `options`,
## its top-left corner] each.
func _picture_cells(options: Array) -> Array:
	var cell_size := Vector2.ZERO
	for texture: Texture2D in options:
		cell_size = cell_size.max(texture.get_size())
	var origin := Vector2i(global_position.round())
	var cells := Vector2i((size / cell_size).ceil())
	var out := []
	for cy in cells.y:
		for cx in cells.x:
			var pick := posmod(hash([origin, cx, cy]), options.size())
			var spare: Vector2 = cell_size - options[pick].get_size()
			out.append([pick, Vector2(cx, cy) * cell_size + (spare / 2.0).floor()])
	return out
