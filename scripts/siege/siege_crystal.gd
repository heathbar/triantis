extends "res://scripts/siege/siege_structure.gd"
## The crystal in the middle of a Siege hub (scripts/siege/siege_game.gd).
## Every squad shares it; when it breaks the run is over. Enemies only reach
## it through a broken gate. Drawn as a big floating gem over a stone plinth.

const GEM := Color(0.45, 0.85, 1.0)
const GEM_DARK := Color(0.15, 0.4, 0.75)
const PLINTH := Color(0.32, 0.3, 0.34)


func _init() -> void:
	kind = "crystal"
	size = Vector2(40, 40)
	solid = true
	want = 0.0
	max_hp = SiegeTuning.CRYSTAL_HP
	hp = max_hp


func _draw() -> void:
	var r := SiegeTuning.CRYSTAL_RADIUS
	# Plinth.
	draw_rect(Rect2(-r, r * 0.35, r * 2.0, r * 0.65), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-r + 2, r * 0.2, r * 2.0 - 4, r * 0.6), PLINTH)
	draw_rect(Rect2(-r + 2, r * 0.2, r * 2.0 - 4, 2), PLINTH.lightened(0.25))
	# Glow, pulsing faster as it weakens.
	var frac := float(hp) / float(maxi(max_hp, 1))
	var pulse := 0.5 + 0.5 * sin(_age * lerpf(7.0, 2.0, frac))
	draw_circle(Vector2(0, -r * 0.4), r * (1.0 + 0.1 * pulse), Color(GEM, 0.12 + 0.1 * pulse))
	# The gem: a tall diamond, bobbing.
	var bob := sin(_age * 2.0) * 1.5 - r * 0.45
	var c := _flash_color(GEM if not is_dead() else GEM.darkened(0.7))
	var top := Vector2(0, -r * 1.25 + bob)
	var left := Vector2(-r * 0.55, bob)
	var right := Vector2(r * 0.55, bob)
	var bottom := Vector2(0, r * 0.7 + bob)
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), c)
	draw_colored_polygon(PackedVector2Array([top, Vector2(0, bob), bottom, left]), c.darkened(0.25))
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color.WHITE.lerp(c, 0.4), 1.0)
	draw_line(top, bottom, Color(1, 1, 1, 0.35), 1.0)
	# Cracks as it's hurt.
	if frac < 0.66:
		draw_line(Vector2(-3, bob - 6), Vector2(2, bob + 1), GEM_DARK, 1.0)
	if frac < 0.33:
		draw_line(Vector2(4, bob - 12), Vector2(-1, bob - 3), GEM_DARK, 1.0)
		draw_line(Vector2(-2, bob + 4), Vector2(3, bob + 10), GEM_DARK, 1.0)
