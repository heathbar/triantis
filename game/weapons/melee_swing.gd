extends Node2D
## It hits as it goes, so enemies are hit where the weapon is drawn, even if they
## (or the player) moved since the swing began.

signal hit_enemy(enemy: Node)

const BossBody := preload("res://game/bosses/boss_body.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")
const Melee := preload("res://game/weapons/melee.gd")

## The image must never outlast the weapon's interval.
const MAX_DURATION := 0.2
const INTERVAL_SHARE := 0.4
const DEFAULT_TEXTURE := preload("res://assets/weapons/melee/sledgehammer.png")
const TEXTURE_PATH := "res://assets/weapons/melee/%s.png"
const BAYONET_OVERLAP := 0.4
const BAYONET_DROP := 2.0
const THRUST_BACK := 0.7
const THRUST_MAX_ARC := PI / 2.0

var reach := 30.0
var inner := 0.0
var arc := PI / 2.0
var interval := 0.5
var speed := 1.0
var weapon_type := ""
var clockwise := true
var attacker: Node2D
var cosmetic := false
var damage := 1
var knockback := 0.0
var damage_for := Callable()
var gun: Texture2D

var _age := 0.0
var _duration := MAX_DURATION
var _sprite: Sprite2D
var _base := 0.0
var _last_angle := 0.0
var _hit := {}
var _rig: Node2D
var _held: CanvasItem
var _thrust := false

static var _extents := {}


static func texture_for(type_id: String) -> Texture2D:
	var path := TEXTURE_PATH % type_id
	if not type_id.is_empty() and ResourceLoader.exists(path):
		return load(path)
	return DEFAULT_TEXTURE


func fix_to_gun(texture: Texture2D) -> void:
	if texture == null:
		return
	var length := reach - inner
	gun = texture
	# A short gun must not pull it closer in than having no gun.
	inner = maxf(inner, PlayerGun.BACK + texture.get_width() - length * BAYONET_OVERLAP)
	reach = inner + length


func _ready() -> void:
	z_index = 5
	_duration = minf(MAX_DURATION / maxf(speed, 0.01), interval * INTERVAL_SHARE)
	var texture := texture_for(_staff_held())
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = false
	_sprite.offset = Vector2(0.0, -texture.get_height())
	# The image's corners are empty, so scale by the weapon itself: its tip is
	# where hits stop.
	var extent := _extent(texture)
	_base = extent.x
	_sprite.scale = Vector2.ONE * (maxf(reach - inner, 1.0) / maxf(extent.y - extent.x, 1.0))
	if gun:
		_build_rig()
	else:
		add_child(_sprite)
		if hides_gun(weapon_type):
			_hide_held_gun()
	_thrust = arc < THRUST_MAX_ARC and thrusts(weapon_type)
	_last_angle = _angle_at(0.0)
	_place(0.0)
	_hit_between(_last_angle, _last_angle)


func _build_rig() -> void:
	_rig = Node2D.new()
	_rig.position = PlayerGun.SHOULDER.rotated(-rotation)
	if cos(rotation) < -0.01:
		_rig.scale.y = -1.0
	add_child(_rig)
	_sprite.rotation = PI / 4.0
	_sprite.position = Vector2(inner - _base * _sprite.scale.x, BAYONET_DROP)
	_rig.add_child(_sprite)
	var rifle := Sprite2D.new()
	rifle.texture = gun
	rifle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rifle.centered = false
	rifle.offset = Vector2(PlayerGun.BACK, -floorf(gun.get_height() / 2.0))
	var held: Variant = attacker.get("gun_sprite") if is_instance_valid(attacker) else null
	if held is CanvasItem:
		rifle.modulate = held.modulate
		rifle.self_modulate = held.self_modulate
		if held.visible:
			held.visible = false
			_held = held
	_rig.add_child(rifle)


# The Mage swings the staff they shoot with, whichever that is.
func _staff_held() -> String:
	var held: Variant = attacker.get("gun_sprite") if is_instance_valid(attacker) else null
	if weapon_type == "staff" and held is Sprite2D:
		for id: String in ["fire_staff", "echo_staff"]:
			if held.texture == PlayerGun.TEXTURES[id]:
				return id
	return weapon_type


