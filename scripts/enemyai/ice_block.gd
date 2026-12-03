extends Node2D
## The ice cube a frozen enemy sits in (the Freeze Ray: ChasesPlayer adds it
## while the enemy is slowed to 0, and frees it when the freeze wears off).
## Drawn over the enemy's art, centred on it: SMALL for small enemies, BIG
## for any whose art is over BIG_FROM pixels on its longer side. It needn't
## fit exactly; the art is see-through, so the enemy shows inside.
##
## A child of the enemy, so it scales with it (elites are scaled up) and
## fades with it. A plain Node2D, not a Sprite2D, so enemy code that looks
## through its sprites (hit flash, tints) leaves it alone.

const EliteCrown := preload("res://scripts/enemyai/elite_crown.gd")
const SMALL := preload("res://assets/misc/ice-cube-24.png")
const BIG := preload("res://assets/misc/ice-cube-48.png")
## Art longer than this (screen pixels, on its longer side) gets BIG.
const BIG_FROM := 30.0

## Texture -> the rectangle of its opaque pixels (measured once each).
static var _used := {}

var _texture: Texture2D
## Centre of the enemy's art, in the enemy's own (unscaled) coordinates.
var _centre := Vector2.ZERO


func _ready() -> void:
	z_index = 1  # (over the enemy's own sprites)
	var enemy := get_parent() as Node2D
	var art := _art_rect(enemy) if enemy else Rect2()
	if not art.has_area():
		var half: float = enemy.call("half_extent") if enemy and enemy.has_method("half_extent") else 8.0
		art = Rect2(-half, -half, half * 2.0, half * 2.0)
	var on_screen := art.size * (enemy.scale.abs() if enemy else Vector2.ONE)
	_texture = BIG if maxf(on_screen.x, on_screen.y) > BIG_FROM else SMALL
	_centre = art.get_center()


func _draw() -> void:
	draw_texture(_texture, (_centre - _texture.get_size() / 2.0).round())


## The box round the opaque pixels of all of the enemy's visible sprites
## (and its colour rectangles), in its own coordinates (empty if it has
## none). Sprites drawn from part of their texture (the sprayer's stream)
## are effects, not the enemy, and don't count.
static func _art_rect(enemy: Node2D) -> Rect2:
	var to_enemy := enemy.get_global_transform().affine_inverse()
	var box := Rect2()
	for node in enemy.find_children("*", "CanvasItem", true, false):
		if not (node as CanvasItem).visible:
			continue
		var rect := EliteCrown._local_rect(node)
		if node is Sprite2D:
			rect = _opaque_rect(node as Sprite2D)
		if not rect.has_area():
			continue
		var xf: Transform2D = to_enemy * (node as CanvasItem).get_global_transform()
		var r := xf * rect
		box = r if not box.has_area() else box.merge(r)
	return box


## `sprite`'s rectangle shrunk to its texture's opaque pixels.
static func _opaque_rect(sprite: Sprite2D) -> Rect2:
	var rect := sprite.get_rect()
	var tex := sprite.texture
	if tex == null or sprite.region_enabled:
		return Rect2()
	if sprite.hframes * sprite.vframes != 1:
		return rect
	if not _used.has(tex):
		var image := tex.get_image()
		if image and image.is_compressed():
			image.decompress()
		_used[tex] = image.get_used_rect() if image else Rect2i(Vector2i.ZERO, tex.get_size())
	var used := Rect2(_used[tex])
	if sprite.flip_h:
		used.position.x = rect.size.x - used.end.x
	if sprite.flip_v:
		used.position.y = rect.size.y - used.end.y
	return Rect2(rect.position + used.position, used.size)
