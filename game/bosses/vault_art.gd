extends RefCounted
## The Vault's look (game/bosses/vault.gd): the closed strongbox in its
## wall, and the walker it stands up into, from the sheet art
## (pixel-art/vault-boss/build.py draws it, pixel-art/robot/vault_hd.py fits it
## into its act). Its end is vault_wreck.gd.
##
## Their shadows are drawn apart from them (draw_shadow, paint_wall_shadow),
## so that they can go on the ground, under the players.

const Vault := preload("res://game/bosses/vault.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const BraidBlock := preload("res://game/braid/braid_block.gd")
const SunShadows := preload("res://game/visuals/sun_shadows.gd")

## Sheet art: strips of CELL-square frames, every one placed with ANCHOR on
## the body's centre (the middle of the box as it sits on the ground).
const CELL := 128.0
const ANCHOR := Vector2(64, 76)
const CLOSED_ART := preload("res://assets/robot/boss/vault_closed.png")
const RISE_ART := preload("res://assets/robot/boss/vault_rise.png")
## Walk and stand sheets: south, north, east, west.
const WALK_ART := [preload("res://assets/robot/boss/vault_walk_s.png"),
	preload("res://assets/robot/boss/vault_walk_n.png"),
	preload("res://assets/robot/boss/vault_walk_e.png"),
	preload("res://assets/robot/boss/vault_walk_w.png")]
const STAND_ART := [preload("res://assets/robot/boss/vault_stand_s.png"),
	preload("res://assets/robot/boss/vault_stand_n.png"),
	preload("res://assets/robot/boss/vault_stand_e.png"),
	preload("res://assets/robot/boss/vault_stand_w.png")]
## Every sheet's shadows, the same frames in the same order (one for the closed
## Vault: all its frames throw the same), SHADOW_CELL big, from SHADOW_TOP px
## down the art's. White: drawn in the act's shade.
const SHADOW_CELL := Vector2(148, 80)
const SHADOW_TOP := 66.0
const CLOSED_SHADOW := preload("res://assets/robot/boss/vault_closed_shadow.png")
const RISE_SHADOW := preload("res://assets/robot/boss/vault_rise_shadow.png")
const WALK_SHADOW := [preload("res://assets/robot/boss/vault_walk_s_shadow.png"),
	preload("res://assets/robot/boss/vault_walk_n_shadow.png"),
	preload("res://assets/robot/boss/vault_walk_e_shadow.png"),
	preload("res://assets/robot/boss/vault_walk_w_shadow.png")]
const STAND_SHADOW := [preload("res://assets/robot/boss/vault_stand_s_shadow.png"),
	preload("res://assets/robot/boss/vault_stand_n_shadow.png"),
	preload("res://assets/robot/boss/vault_stand_e_shadow.png"),
	preload("res://assets/robot/boss/vault_stand_w_shadow.png")]
## Seconds per closed-vault frame and per standing frame.
const CLOSED_FRAME := 0.16
const STAND_FRAME := 0.22
## The stand-up's frame lengths (ms; they add up to Vault.TRANSFORM_TIME).
const RISE_MS := [200, 130, 130, 130, 150, 150, 150, 150, 150, 200, 460]
const RISE_TOTAL := 2.0
## A hit tints it; winding up a charge brightens it.
const FLASH_TINT := Color(1.0, 0.55, 0.5)
const CHARGE_GLOW := Color(1.7, 1.7, 1.4)
## The shield round the standing walker while its drones fly.
const SHIELD_AT := Vector2(0, -12)
const SHIELD_RADIUS := 66.0
## The wall's tiles: the act's block-1 art (meadow's if it has none).
const BLOCK_ART := preload("res://assets/meadow/environment/block-1a.png")
## The next cell of it over, on each side.
const BESIDE := {SIDE_LEFT: Vector2i.LEFT, SIDE_TOP: Vector2i.UP, SIDE_RIGHT: Vector2i.RIGHT,
	SIDE_BOTTOM: Vector2i.DOWN}

## The shadow of a wall [this half size, risen this far (px of shadow)]:
## SunShadows.shade_rects (paint_wall_shadow).
static var _wall_shade := {}


## The Vault: the closed strongbox (sheet art, its wheel turning and its
## beacon going round) inside its wall (`wall` 0 sunk .. 1 up; `half` from
## its centre to its outside edge), with `station_art` in grid cell
## `station`. `hit` flashes it (or the wall) for a hit.
static func paint_vault(c: CanvasItem, age: float, wall: float, hit: bool,
		half := Vector2.ONE * Vault.WALL_CELL * 2.5, station := Vector2i(-1, -1),
		station_art: Texture2D = null) -> void:
	draw_cell(c, CLOSED_ART, int(age / CLOSED_FRAME) % 4, hit and wall <= 0.0)
	paint_wall(c, half, wall, hit, station, station_art)


## The wall round it: a ring of cells, each 2x2 of the act's block-1 tiles
## (the same mix the Campaign's walls use), with `station_art` (upright) in
## grid cell `station`, all sunk to `up` (0..1) of their size.
static func paint_wall(c: CanvasItem, half: Vector2, up: float, hit: bool,
		station := Vector2i(-1, -1), station_art: Texture2D = null) -> void:
	if up <= 0.0:
		return
	var options := ActTheme.environment_options("block", BLOCK_ART, 1)
	var tint := Color(1.0, 0.75, 0.7) if hit else Color.WHITE
	tint = tint.darkened(0.4 * (1.0 - up))
	var cells := Vector2i((half * 2.0 / Vault.WALL_CELL).round())
	var ring := wall_ring(cells)
	var tile := Vector2.ONE * Vault.WALL_TILE * up
	# Where each of the act's pictures goes: one after the other is quicker.
	var tiles := []
	for picture in options:
		tiles.append([])
	for cell: Vector2i in ring:
		var centre := Vault.cell_centre(cells, cell)
		if cell == station and station_art:
			var size := Vector2.ONE * Vault.WALL_CELL * up
			c.draw_texture_rect(station_art, Rect2(centre - size / 2.0, size), false, tint)
			continue
		for a in 2:
			for b in 2:
				var at := centre + (Vector2(a, b) - Vector2.ONE * 0.5) * Vault.WALL_TILE
				tiles[posmod(hash(cell * 2 + Vector2i(a, b)), options.size())].append(
					Rect2(at - tile / 2.0, tile))
	for i in options.size():
		for place: Rect2 in tiles[i]:
			c.draw_texture_rect(options[i], place, false, tint)
	if up < 1.0:
		return
	# All the way up: lit and shaded like the act's other walls.
	var edge: Array[Vector2] = [Vector2(0.0, Vault.WALL_CELL)]
	for cell: Vector2i in ring:
		if cell == station and station_art:
			continue
		var open := {}
		for side: Side in BESIDE:
			open[side] = [] if ring.has(cell + BESIDE[side]) else edge
		var size := Vector2.ONE * Vault.WALL_CELL
		BraidBlock.paint_stone(c, Rect2(Vault.cell_centre(cells, cell) - size / 2.0, size), open, tint)


## The cells of the wall round a box `cells` across and down (a set).
static func wall_ring(cells: Vector2i) -> Dictionary:
	var ring := {}
	for i in cells.x:
		for j in cells.y:
			if i == 0 or j == 0 or i == cells.x - 1 or j == cells.y - 1:
				ring[Vector2i(i, j)] = true
	return ring


## The shadow of that wall: the one the act's other walls have
## (game/visuals/sun_shadows.gd), growing as it rises.
static func paint_wall_shadow(c: CanvasItem, half: Vector2, up: float) -> void:
	if up <= 0.0:
		return
	var reach := roundi(SunShadows.STONE_REACH * up)
	var key := [half, reach]
	if not _wall_shade.has(key):
		var outer := Rect2(-half, half * 2.0)
		var inner := outer.grow(-Vault.WALL_CELL)
		_wall_shade[key] = SunShadows.shade_rects([
			[Rect2(outer.position, Vector2(outer.size.x, Vault.WALL_CELL)), reach],
			[Rect2(outer.position.x, inner.end.y, outer.size.x, Vault.WALL_CELL), reach],
			[Rect2(outer.position.x, inner.position.y, Vault.WALL_CELL, inner.size.y), reach],
			[Rect2(inner.end.x, inner.position.y, Vault.WALL_CELL, inner.size.y), reach],
		], Rect2i(outer.grow(reach)))
	for part: Array in _wall_shade[key]:
		c.draw_rect(part[0], Color(ActTheme.shadow_ink(), part[1] * up))


## Which frame the walker shows: [its sheet, that sheet's shadows, the frame's
## number]. `since` is seconds since it started getting up (-1 before that):
## the stand-up sheet plays first (the door blown off, legs growing out of its
## sides, then it pushes itself up). Then it walks while `moving`, one frame per
## Vault.WALK_STEP of `stride` (pixels walked, held back to WALK_FPS /
## SPRINT_FPS), or stands breathing, facing `face` (the nearest of the four
## sheets' ways).
static func walker_frame(age: float, face: Vector2, stride: float, since: float, moving: bool) -> Array:
	if since < RISE_TOTAL:
		var t := maxf(since, 0.0)
		var frame := 0
		while frame < RISE_MS.size() - 1 and t >= RISE_MS[frame] / 1000.0:
			t -= RISE_MS[frame] / 1000.0
			frame += 1
		return [RISE_ART, RISE_SHADOW, frame]
	var side := 0  # south
	if absf(face.x) > absf(face.y):
		side = 2 if face.x > 0.0 else 3
	elif face.y < 0.0:
		side = 1
	if moving:
		return [WALK_ART[side], WALK_SHADOW[side], posmod(int(stride / Vault.WALK_STEP), 8)]
	return [STAND_ART[side], STAND_SHADOW[side], int(age / STAND_FRAME) % 4]


## The walker, showing `frame` (walker_frame). A faint shield shows while its
## drones fly. `glow` brightens it (winding up a charge).
static func paint_walker(c: CanvasItem, age: float, frame: Array, armoured: bool, hit: bool, glow := false) -> void:
	draw_cell(c, frame[0], frame[2], hit, glow)
	if armoured:
		var pulse := 0.5 + 0.2 * sin(age * 4.0)
		c.draw_circle(SHIELD_AT, SHIELD_RADIUS, Color(Vault.SHIELD, 0.08 * pulse))
		c.draw_arc(SHIELD_AT, SHIELD_RADIUS, 0.0, TAU, 64, Color(Vault.SHIELD, 0.5 * pulse), 1.0)


## Frame `frame` of a strip of CELL-square frames, placed so the cell's
## ANCHOR lands on the body's centre; `hit` tints it, `glow` brightens it.
static func draw_cell(c: CanvasItem, sheet: Texture2D, frame: int, hit: bool,
		glow := false) -> void:
	var tint := FLASH_TINT if hit else (CHARGE_GLOW if glow else Color.WHITE)
	c.draw_texture_rect_region(sheet, Rect2(-ANCHOR, Vector2(CELL, CELL)),
		Rect2(frame * CELL, 0, CELL, CELL), tint)


## The shadow of frame `frame` of a sheet, from `sheet`, its shadows, where
## draw_cell puts the frame.
static func draw_shadow(c: CanvasItem, sheet: Texture2D, frame: int) -> void:
	c.draw_texture_rect_region(sheet, Rect2(Vector2(0.0, SHADOW_TOP) - ANCHOR, SHADOW_CELL),
		Rect2(Vector2(frame * SHADOW_CELL.x, 0.0), SHADOW_CELL), ActTheme.shadow_ink())
