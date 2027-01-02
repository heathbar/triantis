extends Node2D
## Mirrors fire these too, so each squad's game hurts its own players.

const RADIUS := 3.0
const LIFETIME := 2.2
const PLAYER_HALF := Vector2(13.0, 12.0)
const FRAME_TIME := 0.1
## The light comes from the top left, so it's drawn upright whichever way it
## flies.
const ORB_FRAMES: Array[Texture2D] = [
	preload("res://assets/misc/shooter-orb-1.png"),
	preload("res://assets/misc/shooter-orb-2.png"),
	preload("res://assets/misc/shooter-orb-3.png"),
	preload("res://assets/misc/shooter-orb-4.png"),
	preload("res://assets/misc/shooter-orb-5.png"),
	preload("res://assets/misc/shooter-orb-6.png"),
]
const BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES | PhysicsLayers.BARRICADES

var direction := Vector2.RIGHT
var speed := 130.0
var damage := 1
var frames: Array = []

var _age := 0.0
## So an elite's fan of three doesn't pulse in step.
var _frame_start := 0


func _ready() -> void:
	add_to_group("enemy_bullets")
	z_index = 10
	_frame_start = randi() % ORB_FRAMES.size()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var from := global_position
	var to := from + direction * speed * delta
	var query := PhysicsRayQueryParameters2D.create(from, to, BLOCKERS)
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		to = wall.position
	for player: Node2D in get_tree().get_nodes_in_group("players"):
		if player is Player and _touches(player, to):
			player.hurt_by(damage, to)
			queue_free()
			return
	global_position = to
	if not wall.is_empty():
		var hit: Object = wall.get("collider")
		if hit != null and hit.has_method("bounce_bullet") and hit.bounce_bullet(self):
			pass  # Siege's Crystal Wall: it's on its way back.
		elif hit != null and hit.has_method("take_enemy_hit"):
			hit.take_enemy_hit(damage, to)
		queue_free()


func _touches(player: Node2D, at: Vector2) -> bool:
	var body := Rect2(player.global_position - PLAYER_HALF - Vector2(RADIUS, RADIUS),
			(PLAYER_HALF + Vector2(RADIUS, RADIUS)) * 2.0)
	return body.has_point(at)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var fade := clampf((LIFETIME - _age) / 0.3, 0.0, 1.0)
	var step := int(_age / FRAME_TIME)
	if frames.is_empty():
		var orb: Texture2D = ORB_FRAMES[(step + _frame_start) % ORB_FRAMES.size()]
		draw_texture(orb, -(orb.get_size() / 2.0).floor(), Color(1.0, 1.0, 1.0, fade))
		return
	var texture: Texture2D = frames[step % frames.size()]
	var size := texture.get_size()
	draw_set_transform(Vector2.ZERO, direction.angle(), Vector2.ONE)
	draw_texture(texture, -(size / 2.0).floor(), Color(1.0, 1.0, 1.0, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