static func hides_gun(type_id: String) -> bool:
	for type: Dictionary in Melee.TYPES:
		if type["id"] == type_id:
			return bool(type.get("hides_gun", false))
	return false


static func thrusts(type_id: String) -> bool:
	for type: Dictionary in Melee.TYPES:
		if type["id"] == type_id:
			return bool(type.get("thrust", false))
	return false


func _hide_held_gun() -> void:
	var held: Variant = attacker.get("gun_sprite") if is_instance_valid(attacker) else null
	if held is CanvasItem and held.visible:
		held.visible = false
		_held = held


func _exit_tree() -> void:
	# Unless they've since manned a fixed gun, which hides it too.
	if is_instance_valid(_held) and attacker.get("mount") == null:
		_held.visible = true


func _process(delta: float) -> void:
	_age += delta
	var t := minf(_age / _duration, 1.0)
	var angle := _angle_at(t)
	# Hit whatever the weapon passed through since last frame, finishing the
	# arc on the last frame even if it was a long one.
	_hit_between(_last_angle, angle)
	_last_angle = angle
	if t >= 1.0:
		queue_free()
		return
	_place(t)


func _hit_between(a: float, b: float) -> void:
	if cosmetic or not is_instance_valid(attacker):
		return
	var low := minf(a, b)
	var high := maxf(a, b)
	var centre := attacker.global_position
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(enemy.get_instance_id()):
			continue
		if not enemy.has_method("take_damage") or enemy.is_dead():
			continue
		var to_enemy := enemy.global_position - centre
		var dist := to_enemy.length()
		var enemy_half := Deployable.half_extent(enemy, to_enemy)
		if dist - enemy_half > reach:
			continue
		if dist > enemy_half:
			var slack := atan2(enemy_half, dist)
			var at := wrapf(to_enemy.angle() - global_rotation, -PI, PI)
			if at + slack < low or at - slack > high:
				continue
		_hit[enemy.get_instance_id()] = true
		var away := to_enemy.normalized() if dist > 0.0 else Vector2.from_angle(global_rotation)
		var amount := int(damage_for.call(enemy, damage)) if damage_for.is_valid() else damage
		# For whatever it sets off: Enemy.melee_striker.
		var outer: Node = Enemy.melee_striker
		Enemy.melee_striker = attacker
		HitContext.push(&"swing", self)
		DamageStats.push(DamageStats.MELEE)
		BossBody.deal(enemy, amount, attacker, away * knockback, centre)
		DamageStats.pop()
		HitContext.pop()
		hit_enemy.emit(enemy)
		Enemy.melee_striker = outer


func _angle_at(t: float) -> float:
	var eased := ease(t, -1.6)  # quick through the middle, like a real swing
	var from := -arc / 2.0 if clockwise else arc / 2.0
	return lerpf(from, -from, eased)


static func _extent(texture: Texture2D) -> Vector2:
	if _extents.has(texture):
		return _extents[texture]
	var extent := Vector2(0.0, texture.get_size().length())
	var image := texture.get_image()
	if image:
		if image.is_compressed():
			image.decompress()
		var h := image.get_height()
		var near := INF
		var far := 0.0
		for y in h:
			for x in image.get_width():
				if image.get_pixel(x, y).a > 0.1:
					near = minf(near, (x + (h - 1.0 - y)) / sqrt(2.0))
					far = maxf(far, (x + 1.0 + (h - y)) / sqrt(2.0))
		if far > 0.0:
			extent = Vector2(near, far)
	_extents[texture] = extent
	return extent


func _place(t: float) -> void:
	var angle := _angle_at(t)
	if _rig:
		_rig.rotation = angle
		return
	var out := inner - _base * _sprite.scale.x
	if _thrust:
		angle = 0.0
		out -= (reach - inner) * THRUST_BACK * (1.0 - sin(minf(t * 1.6, 1.0) * PI / 2.0))
	# The image points up-right (-45 degrees).
	_sprite.rotation = angle + PI / 4.0
	_sprite.position = Vector2.from_angle(angle) * out
	# Instead of blinking.
	_sprite.modulate.a = clampf(minf(t, 1.0 - t) * 8.0, 0.0, 1.0)
