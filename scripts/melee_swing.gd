extends Node2D
## A player's melee swing (started by Player._try_melee in
## scripts/player/character_body.gd): the weapon's image appears at one edge
## of the swing's arc, sweeps across it and disappears.
##
## It hits as it goes: each frame, every enemy in the slice of the arc the
## weapon just passed through (and within reach) is hit, once per swing. So
## enemies are hit where the weapon is drawn, even if they (or the player)
## moved since the swing began.
##
## Weapon images are drawn pointing up-right: handle in the bottom-left
## corner, business end in the top-right (see assets/weapons/).
##
## A bayonet (fix_to_gun, the Sniper's Bayonet Class Mod) fixes the weapon
## under the barrel of the swinger's gun: the gun swings with it (their own
## held gun is hidden meanwhile) and the weapon starts at the muzzle, so it
## reaches as much further as the gun is long.
##
## A weapon that is the gun too (Melee "hides_gun": the Mage's Staff) hides
## the swinger's held gun while it swings, so only one staff shows.

## Each enemy this swing hits, right after the hit (it may have died).
signal hit_enemy(enemy: Node)

const BossBody := preload("res://scripts/bosses/boss_body.gd")
const PlayerGun := preload("res://scripts/player/player_gun.gd")
const Melee := preload("res://scripts/melee.gd")

## Longest a swing takes at normal speed, in seconds (divided by `speed`, so
## fire rate speeds it up). Faster weapons swing faster, so the image never
## outlasts the weapon's interval.
const MAX_DURATION := 0.2
## Share of the weapon's interval the swing may take, at most.
const INTERVAL_SHARE := 0.4
## Each melee type's image is assets/weapons/melee/<type id>.png (e.g.
## knife.png). Types without one yet use this.
const DEFAULT_TEXTURE := preload("res://assets/weapons/melee/sledgehammer.png")
const TEXTURE_PATH := "res://assets/weapons/melee/%s.png"
## Bayonet: the share of the weapon's length that sits back along the barrel
## from the muzzle (the handle), and how many pixels under the barrel's
## centre line it's fixed.
const BAYONET_OVERLAP := 0.4
const BAYONET_DROP := 2.0

## Pixels from the player's centre, and the arc's width in radians. Set
## (with rotation, the direction faced) before adding it as a child.
var reach := 30.0
## Pixels from the player's centre to the edge of their body: the handle
## starts here, so the weapon swings through the air in front of the player.
var inner := 0.0
var arc := PI / 2.0
## Seconds between the weapon's swings (caps how long this one lasts).
var interval := 0.5
## How much faster than the weapon's own interval the swinger swings (fire
## rate, tune-ups and class perks): the swing's motion is this much quicker.
var speed := 1.0
## The weapon's type id (scripts/melee.gd), picks the image.
var weapon_type := ""
## Sweeps clockwise (on screen) when true, counter-clockwise when false.
var clockwise := true
## Who swings (credited with the hits; knockback pushes away from them), and
## what each hit does.
var attacker: Node2D
## Just for show (another game's player's swing, scripts/net/remote_player.gd):
## hits nothing.
var cosmetic := false
var damage := 1
var knockback := 0.0
## Optional: func(enemy, damage) -> int, the damage a hit on that enemy does
## instead (Braid Class Mods). Unset: `damage`.
var damage_for := Callable()
## Bayonet: the gun image (player_gun.gd) the weapon is fixed under; set by
## fix_to_gun.
var gun: Texture2D

var _age := 0.0
var _duration := MAX_DURATION
var _sprite: Sprite2D
## Texture pixels along the image's diagonal where the handle starts.
var _base := 0.0
## Where the weapon pointed last frame (radians, relative to `rotation`).
var _last_angle := 0.0
## Instance ids of enemies this swing has already hit.
var _hit := {}
## Bayonet: the gun and weapon together, turned to where they point.
var _rig: Node2D
## Bayonet: the swinger's own gun sprite, hidden while this swings.
var _held: CanvasItem

## Texture -> Vector2(handle start, tip): how far the nearest and furthest
## opaque pixels lie along the up-right diagonal from the bottom-left corner,
## in texture pixels (see _extent).
static var _extents := {}


static func texture_for(type_id: String) -> Texture2D:
	var path := TEXTURE_PATH % type_id
	if not type_id.is_empty() and ResourceLoader.exists(path):
		return load(path)
	return DEFAULT_TEXTURE


