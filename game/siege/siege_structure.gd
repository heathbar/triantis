extends StaticBody2D

signal damaged(amount: int)
signal destroyed

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const HIT_FLASH := 0.15

var kind := ""
var max_hp := 100
var hp := 100
var size := Vector2(32, 32)
var solid := true
var game: Node
var invulnerable := false

var _flash := 0.0
var _contact_timer := 0.0
var _hurtbox: Area2D
var _age := 0.0


func _ready() -> void:
	add_to_group("siege_structures")
	add_to_group("blast_takers")
	collision_mask = 0
	collision_layer = PhysicsLayers.BARRICADES if solid else 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	add_child(shape)
	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = PhysicsLayers.ENEMIES
	_hurtbox.monitorable = false
	var touch := CollisionShape2D.new()
	var reach := RectangleShape2D.new()
	reach.size = size + Vector2(10, 10)
	touch.shape = reach
	_hurtbox.add_child(touch)
	add_child(_hurtbox)
	_contact_timer = randf() * SiegeTuning.CONTACT_TICK


func is_dead() -> bool:
	return hp <= 0


func rect() -> Rect2:
	return Rect2(global_position - size / 2.0, size)


func edge_distance(at: Vector2) -> float:
	var r := rect()
	return at.distance_to(at.clamp(r.position, r.end))


func _physics_process(delta: float) -> void:
	_age += delta
	_flash = maxf(_flash - delta, 0.0)
	if solid and not is_dead():
		_contact_timer -= delta
		if _contact_timer <= 0.0:
			_contact_timer = SiegeTuning.CONTACT_TICK
			_contact_wear()
	_tick(delta)
	queue_redraw()


func _tick(_delta: float) -> void:
	pass


func _contact_wear() -> void:
	var total := 0.0
	for body in _hurtbox.get_overlapping_bodies():
		if not body is Enemy or body.is_mirror or body.is_dead() or not _attacked_by(body) \
				or body.is_frozen() or body.is_asleep():
			continue
		total += maxf(float(body.contact_damage), 1.0) * SiegeTuning.STRUCTURE_DAMAGE \
			* _role_mult(body)
	if total > 0.0:
		hurt(maxi(roundi(total * _damage_growth()), 1))


func _attacked_by(enemy: Node) -> bool:
	return not game or not game.has_method("is_attacking") or game.is_attacking(enemy, self)


func _role_mult(enemy: Node) -> float:
	if game and game.has_method("structure_damage_mult"):
		return game.structure_damage_mult(enemy, self)
	return 1.0


func _damage_growth() -> float:
	return game.enemy_damage_mult() if game and game.has_method("enemy_damage_mult") else 1.0


func take_enemy_hit(amount: int, _at: Vector2) -> void:
	hurt(maxi(roundi(amount * SiegeTuning.STRUCTURE_DAMAGE * 2.0 * _damage_growth()), 1))


func hurt(amount: int) -> void:
	if is_dead() or invulnerable or amount <= 0:
		return
	_flash = HIT_FLASH
	hp = maxi(hp - amount, 0)
	damaged.emit(amount)
	if hp == 0:
		destroyed.emit()


func mend(amount: float) -> float:
	if is_dead():
		return 0.0
	var before := hp
	hp = mini(hp + maxi(roundi(amount), 1), max_hp)
	return float(hp - before)


func restore() -> void:
	hp = max_hp


func _flash_color(c: Color) -> Color:
	return c.lerp(Color(1, 0.3, 0.25), 0.7) if _flash > 0.0 else c


func _draw_hp_bar(canvas: CanvasItem) -> void:
	if hp >= max_hp or is_dead():
		return
	var width := maxf(size.x, 24.0)
	var top := Vector2(-width / 2.0, size.y / 2.0 + 3.0)
	canvas.draw_rect(Rect2(top - Vector2(1, 1), Vector2(width + 2, 4)), Color.BLACK)
	canvas.draw_rect(Rect2(top, Vector2(width, 2)), Color(0.25, 0.08, 0.08))
	var frac := float(hp) / float(maxi(max_hp, 1))
	canvas.draw_rect(Rect2(top, Vector2(width * frac, 2)), Color(1, 0.3, 0.25).lerp(Color(0.35, 1, 0.4), frac))
