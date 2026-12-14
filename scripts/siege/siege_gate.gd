extends "res://scripts/siege/siege_structure.gd"
## A squad gate across a Siege lane's hub end (scripts/siege/siege_game.gd).
## Players walk through it; enemies must break it to reach the hub and the
## crystal. Broken, it's an open gateway (no collision, drawn as stumps)
## until the next build phase rebuilds it. Repaired by holding X, like a
## defense.

## The lane it belongs to.
var lane := 0
## Its squad's colour (bars and the health bar's outline).
var tint := Color(0.9, 0.75, 0.3)

const POST := Color(0.3, 0.24, 0.18)


func _init() -> void:
	kind = "gate"
	solid = true
	want = 0.0
	max_hp = SiegeTuning.GATE_HP
	hp = max_hp


## Broken: enemies walk through until it's rebuilt.
func set_broken(broken: bool) -> void:
	collision_layer = 0 if broken else PhysicsLayers.BARRICADES
	if not broken:
		hp = max_hp


func _draw() -> void:
	var horizontal := size.x > size.y
	var length := size.x if horizontal else size.y
	var across := size.y if horizontal else size.x
	var posts := int(length / 16.0) + 1
	var frac := float(hp) / float(maxi(max_hp, 1))
	for i in posts:
		var t := -length / 2.0 + i * (length / float(posts - 1))
		var p := Vector2(t, 0) if horizontal else Vector2(0, t)
		var post_size := Vector2(4, across + 2) if horizontal else Vector2(across + 2, 4)
		draw_rect(Rect2(p - post_size / 2.0, post_size), POST.darkened(0.5 if is_dead() else 0.0))
		if is_dead():
			continue
	if is_dead():
		return
	# Bars between the posts, in the squad's colour, fading as it weakens.
	var bar := _flash_color(tint.lerp(Color(0.5, 0.2, 0.2), 1.0 - frac))
	for k in [-0.25, 0.25]:
		var off: float = across * k
		if horizontal:
			draw_rect(Rect2(-length / 2.0, off - 1.5, length, 3), bar)
		else:
			draw_rect(Rect2(off - 1.5, -length / 2.0, 3, length), bar)
	_draw_hp_bar()
