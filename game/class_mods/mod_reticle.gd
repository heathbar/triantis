extends Node2D
## A marked enemy's reticle.
## (The Class Mod effects node puts it on: mod_fx_core.gd mark().)

var _t := 0.0


func _ready() -> void:
	z_index = 15


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := 11.0 + sin(_t * 8.0)
	var c := Color(1.0, 0.35, 0.35, 0.9)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, c, 1.0)
	for k in 4:
		var d := Vector2.from_angle(k * PI / 2.0)
		draw_line(d * (r - 3.0), d * (r + 3.0), c, 1.0)