## Fixes the weapon under the barrel of gun image `texture` (call before
## adding the swing): the weapon's handle starts BAYONET_OVERLAP of its
## length back from the muzzle, and its reach grows to match.
func fix_to_gun(texture: Texture2D) -> void:
	if texture == null:
		return
	var length := reach - inner
	gun = texture
	# Never closer in than without the gun (a short gun).
	inner = maxf(inner, PlayerGun.BACK + texture.get_width() - length * BAYONET_OVERLAP)
	reach = inner + length


func _ready() -> void:
	z_index = 5
	_duration = minf(MAX_DURATION / maxf(speed, 0.01), interval * INTERVAL_SHARE)
	var texture := texture_for(weapon_type)
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Pivot on the image's bottom-left corner (the handle end).
	_sprite.centered = false
	_sprite.offset = Vector2(0.0, -texture.get_height())
	# Scale the image (evenly) so the weapon itself, not the empty corners of
	# the image, spans from the edge of the body out to the swing's reach,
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
	_last_angle = _angle_at(0.0)
	_place(0.0)
	_hit_between(_last_angle, _last_angle)


## Bayonet: the gun (at the shoulder, as the held one is drawn) with the
## weapon under its barrel, behind it, mirrored like the held gun when
## facing left so the weapon stays underneath.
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


## True if melee type `type_id` is its swinger's gun too (Melee "hides_gun").
static func hides_gun(type_id: String) -> bool:
	for type: Dictionary in Melee.TYPES:
		if type["id"] == type_id:
			return bool(type.get("hides_gun", false))
	return false


## Hides the swinger's held gun until this swing ends (_exit_tree).
func _hide_held_gun() -> void:
	var held: Variant = attacker.get("gun_sprite") if is_instance_valid(attacker) else null
	if held is CanvasItem and held.visible:
		held.visible = false
		_held = held


func _exit_tree() -> void:
	# Hand the held gun back (unless they've since manned a fixed gun, which
	# hides it too).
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


## Hits every enemy not hit yet this swing that's within reach and overlaps
## the slice of the arc between angles `a` and `b` (relative to `rotation`).
## Enemies overlapping the player always count.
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
		# The slice is widened by however much of it the enemy's body covers.
		if dist > enemy_half:
			var slack := atan2(enemy_half, dist)
			var at := wrapf(to_enemy.angle() - global_rotation, -PI, PI)
			if at + slack < low or at - slack > high:
				continue
		_hit[enemy.get_instance_id()] = true
		var away := to_enemy.normalized() if dist > 0.0 else Vector2.from_angle(global_rotation)
		var amount := int(damage_for.call(enemy, damage)) if damage_for.is_valid() else damage
		# (A melee hit, for whatever it sets off: Enemy.melee_striker.)
		var outer: Node = Enemy.melee_striker
		Enemy.melee_striker = attacker
		HitContext.push(&"swing", self)
		DamageStats.push(DamageStats.MELEE)
		BossBody.deal(enemy, amount, attacker, away * knockback, centre)
		DamageStats.pop()
		HitContext.pop()
		hit_enemy.emit(enemy)
		Enemy.melee_striker = outer


## Where the weapon points `t` (0..1) of the way through the swing, in
## radians relative to `rotation` (the direction the player faced).
func _angle_at(t: float) -> float:
	var eased := ease(t, -1.6)  # quick through the middle, like a real swing
	var from := -arc / 2.0 if clockwise else arc / 2.0
	return lerpf(from, -from, eased)


## Vector2(handle start, tip): how far the image's nearest and furthest
## opaque pixels lie along the up-right diagonal, measured from the
## bottom-left corner (the pivot).
static func _extent(texture: Texture2D) -> Vector2:
	if _extents.has(texture):
		return _extents[texture]
	# Fallback: the whole diagonal.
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
					# This pixel's nearest and furthest corners, projected
					# onto the diagonal.
					near = minf(near, (x + (h - 1.0 - y)) / sqrt(2.0))
					far = maxf(far, (x + 1.0 + (h - y)) / sqrt(2.0))
		if far > 0.0:
			extent = Vector2(near, far)
	_extents[texture] = extent
	return extent


## Points the image `t` (0..1) of the way across the arc.
func _place(t: float) -> void:
	var angle := _angle_at(t)
	if _rig:  # The gun and weapon turn together and never fade.
		_rig.rotation = angle
		return
	# The image points up-right (-45 degrees); turn it to point along `angle`.
	_sprite.rotation = angle + PI / 4.0
	# Slide the pivot out so the handle's end sits at the edge of the body.
	_sprite.position = Vector2.from_angle(angle) * (inner - _base * _sprite.scale.x)
	# Pop in and out instead of blinking.
	_sprite.modulate.a = clampf(minf(t, 1.0 - t) * 8.0, 0.0, 1.0)
