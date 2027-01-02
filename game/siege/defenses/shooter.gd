extends "res://game/siege/siege_defense.gd"

const SiegeShot := preload("res://game/siege/siege_shot.gd")
const TurretArt := preload("res://game/equipment/turret_art.gd")
const ModArt := preload("res://game/class_mods/mod_art.gd")
const OVERSHOOT := 30.0
const FLASH_TIME := 0.05
const SPIN_FRAME := 0.05

var _aim := 0.0
var _target: Enemy
var _warm := 0.0
var _lit := 0.0
var _spin := 0.0


func _head() -> Vector2:
	return Vector2(0, -stat("head"))


func _animate(delta: float) -> void:
	_lit = maxf(_lit - delta, 0.0)
	_spin += delta


func _act(delta: float) -> void:
	if _cooldown == 0.0:
		var called := _called_in_reach()
		if called and _in_the_open(called):
			_target = called
		elif not _keeps_target():
			_target = _pick()
	var aiming := is_instance_valid(_target) and not _target.is_dead()
	if item.has("spin_up"):
		_warm = clampf(_warm + (delta if aiming else -delta) / effect_time("spin_up"), 0.0, 1.0)
	if not aiming:
		return
	_aim = (global_position + _head()).angle_to_point(_spot())
	if _cooldown == 0.0 and (not item.has("spin_up") or _warm >= 1.0):
		_cooldown = stat("interval")
		_fire()


func effect_time(key: String) -> float:
	return stat(key) / effect(1.0)


func _spot() -> Vector2:
	return _ahead(_target, global_position.distance_to(_target.global_position) / stat("speed"))


func _pick() -> Enemy:
	return game.crowd.nearest(global_position, stat("range"))


# Whoever is nearest changes all the time in a pack walking by: that would
# hurt everyone a little and stop nobody.
func _keeps_target() -> bool:
	return is_instance_valid(_target) and not _target.is_dead() \
		and global_position.distance_to(_target.global_position) - _target.half_extent() <= stat("range") \
		and _in_the_open(_target)


func _fire() -> void:
	var pellets := int(item.get("pellets", 1))
	var spread := deg_to_rad(stat("spread"))
	for i in pellets:
		var turn := randf_range(-0.5, 0.5) * spread if pellets == 1 \
			else lerpf(-0.5, 0.5, (i + randf_range(0.2, 0.8)) / pellets) * spread
		_launch(_make_shot(), turn)
	if item.get("flash", false):
		_lit = FLASH_TIME


func _make_shot() -> SiegeShot:
	var shot := SiegeShot.new()
	shot.crowd = game.crowd
	shot.burner = game.class_mod_fx
	shot.shooter = _credit()
	shot.defense = _counted()
	shot.damage = _damage()
	shot.speed = stat("speed")
	shot.wave_art = item.get("shot_art", "")
	shot.lifetime = (stat("range") + (0.0 if shot.wave_art == "flame" else OVERSHOOT)) / shot.speed
	shot.size = item.get("shot_size", Vector2(4, 2))
	shot.tint = item.get("shot_color", Color.WHITE)
	shot.pierce_left = int(stat("pierce"))
	shot.pop = stat("pop")
	shot.dot = item.get("dot", {})
	shot.stun_secs = effect(stat("stun"))
	shot.shove = effect(stat("shove"))
	if item.has("slow_secs"):
		shot.drag = stat("slow")
		shot.drag_secs = effect(stat("slow_secs"))
	if item.has("chain"):
		shot.pierce_left = int(stat("chain"))
		shot.hops = stat("chain_range")
	if item.has("fragments"):
		shot.fragments = int(stat("fragments"))
		shot.fragment_reach = stat("radius")
	shot.ball = item.get("ball", "")
	if item.has("bonus"):
		shot.on_kill = _maybe_bonus
	return shot


func _maybe_bonus(at: Vector2) -> void:
	if randf() < effect(stat("bonus")):
		game.drop_extra(at, 1)


func _launch(shot: Node2D, turn: float) -> void:
	var from := global_position + _head()
	if item.has("tip"):
		from += TurretArt.muzzle(_aim, stat("tip"))
	shot.direction = Vector2.from_angle(_aim)
	# On a plate under a wall the barrel is drawn over that wall, and a shot
	# that starts in one never leaves it.
	if not game.map.is_floor_at(from):
		from = global_position
		shot.direction = from.direction_to(_spot())
	shot.direction = shot.direction.rotated(turn)
	shot.position = from
	if voice:
		shot.modulate = modulate
	get_parent().add_child(shot)


func _frame() -> int:
	if item.has("tip"):
		return TurretArt.frame(_aim)
	return int(_spin / SPIN_FRAME) % _frames()


func _draw() -> void:
	super()
	if rubble or voice:
		return
	if item.get("shot_art", "") == "arcane_orb" and (ghost or _cooldown < stat("interval") * 0.6):
		var orb := ModArt.frame_at("arcane_orb", _age)
		draw_texture(orb, (_head() - orb.get_size() / 2.0).round())
	if _lit > 0.0:
		var muzzle := _head() + TurretArt.muzzle(_aim, stat("tip"))
		draw_circle(muzzle, 3.5, Color(1.0, 0.7, 0.25, 0.8))
		draw_circle(muzzle, 2.0, Color(1.0, 0.97, 0.8))
