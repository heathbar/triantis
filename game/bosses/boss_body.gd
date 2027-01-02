extends StaticBody2D
## Where a hit came from matters to some bosses (the Lighthouse's armoured
## front), so damage dealers call BossBody.deal() instead of take_damage().
## Anything else calling take_damage still works; the position is then guessed
## from the knockback or the source.

const HIT_FLASH := 0.12
const OVAL_POINTS := 20

var boss: Node2D
var part := 0
var radius := 30.0
var box_size := Vector2.ZERO
## `radius` is still its rough size, for anything that only knows circles.
var oval := Vector2.ZERO
var contact_damage := 2
var blocks_shots := false
var painter := Callable()
var flash := 0.0
var dormant := false:
	set(value):
		dormant = value
		_apply_state()
var age := 0.0


static func deal(enemy: Node, amount: int, source: Node, knockback: Vector2, at: Vector2,
		from_equipment := false) -> void:
	if enemy.has_method("boss_hit"):
		enemy.boss_hit(amount, source, at, from_equipment)
	else:
		enemy.take_damage(amount, source, knockback)


func _ready() -> void:
	z_as_relative = false
	z_index = 0
	collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	if box_size != Vector2.ZERO:
		var rect := RectangleShape2D.new()
		rect.size = box_size * 0.9
		shape.shape = rect
	elif oval != Vector2.ZERO:
		var poly := ConvexPolygonShape2D.new()
		var points := PackedVector2Array()
		for i in OVAL_POINTS:
			points.append(Vector2.from_angle(i * TAU / OVAL_POINTS) * oval * 0.9)
		poly.points = points
		shape.shape = poly
	else:
		var circle := CircleShape2D.new()
		circle.radius = radius * 0.9
		shape.shape = circle
	add_child(shape)
	_apply_state()


func _apply_state() -> void:
	if not is_inside_tree():
		return
	if dormant:
		collision_layer = 0
		remove_from_group("enemies")
	else:
		collision_layer = PhysicsLayers.ENEMIES | PhysicsLayers.ENEMY_SOLIDS
		add_to_group("enemies")


func _physics_process(delta: float) -> void:
	age += delta
	flash = maxf(flash - delta, 0.0)
	queue_redraw()


func is_dead() -> bool:
	return dormant or not is_instance_valid(boss)


func half_extent(towards := Vector2.ZERO) -> float:
	if oval != Vector2.ZERO and towards != Vector2.ZERO:
		var d := towards.normalized().rotated(-global_rotation)
		return 1.0 / sqrt(pow(d.x / oval.x, 2.0) + pow(d.y / oval.y, 2.0))
	return radius * 0.85


func boss_hit(amount: int, source: Node, at: Vector2, from_equipment := false) -> void:
	if is_dead() or amount <= 0:
		return
	flash = HIT_FLASH
	boss.on_body_hit(self, amount, source, at, from_equipment)


func take_damage(amount: int, source: Node = null, knockback := Vector2.ZERO) -> void:
	var at := global_position
	if knockback != Vector2.ZERO:
		at = global_position - knockback.normalized() * radius
	elif is_instance_valid(source) and source is Node2D:
		at = (source as Node2D).global_position
	# Only players' own guns and swings go through deal(): anything else
	# counts as equipment.
	boss_hit(amount, source, at, true)


func apply_slow(mult: float, seconds: float) -> void:
	if not is_dead():
		boss.on_body_slow(self, mult, seconds)


func apply_pull(pull: Vector2) -> void:
	if not is_dead():
		boss.on_body_pull(self, pull)


func apply_knockback(_knockback: Vector2) -> void:
	pass  # Far too heavy.


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
