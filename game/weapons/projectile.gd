extends Node2D

const SPEED := 560.0
const LIFETIME := 0.75
const SIZE := Vector2(6, 2)
const DAMAGE := 10
const BossBody := preload("res://game/bosses/boss_body.gd")
const MAX_HITS_PER_FRAME := 16

var direction := Vector2.RIGHT
var damage := DAMAGE
var knockback := 0.0
var lifetime := LIFETIME
var speed := SPEED
var size := SIZE
var shooter: Node = null
var from_equipment := false
## Bosses always stop it.
var overkill := false
var cosmetic := false
var cosmetic_bounds := Rect2()
var trigger_pull := -1
var bounces := 0
var source_kind := ""
var enemies_hit := 0
var boss_hit := false

var _age := 0.0
var _sweep_shape: RectangleShape2D
var _sweep_query: PhysicsShapeQueryParameters2D


func _ready() -> void:
	add_to_group("projectiles")
	rotation = direction.angle()
	z_index = 10


func _physics_process(delta: float) -> void:
	var from := global_position
	var to := from + direction * speed * delta

	for _i in MAX_HITS_PER_FRAME:
		var enemy := _find_hit(from, to)
		if not enemy:
			break
		if cosmetic:
			queue_free()
			return
		count_hit(enemy)
		HitContext.push(&"shot", self)
		DamageStats.push(damage_kind())
		var left := deal_overkill(enemy, damage, shooter, direction * knockback, global_position,
			from_equipment)
		DamageStats.pop()
		HitContext.pop()
		if not overkill or left <= 0:
			queue_free()
			return
		# A killed enemy leaves the "enemies" group at once, so the next
		# _find_hit skips it and finds whatever is behind it.
		damage = left

	global_position = to
	_age += delta
	if _age >= lifetime or (cosmetic_bounds.has_area() and not cosmetic_bounds.has_point(to)):
		queue_free()


func count_hit(enemy: Node) -> void:
	if enemy is BossBody:
		boss_hit = true
	else:
		enemies_hit += 1


func damage_kind() -> StringName:
	return DamageStats.EQUIPMENT if from_equipment or source_kind != "" else DamageStats.GUN


## Another squad's enemy goes by the health its owner last reported: when our hit
## should kill it the shot flies on, and its owner's game decides.
static func deal_overkill(enemy: Node, amount: int, source: Node, push: Vector2, at: Vector2,
		by_equipment := false) -> int:
	var needed := -1
	if not enemy is BossBody and enemy.has_method("damage_to_kill"):
		needed = enemy.damage_to_kill()
	BossBody.deal(enemy, amount, source, push, at, by_equipment)
	if needed < 0 or not is_instance_valid(enemy) or enemy.damage_to_kill() != 0:
		return 0
	return maxi(amount - needed, 0)


func enemy_between(from: Vector2, to: Vector2) -> Node:
	return _find_hit(from, to)


func on_wall(_at: Vector2, _normal: Vector2) -> bool:
	return false


## Sweeps the full rectangle along this frame's path, so fast shots can't skip
## past an enemy between frames, shots that start inside an enemy still hit (a
## ray cast would ignore a shape it starts inside), and glancing shots hit
## wherever the visible rectangle overlaps.
func _find_hit(from: Vector2, to: Vector2) -> Node:
	var best: Node = null
	var best_dist := INF
	for result in get_world_2d().direct_space_state.intersect_shape(_sweep(from, to)):
		var collider: Node2D = result.collider
		if not (collider.is_in_group("enemies") and collider.has_method("take_damage")):
			continue
		var d := from.distance_squared_to(collider.global_position)
		if d < best_dist:
			best_dist = d
			best = collider
	return best


## One query object per shot, reused every frame.
func _sweep(from: Vector2, to: Vector2) -> PhysicsShapeQueryParameters2D:
	if _sweep_query == null:
		_sweep_shape = RectangleShape2D.new()
		_sweep_query = PhysicsShapeQueryParameters2D.new()
		_sweep_query.shape = _sweep_shape
		_sweep_query.collision_mask = PhysicsLayers.ENEMIES
	_sweep_shape.size = Vector2(from.distance_to(to) + size.x, size.y)
	_sweep_query.transform = Transform2D(direction.angle(), (from + to) / 2.0)
	return _sweep_query


func _draw() -> void:
	draw_rect(Rect2(-size / 2.0, size), Color.WHITE)
