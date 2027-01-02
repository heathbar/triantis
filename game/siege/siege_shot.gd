extends "res://game/class_mods/mod_shot.gd"

const BALL_ART := "res://assets/siege/%s.png"
const BALL_FRAMES := 8
const BALL_GROUND := 32.0
const BALL_ROLL := 5.0
const FRAGMENT_SPEED := 260.0
const FRAGMENT_SHARE := 0.4

# Kept out of `fx`: with that set, the builder's own Class Mods would ride
# along on their towers' fire.
var burner: Node
var crowd: RefCounted
var defense: Node
var dot := {}
var pop := 0.0
var shove := 0.0
var drag := 1.0
var drag_secs := 0.0
var hops := 0.0
var fragments := 0
var fragment_reach := 0.0
var ball := ""
var on_kill := Callable()


func _init() -> void:
	from_equipment = true


func _land(enemy: Node) -> int:
	DamageStats.push(damage_kind(), _from())
	var left := _strike(enemy)
	DamageStats.pop()
	return left


# Its defense can be sold while it's in the air.
func _from() -> Node:
	return defense if is_instance_valid(defense) else null


func _strike(enemy: Node) -> int:
	var at: Vector2 = enemy.global_position
	var left := super._land(enemy)
	if not is_instance_valid(enemy) or enemy.is_dead():
		if on_kill.is_valid():
			on_kill.call(at)
	else:
		if burner and not dot.is_empty():
			burner.poison(enemy, maxf(damage * dot["dps"], 0.1), dot["secs"], 0.0, shooter, false, dot["kind"], 0.0,
				dot["stacks"])
		if drag_secs > 0.0:
			enemy.keep_slowed(drag, drag_secs)
		if shove > 0.0:
			# Light ones would fly right out of the lane.
			enemy.apply_knockback(direction * shove * minf(enemy.mass, 1.0))
	if hops > 0.0:
		_hop(at)
	return left


func _hop(at: Vector2) -> void:
	var next := _nearest_enemy(at, hops, _hit_ids)
	if next == null:
		pierce_left = 0
		return
	direction = at.direction_to(next.global_position)
	rotation = direction.angle()
	lifetime = hops * 1.2 / speed
	_age = 0.0


func _stop() -> void:
	if fragments > 0:
		_burst()
	if pop <= 0.0:
		return
	DamageStats.push(damage_kind(), _from())
	for enemy: Enemy in crowd.within(global_position, pop):
		enemy.take_damage(damage, shooter)
	DamageStats.pop()
	ModArt.play(get_parent(), "arcane_pop", global_position, POP_FRAME)


func _burst() -> void:
	for i in fragments:
		var shard: Node2D = get_script().new()
		shard.direction = Vector2.from_angle(rotation + TAU * (i + 0.5) / fragments)
		shard.damage = maxi(roundi(damage * FRAGMENT_SHARE), 1)
		shard.speed = FRAGMENT_SPEED
		shard.lifetime = fragment_reach / FRAGMENT_SPEED
		shard.size = Vector2(3, 2)
		shard.shooter = shooter
		shard.defense = _from()
		shard.crowd = crowd
		shard.is_shard = true
		shard.pierce_left = 1
		shard.modulate = modulate
		shard._hit_ids = _hit_ids.duplicate()
		shard.position = global_position
		get_parent().add_child(shard)
	ModArt.play(get_parent(), "flak_burst", global_position, 0.05)


func _physics_process(delta: float) -> void:
	if ball != "":
		queue_redraw()
	super(delta)


func _draw() -> void:
	if ball == "":
		super()
		return
	var sheet: Texture2D = load(BALL_ART % ball)
	var cell := sheet.get_size() / Vector2(BALL_FRAMES, 2)
	var frame := int(_age * speed / BALL_ROLL) % BALL_FRAMES
	draw_set_transform(Vector2.ZERO, -rotation)
	draw_texture_rect_region(sheet, Rect2(-Vector2(cell.x / 2.0, cell.y - BALL_GROUND), cell),
		Rect2(Vector2(frame * cell.x, 0.0), cell))
	draw_set_transform(Vector2.ZERO, 0.0)
