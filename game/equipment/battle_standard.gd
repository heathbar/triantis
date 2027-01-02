extends Deployable

const POLE := preload("res://assets/weapons/equipment/standard_pole.png")
const CLOTH := preload("res://assets/weapons/equipment/standard_cloth.png")
const FRAMES := 4
const FRAME_TIME := 0.14
const POLE_FOOT := Vector2(4, 40)
const CLOTH_AT := Vector2(6, 4)
const FEET := Vector2(0, 10)
const PLANT_TIME := 0.18
# Handed out every frame, so this is only how long it lingers past the edge.
const BOOST_SECS := 0.3


func _ghost_tick(delta: float) -> void:
	_tick(delta)


func _tick(_delta: float) -> void:
	var points := {"fire_rate": int(stats["fire_rate"]), "armor": int(stats["armor"])}
	for player: Node2D in get_tree().get_nodes_in_group("players"):
		if not player is Player or global_position.distance_to(player.global_position) > stats["radius"]:
			continue
		if player.game and player.game.class_mod_fx:
			# One kind of boost however many flags there are: they don't add up.
			player.game.class_mod_fx.boost_points(player, "battle_standard", points, BOOST_SECS)
	queue_redraw()


func _draw() -> void:
	var color := owner_color()
	var radius: float = stats.get("radius", 0.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.05 + 0.02 * sin(_age * 3.0)))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(color, 0.55), 1.0)
	draw_time_ring(radius - 3.0, Color(1, 1, 1, 0.5), 1.0)
	var drop := -10.0 * (1.0 - minf(_age / PLANT_TIME, 1.0))
	var corner := (FEET - POLE_FOOT + Vector2(0, drop)).round()
	draw_circle(FEET, 4.0, Color(0, 0, 0, 0.25))
	var size := CLOTH.get_size() / Vector2(FRAMES, 1)
	var frame := int(_age / FRAME_TIME) % FRAMES
	draw_texture_rect_region(CLOTH, Rect2(corner + CLOTH_AT, size),
		Rect2(Vector2(frame * size.x, 0), size), color.lerp(Color.WHITE, 0.1))
	draw_texture(POLE, corner)
