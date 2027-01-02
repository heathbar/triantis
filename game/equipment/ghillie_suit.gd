extends "res://game/equipment/invisibility_cloak.gd"

const LEAVES := preload("res://assets/weapons/equipment/ghillie_leaves.png")
const LEAVES_AT := Vector2(0, 1)
const LEAF_COLOR := Color(0.55, 0.8, 0.35)


func _ready() -> void:
	super()
	if not ghost and is_instance_valid(owner_player):
		owner_player.melee_swung.connect(expire)


func _draw() -> void:
	draw_centered(LEAVES, (LEAVES_AT + Vector2(0, 0.6 * sin(_shimmer * 2.5))).round(), Color(1, 1, 1, 0.8))
	draw_time_ring(RING_RADIUS + 6.0, LEAF_COLOR, 1.0)
