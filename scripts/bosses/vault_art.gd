extends RefCounted
## The Vault's look (scripts/bosses/vault.gd): the closed strongbox in its
## wall, and the walker it stands up into, from the sheet art
## (pixel-art/vault-boss/build.py makes it). Its end is vault_wreck.gd.

const Vault := preload("res://scripts/bosses/vault.gd")
const ActTheme := preload("res://scripts/act_theme.gd")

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
## Its floor shadow in a photo-real act: the Campaign walls' (braid_block.gd).
const WALL_SHADOW: Array = preload("res://scripts/braid/braid_block.gd").FLOOR_SHADOW
## The wall's outline (as the Campaign's walls have: scripts/braid/braid_block.gd).
const WALL_OUTLINE := Color(0.14, 0.13, 0.16)
const WALL_ROBOT_OUTLINE := Color8(0x26, 0x28, 0x54)


## The Vault: the closed strongbox (sheet art, its wheel turning and its
## beacon going round) inside its wall (`wall` 0 sunk .. 1 up; `half` from
## its centre to its outside edge), with `station_art` in grid cell
## `station`. `hit` flashes it (or the wall) for a hit. (`_aim` is unused
## now: the mortar points straight up.)
static func paint_vault(c: CanvasItem, age: float, _aim: Vector2, wall: float, hit: bool,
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
	if ActTheme.photo_real():
		# A soft floor shadow down and right of the ring (as the Campaign's
		# walls cast), fading in as it rises; no outline (see below).
		var ink := ActTheme.shadow_ink()
		var outer := Rect2(-half, half * 2.0)
		var inner := outer.grow(-Vault.WALL_CELL)
		var bands := [Rect2(outer.position, Vector2(outer.size.x, Vault.WALL_CELL)),
			Rect2(Vector2(outer.position.x, inner.end.y), Vector2(outer.size.x, Vault.WALL_CELL)),
			Rect2(Vector2(outer.position.x, inner.position.y), Vector2(Vault.WALL_CELL, inner.size.y)),
			Rect2(Vector2(inner.end.x, inner.position.y), Vector2(Vault.WALL_CELL, inner.size.y))]
		for step: Array in WALL_SHADOW:
			for band: Rect2 in bands:
				c.draw_rect(Rect2(band.position + step[0], band.size), Color(ink, step[1] * up))
	var cells := Vector2i((half * 2.0 / Vault.WALL_CELL).round())
	var tile := Vector2.ONE * Vault.WALL_TILE * up
	for i in cells.x:
		for j in cells.y:
			if i != 0 and j != 0 and i != cells.x - 1 and j != cells.y - 1:
				continue
			var centre := Vault.cell_centre(cells, Vector2i(i, j))
			if Vector2i(i, j) == station and station_art:
				var size := Vector2.ONE * Vault.WALL_CELL * up
				c.draw_texture_rect(station_art, Rect2(centre - size / 2.0, size), false, tint)
				continue
			for a in 2:
				for b in 2:
					var at := centre + (Vector2(a, b) - Vector2.ONE * 0.5) * Vault.WALL_TILE
					var texture: Texture2D = options[posmod(hash(Vector2i(i * 2 + a, j * 2 + b)),
						options.size())]
					c.draw_texture_rect(texture, Rect2(at - tile / 2.0, tile), false, tint)
	# The outline goes in a photo-real act, as the Campaign walls' does.
	if up >= 1.0 and not ActTheme.photo_real():
		var outline := WALL_ROBOT_OUTLINE if ActTheme.current == "robot" else WALL_OUTLINE
		c.draw_rect(Rect2(-half, half * 2.0), outline, false, 1.0)
		c.draw_rect(Rect2(-half, half * 2.0).grow(-Vault.WALL_CELL), outline, false, 1.0)


## The walker. `since` is seconds since it started getting up (-1 before
## that): the stand-up sheet plays first (the door blown off, legs growing
## out of its sides, then it pushes itself up). Then it walks while
## `moving`, one frame per Vault.WALK_STEP of `stride` (pixels walked, held back
## to WALK_FPS / SPRINT_FPS), or stands breathing, facing `face` (the nearest
## of the four sheets' ways). A faint shield shows while its drones fly.
## `glow` brightens it (winding up a charge).
static func paint_walker(c: CanvasItem, age: float, face: Vector2, stride: float, since: float,
		moving: bool, armoured: bool, hit: bool, glow := false) -> void:
	if since < RISE_TOTAL:
		var t := maxf(since, 0.0)
		var frame := 0
		while frame < RISE_MS.size() - 1 and t >= RISE_MS[frame] / 1000.0:
			t -= RISE_MS[frame] / 1000.0
			frame += 1
		draw_cell(c, RISE_ART, frame, hit)
	else:
		var sheets: Array = WALK_ART if moving else STAND_ART
		var side := 0  # south
		if absf(face.x) > absf(face.y):
			side = 2 if face.x > 0.0 else 3
		elif face.y < 0.0:
			side = 1
		var frame := posmod(int(stride / Vault.WALK_STEP), 8) if moving else int(age / STAND_FRAME) % 4
		draw_cell(c, sheets[side], frame, hit, glow)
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
