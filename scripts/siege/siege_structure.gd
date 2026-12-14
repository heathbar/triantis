extends StaticBody2D
## Something Siege squads defend (scripts/siege/siege_game.gd): the crystal,
## a gate, or a defense (siege_defense.gd extends this). It has health, a
## rectangular footprint `size` centred on its position, and draws a health
## bar once hurt.
##
## A `solid` one is on the barricade layer: enemies can't walk through it
## (players and their shots can), and enemy bullets stop at it. Enemies
## touching it wear it down every CONTACT_TICK (their contact_damage x
## STRUCTURE_DAMAGE x their siege role's multiplier, siege_targeting.gd, x
## the wave's enemy damage growth); enemy bullets, grenades and bomber blasts
## hurt it too (take_enemy_hit, via the "blast_takers" group).
##
## At 0 health it's `destroyed` (the game decides what's left: rubble, an
## open gateway, game over).

signal damaged(amount: int)
signal destroyed

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")
const HIT_FLASH := 0.15

## "crystal", "gate", or a defense id (siege_defenses.gd).
var kind := ""
var max_hp := 100
var hp := 100
## The footprint (world px), centred on the position.
var size := Vector2(32, 32)
var solid := true
## How much enemies go for it when they see it (siege_targeting.gd).
var want := 0.0
## The game, for the wave's enemy damage growth (enemy_damage_mult()).
var game: Node
## No damage at all (between waves).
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


## Its footprint in world space.
func rect() -> Rect2:
	return Rect2(global_position - size / 2.0, size)


## Distance from `at` to its footprint's edge (0 inside).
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


## For subclasses: called every physics frame.
func _tick(_delta: float) -> void:
	pass


func _contact_wear() -> void:
	var total := 0.0
	for body in _hurtbox.get_overlapping_bodies():
		if not body is Enemy or body.is_mirror or body.is_dead():
			continue
		total += maxf(float(body.contact_damage), 1.0) * SiegeTuning.STRUCTURE_DAMAGE \
			* _role_mult(body)
	if total > 0.0:
		hurt(maxi(roundi(total * _damage_growth()), 1))


## How hard `enemy` hits this (its siege role: siege_targeting.gd).
func _role_mult(enemy: Node) -> float:
	if game and game.has_method("structure_damage_mult"):
		return game.structure_damage_mult(enemy, self)
	return 1.0


func _damage_growth() -> float:
	return game.enemy_damage_mult() if game and game.has_method("enemy_damage_mult") else 1.0


## An enemy bullet, grenade or blast hit it for `amount` (half hearts, as it
## would a player).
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


## Mends `amount` health (not past max). Returns what it actually mended.
func mend(amount: float) -> float:
	if is_dead():
		return 0.0
	var before := hp
	hp = mini(hp + maxi(roundi(amount), 1), max_hp)
	return float(hp - before)


## Back to full health.
func restore() -> void:
	hp = max_hp


## Its colour flashed red for a moment after a hit.
func _flash_color(c: Color) -> Color:
	return c.lerp(Color(1, 0.3, 0.25), 0.7) if _flash > 0.0 else c


func _draw_hp_bar(force := false) -> void:
	if (hp >= max_hp and not force) or is_dead():
		return
	var width := maxf(size.x, 24.0)
	var top := Vector2(-width / 2.0, size.y / 2.0 + 3.0)
	draw_rect(Rect2(top - Vector2(1, 1), Vector2(width + 2, 4)), Color.BLACK)
	draw_rect(Rect2(top, Vector2(width, 2)), Color(0.25, 0.08, 0.08))
	var frac := float(hp) / float(maxi(max_hp, 1))
	draw_rect(Rect2(top, Vector2(width * frac, 2)), Color(1, 0.3, 0.25).lerp(Color(0.35, 1, 0.4), frac))
