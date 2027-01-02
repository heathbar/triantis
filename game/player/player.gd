class_name Player
extends CharacterBody2D

signal health_changed(health: int)
signal died(hit_position: Vector2)
signal points_changed(points: int)
signal resources_changed(resources: int)
signal revived
signal attributes_changed(attributes: Dictionary)
signal shot_fired(shot: Node)
signal melee_swung
signal swing_started(swing: Node)
signal gun_changed(gun: Dictionary)
signal melee_changed(weapon: Dictionary)
signal equipment_changed(equipment: Dictionary)
signal equipment_used(deployed: Node)
signal healing_changed(healing: bool)
signal gift_received(amount: int, from: String)

const SPEED = 100
const STICK_DEADZONE = 0.2
const MELEE_TRIGGER_THRESHOLD = 0.5
const EQUIPMENT_TRIGGER_THRESHOLD := 0.5
const EQUIPMENT_TRIGGER_RELEASE := 0.3
const DASH_GRACE := 0.15
## Players walk through each other, so PLAYERS is off their collision mask, and
## are eased apart instead.
const PLAYER_SPACE := 16.0
const PLAYER_PUSH := 90.0

const MAX_HEALTH := CharacterClasses.LIVES_DEFAULT * CharacterClasses.HALVES_PER_HEART
## So a touching enemy doesn't drain health, or reroll the armor chance, every
## physics frame.
const HIT_COOLDOWN := 1.0
const FLASH_COLOR := Color(1, 0, 0)
const BLOCK_FLASH_COLOR := Color(0.75, 0.85, 1.0)
const HEAL_FLASH_COLOR := Color(0.45, 1.0, 0.55)
const FLASH_HOLD := 0.1
const HURT_SOUNDS: Array[AudioStream] = [
	preload("res://assets/player/hurt-1.wav"),
	preload("res://assets/player/hurt-2.wav"),
	preload("res://assets/player/hurt-3.wav"),
	preload("res://assets/player/hurt-4.wav"),
]
const HURT_VOLUME := 0.5
const DODGE_SOUND := preload("res://assets/player/dodge.wav")
const DODGE_VOLUME := 1.0
const FLASH_FADE := 0.2
const DeathMarker := preload("res://game/visuals/death_marker.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Guns := preload("res://game/weapons/guns.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")
const Melee := preload("res://game/weapons/melee.gd")
const MeleeSwing := preload("res://game/weapons/melee_swing.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Items := preload("res://game/items/items.gd")
const Kits := preload("res://game/kits/kits.gd")
const ClassMod := preload("res://game/class_mods/class_mod.gd")

const QUICK_SWING_SOUNDS: Array[AudioStream] = [
	preload("res://assets/weapons/melee/melee-whoosh-01.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-02.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-03.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-04.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-05.wav"),
]
const SLOW_SWING_SOUNDS: Array[AudioStream] = [
	preload("res://assets/weapons/melee/melee-whoosh-06.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-07.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-08.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-09.wav"),
	preload("res://assets/weapons/melee/melee-whoosh-10.wav"),
]
const QUICK_SWING_INTERVAL := 0.55
const SWING_VOLUME := 0.2
const SWING_POLYPHONY := 3
const CARRY_SPEED := 0.55
const TIGHTWAD_FULL := 45.0
const RECOIL_FADE := 0.2
const HEAT_COOL_TIME := 1.5
const HEAT_LOCKOUT := 2.0
const HEAT_BAR_SIZE := Vector2(20, 2)
const HEAT_BAR_Y := 16.0
const HOT_GUN_COLOR := Color(1.0, 0.35, 0.25)

var game: GameBase
var player_index := 0
var player_name := ""
var profile_id := ""
var device := Global.KEYBOARD
var color := Color.WHITE
var skin := 0
var health := MAX_HEALTH
var points := 0
var kills := 0
var trigger_pulls := 0
var deaths := 0
var _fang_kills := 0
var resources := 0
var move_bounds := Rect2()
var map_spot := Vector2.INF

var attributes := {}
var class_id := ""
var kit := ""
var raised_caps := {}
var tightwad_bonus := 0
var shop_price_waves := 1:
	set(value):
		shop_price_waves = value
		_update_tightwad()
var gun_id := ""
var gun: Dictionary = Guns.get_gun("")
var gun_level := 0
var melee_id := ""
var melee: Dictionary = Melee.get_weapon("")
var melee_level := 0
var equipment_id := ""
var equipment: Dictionary = {}
var equipment_cooldown := 0.0
var wave_enemy_health := 1.0
var equipment_tuning := {}
var class_mod_picks := {}:
	set(value):
		class_mod_picks = value
		if is_inside_tree():
			_recalculate_stats()
var equipment_cooldown_total := 0.0

var max_health := MAX_HEALTH
var move_speed := float(SPEED)
var fire_interval := 0.5
var damage := Projectile.DAMAGE
var shot_lifetime := Projectile.LIFETIME
var shot_range := Projectile.LIFETIME * Projectile.SPEED
var shot_pellets := 1
var shot_spread := 0.0
var shot_speed := Projectile.SPEED
var shot_size := Projectile.SIZE
var shot_overkill := false
var shot_knockback := 0.0
var shot_recoil := 0.0
var overheat_time := 0.0
var overheat_lockout := HEAT_LOCKOUT
var heat := 0.0
var overheated := false
var hit_cooldown := HIT_COOLDOWN
var block_chance := CharacterClasses.BLOCK_CHANCE_AVERAGE
var extra_damage_chance := 0.0
var melee_damage := 1
var melee_interval := 0.5
var melee_range := 0.0
var melee_arc := 0.0
var melee_knockback := 0.0
var harvest_rate := 1.0
## The magnet isn't held to harvest_rate's narrow range, which is there to cap
## income.
var magnet_reach := 1.0
var blast_reach := 1.0

var _harvest_carry := 0.0
var _boosts := {}
var _hud_boosts := {}
var items: Array[String] = []
var banked_items: Array[String] = []
## So a banked item doesn't get dearer from wave to wave.
var banked_price_waves := {}

var safe := false

var _hit_cooldown := 0.0
var _fire_cooldown := 0.0
var _active_swing: Node
var _melee_cooldown := 0.0
var _quick_swing_sound: AudioStreamPlayer
var _slow_swing_sound: AudioStreamPlayer
var _live_collision_layer := PhysicsLayers.PLAYERS
var _equipment_trigger_down := false
var _recoil_velocity := Vector2.ZERO
var _recoil_fade := 0.0
var _heat_bar: Node2D
## Shots add heat before _update_heat runs, so it compares against this rather
## than the frame's start, or the bar would sit still while heating up.
var _shown_heat := 0.0
var _swing_clockwise := true
var _death_marker: Node2D
var _healing_sources := {}
var aiming := false
var _dash_velocity := Vector2.ZERO
var _dash_left := 0.0
var _contact_shields := {}
var _coolers := {}
var hit_filter := Callable()
var shot_script := Callable()
var shot_prepare := Callable()
var carrying: Node = null
var keypad: Node = null
var mount: Node = null
## Walls and enemies don't stop it, so the Campaign's tide can always push it
## along.
var dummy := false
var bot: Node = null
var _toss: Toss = null
var building := false
var score_multiplier := 1.0
var _kill_points_carry := 0.0

const DPS_WINDOW := 5.0
## Kept as slices, so a hit costs one addition however many land.
const DPS_SLICE := 0.25
var damage_total := 0.0
var damage_by_kind := {}
var _dps_damage := PackedFloat64Array()
var _dps_slice := PackedInt64Array()

## Invisible, but it still sets the size, and its rotation is the facing
## direction.
@onready var body: ColorRect = $ColorRect
@onready var sprite: Sprite2D = $Sprite
@onready var gun_sprite: Sprite2D = $Gun
@onready var hurtbox: Area2D = $Hurtbox


class Toss:
	var from: Vector2
	var to: Vector2
	var time: float
	var left: float
	var height: float
	var sprite_at: Vector2
	var gun_at: Vector2


func _ready() -> void:
	# Top-down: no floors, so a player never "stands on" an enemy (or another
	# player) and gets carried along by it.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("players")
	collision_mask &= ~PhysicsLayers.PLAYERS
	if dummy:
		collision_mask = 0
	_quick_swing_sound = _swing_player(QUICK_SWING_SOUNDS)
	_slow_swing_sound = _swing_player(SLOW_SWING_SOUNDS)
	add_to_group("all_players")
	if attributes.is_empty():
		attributes = CharacterClasses.starting_attributes("")
	gun = Guns.get_gun(gun_id)
	gun_id = gun["id"]
	gun_sprite.show_gun(gun["type"])
	melee = Melee.get_weapon(melee_id)
	melee_id = melee["id"]
	equipment = Equipment.find(equipment_id)
	_update_tightwad()
	_recalculate_stats()
	health = max_health
	body.color = color
	sprite.armor_color = color
	sprite.skin = skin
	preload("res://game/visuals/act_theme.gd").add_player_shadow(self, sprite)
	body.pivot_offset = -body.position
	_heat_bar = Node2D.new()
	_heat_bar.z_index = 1
	_heat_bar.draw.connect(_draw_heat_bar)
	add_child(_heat_bar)


func is_dead() -> bool:
	return health <= 0


func _physics_process(delta: float) -> void:
	if is_dead():
		return
	if is_tossed():
		_toss_step(delta)
		return

	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	if _hit_cooldown == 0.0:
		var enemy := _touching_enemy()
		if enemy:
			hurt_by(_contact_damage(enemy), global_position.lerp(enemy.global_position, 0.5))
			if is_dead():
				return

	var mounted := is_mounted()
	var direction := Vector2.ZERO if mounted or building else _read_direction()
	if direction:
		velocity = direction * move_speed * (CARRY_SPEED if is_carrying() else 1.0)
	else:
		velocity = Vector2.ZERO  # No sliding: players stop dead.
	if _dash_left > 0.0:
		velocity = _dash_velocity
		_dash_left -= delta
		if _dash_left <= 0.0:
			_end_dash()
	velocity += _recoil_velocity
	var spacing := _player_spacing()
	velocity += spacing

	var before_move := global_position
	move_and_slide()
	stay_in_bounds()
	_stay_on_screen(before_move)
	velocity -= _recoil_velocity + spacing
	_recoil_velocity = _recoil_velocity.move_toward(Vector2.ZERO, _recoil_fade * delta)

	# Cooldowns carry their overshoot into the next shot (see _shoot), so a
	# gun fires at its stated rate, not rounded up to whole physics frames.
	# Not while idle: the trigger can't bank shots.
	_fire_cooldown -= delta
	var aim := _read_aim()
	aiming = aim != Vector2.ZERO
	# Aiming still turns the player, so swings go where they aim.
	var firing := aim and not is_carrying() and not overheated and not mounted and not melee_busy() \
		and not building
	if mounted:
		mount.mounted_aim(self, aim, delta)
	if not firing:
		_fire_cooldown = maxf(_fire_cooldown, 0.0)
	if aim:
		body.rotation = aim.angle()
		sprite.face(body.rotation)
		gun_sprite.aim(body.rotation)
		if _fire_cooldown <= 0.0 and firing:
			_shoot(aim)
	elif direction:
		body.rotation = direction.angle()
		sprite.face(body.rotation)
		gun_sprite.aim(body.rotation)

	_melee_cooldown -= delta
	var swinging := _melee_held() and not is_carrying() and not mounted and not building
	if not swinging:
		_melee_cooldown = maxf(_melee_cooldown, 0.0)
	elif _melee_cooldown <= 0.0:
		_try_melee()

	equipment_cooldown = maxf(equipment_cooldown - delta, 0.0)
	_poll_equipment_trigger()
	_update_heat(delta, firing)


func _update_heat(delta: float, firing: bool) -> void:
	if overheat_time <= 0.0:
		heat = 0.0
		overheated = false
	elif overheated:
		heat = maxf(heat - delta / maxf(overheat_lockout, 0.01), 0.0)
		overheated = heat > 0.0
	elif not firing:
		heat = maxf(heat - delta / HEAT_COOL_TIME, 0.0)
	if heat != _shown_heat or overheated:
		_shown_heat = heat
		_heat_bar.queue_redraw()
		gun_sprite.self_modulate = Color.WHITE.lerp(HOT_GUN_COLOR, heat)


func _draw_heat_bar() -> void:
	if heat <= 0.0:
		return
	var origin := Vector2(-HEAT_BAR_SIZE.x / 2.0, HEAT_BAR_Y)
	_heat_bar.draw_rect(Rect2(origin - Vector2.ONE, HEAT_BAR_SIZE + Vector2(2, 2)),
		Color(0, 0, 0, 0.6))
	var fill := Color(1.0, 0.85, 0.2).lerp(Color(1.0, 0.2, 0.1), heat)
	if overheated:
		fill = Color(1.0, 0.2, 0.1) if fmod(Time.get_ticks_msec() / 1000.0, 0.3) < 0.15 \
			else Color(1.0, 0.9, 0.8)
	_heat_bar.draw_rect(Rect2(origin, Vector2(HEAT_BAR_SIZE.x * heat, HEAT_BAR_SIZE.y)), fill)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if is_carrying() and _is_my_press(event, &"drop"):
		carrying.player_dropped(self)
		get_viewport().set_input_as_handled()
		return
	if keypad != null and is_instance_valid(keypad) and not is_dead():
		var button := _code_button(event)
		if not button.is_empty():
			keypad.code_press(self, button)
			get_viewport().set_input_as_handled()
			return
	if device == Global.KEYBOARD and _is_my_press(event, &"use_equipment") and use_equipment():
		get_viewport().set_input_as_handled()


func _is_my_press(event: InputEvent, action: StringName) -> bool:
	if not event.is_action_pressed(action):
		return false
	if device == Global.KEYBOARD:
		return event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventAction
	return event is InputEventJoypadButton and event.device == device


func _poll_equipment_trigger() -> void:
	if device == Global.KEYBOARD or bot:  # An NPC uses it itself.
		return
	var pull := Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT)
	if _equipment_trigger_down:
		_equipment_trigger_down = pull > EQUIPMENT_TRIGGER_RELEASE
	elif pull > EQUIPMENT_TRIGGER_THRESHOLD:
		_equipment_trigger_down = true
		use_equipment()


func _code_button(event: InputEvent) -> String:
	var actions: Dictionary = keypad.station_actions(self)
	for action: StringName in actions:
		if _is_my_press(event, action):
			return actions[action]
	return ""


func interact_held() -> bool:
	if bot:
		return bot.interact
	if device == Global.KEYBOARD:
		return Input.is_action_pressed(&"interact")
	return Input.is_joy_button_pressed(device, JOY_BUTTON_X)


func drop_held() -> bool:
	if bot:
		return false
	if device == Global.KEYBOARD:
		return Input.is_action_pressed(&"drop")
	return Input.is_joy_button_pressed(device, JOY_BUTTON_B)


func set_mount(node: Node) -> void:
	mount = node
	gun_sprite.visible = node == null
	if node != null:
		_recoil_velocity = Vector2.ZERO


func toss(to: Vector2, seconds: float, height: float, grace: float) -> void:
	if is_dead():
		return
	if is_dashing():
		_end_dash()
	velocity = Vector2.ZERO
	_recoil_velocity = Vector2.ZERO
	if _toss:
		_toss_step(INF)
	_toss = Toss.new()
	_toss.from = global_position
	_toss.to = to
	_toss.time = maxf(seconds, 0.01)
	_toss.left = seconds
	_toss.height = height
	_toss.sprite_at = sprite.position
	_toss.gun_at = gun_sprite.position
	extend_invulnerability(seconds + grace)


func is_tossed() -> bool:
	return _toss != null


func toss_target() -> Vector2:
	return _toss.to if _toss else global_position


func toss_height() -> float:
	if not _toss:
		return 0.0
	# Clamped: landing a toss early (_toss_step(INF)) must lift by 0, not inf.
	var k := clampf(1.0 - _toss.left / _toss.time, 0.0, 1.0)
	return 4.0 * _toss.height * k * (1.0 - k)


func _toss_step(delta: float) -> void:
	_toss.left -= delta
	var k := clampf(1.0 - _toss.left / _toss.time, 0.0, 1.0)
	global_position = _toss.from.lerp(_toss.to, k)
	var lift := Vector2(0, -toss_height())
	sprite.position = _toss.sprite_at + lift
	gun_sprite.position = _toss.gun_at + lift
	if k >= 1.0:
		_toss = null
		stay_in_bounds()
		map_spot = global_position  # Thrown over whatever was in between.


func is_mounted() -> bool:
	if mount != null and not is_instance_valid(mount):
		set_mount(null)
	return mount != null


func wants_to_move() -> bool:
	return _read_direction() != Vector2.ZERO


func is_carrying() -> bool:
	return carrying != null and is_instance_valid(carrying)


func has_equipment() -> bool:
	return not equipment.is_empty()


func equip_equipment(id: String) -> void:
	equipment = Equipment.find(id)
	equipment_id = equipment.get("id", "")
	equipment_cooldown = 0.0
	equipment_changed.emit(equipment)


func equipment_stats() -> Dictionary:
	if equipment.is_empty():
		return {}
	return Equipment.stats(equipment, get_attribute("engineering"), wave_enemy_health,
		Equipment.tuning_of(self))


func recharge_equipment() -> void:
	equipment_cooldown = 0.0


func use_equipment() -> bool:
	if equipment.is_empty() or is_dead() or not is_inside_tree() or building \
			or is_carrying() or (keypad != null and is_instance_valid(keypad)) or is_mounted():
		return false
	if _pack_up_deployable():
		return true
	if equipment_cooldown > 0.0:
		return false
	var stats := equipment_stats()
	var deployed := Equipment.create(equipment, self, stats)
	deployed.position = global_position
	var world := get_parent()
	world.add_child(deployed)
	# Drawn under the players (and the enemies, which come later in the tree).
	world.move_child(deployed, 0)
	equipment_cooldown = deployed.cooldown_when_used(stats["cooldown"])
	equipment_cooldown_total = equipment_cooldown
	equipment_used.emit(deployed)
	return true


func _pack_up_deployable() -> bool:
	var best: Deployable = null
	var best_dist := INF
	for deployed in get_tree().get_nodes_in_group("deployables"):
		if not deployed is Deployable or deployed.owner_player != self \
				or not deployed.owner_can_pack_up():
			continue
		var d := global_position.distance_to(deployed.global_position)
		if d < best_dist:
			best_dist = d
			best = deployed
	if best == null:
		return false
	var refund: float = best.pick_up() * equipment_cooldown_total
	equipment_cooldown = maxf(equipment_cooldown - refund, 0.0)
	return true


func _player_spacing() -> Vector2:
	if dummy or is_mounted() or _dash_left > 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for node in get_tree().get_nodes_in_group(&"players"):
		if node == self or not node is Player:
			continue
		var other: Player = node
		if other.dummy or other.is_dead():
			continue
		var apart := global_position - other.global_position
		var d2 := apart.length_squared()
		if d2 >= PLAYER_SPACE * PLAYER_SPACE:
			continue
		var dist := sqrt(d2)
		var away := apart / dist
		if dist <= 0.01:
			away = Vector2.RIGHT if get_instance_id() > other.get_instance_id() else Vector2.LEFT
		push += away * (PLAYER_PUSH * (1.0 - dist / PLAYER_SPACE))
	return push


func start_dash(dash_velocity: Vector2, seconds: float) -> void:
	_dash_velocity = dash_velocity
	_dash_left = seconds
	_hit_cooldown = maxf(_hit_cooldown, seconds + DASH_GRACE)


func is_dashing() -> bool:
	return _dash_left > 0.0


func kick(push: Vector2) -> void:
	_recoil_velocity = push
	_recoil_fade = push.length() / RECOIL_FADE


func stop_dash() -> void:
	if is_dashing():
		_end_dash()


func _end_dash() -> void:
	_dash_left = 0.0
	velocity = _dash_velocity.normalized() * move_speed


func set_contact_shield(source: Object, on: bool) -> void:
	if on:
		_contact_shields[source.get_instance_id()] = true
	else:
		_contact_shields.erase(source.get_instance_id())


func set_cooled(source: Object, on: bool) -> void:
	if on:
		_coolers[source.get_instance_id()] = true
		heat = 0.0
		overheated = false
	else:
		_coolers.erase(source.get_instance_id())


func is_cooled() -> bool:
	return not _coolers.is_empty()


func set_healing(source: Object, healing: bool) -> void:
	var was := is_healing()
	if healing:
		_healing_sources[source.get_instance_id()] = true
	else:
		_healing_sources.erase(source.get_instance_id())
	if is_healing() != was:
		healing_changed.emit(is_healing())


func is_healing() -> bool:
	return not _healing_sources.is_empty()


func heal(amount: int = 1, healer: Node = null) -> void:
	if is_dead() or health >= max_health:
		return
	var before := health
	health = mini(health + amount, max_health)
	health_changed.emit(health)
	_flash(HEAL_FLASH_COLOR)
	if healer is Player and game and game.challenges:
		game.challenges.healed(healer, health - before)


## Any other jump through a wall is taken for a shove and undone (map_guard.gd).
func place_at(at: Vector2) -> void:
	if _toss:
		_toss_step(INF)
	global_position = at
	velocity = Vector2.ZERO
	map_spot = at
	if is_instance_valid(_death_marker):
		_death_marker.global_position = at


func stay_in_bounds() -> void:
	if not move_bounds.has_area():
		return
	var lo := move_bounds.position - body.position
	var hi := move_bounds.end - (body.position + body.size)
	var clamped := global_position.clamp(lo, hi)
	if clamped.x != global_position.x:
		velocity.x = 0.0
	if clamped.y != global_position.y:
		velocity.y = 0.0
	global_position = clamped


## A player already further out (put there, or thrown) isn't pulled in, but can't
## go further.
func _stay_on_screen(from: Vector2) -> void:
	if game == null:
		return
	var others := Rect2()
	var any := false
	for other: Node2D in get_tree().get_nodes_in_group("players"):
		if other == self:
			continue
		if any:
			others = others.expand(other.global_position)
		else:
			others = Rect2(other.global_position, Vector2.ZERO)
			any = true
	for at: Vector2 in game.spread_anchors():
		if any:
			others = others.expand(at)
		else:
			others = Rect2(at, Vector2.ZERO)
			any = true
	if not any:
		return
	var spread := game.max_player_spread()
	# If the others are already spread further than that, stay within them.
	var lo := (others.end - spread).min(others.position).min(from)
	var hi := (others.position + spread).max(others.end).max(from)
	var clamped := global_position.clamp(lo, hi)
	if clamped.x != global_position.x:
		velocity.x = 0.0
	if clamped.y != global_position.y:
		velocity.y = 0.0
	global_position = clamped


func _read_aim() -> Vector2:
	if bot:
		return bot.aim
	if device == Global.KEYBOARD:
		# The world is drawn in the game's pixel-art view (game_base.gd), so ask it.
		var mouse := game.world_mouse_position() if game else get_global_mouse_position()
		var to_mouse := mouse - global_position
		if Input.is_action_pressed(&"fire") and to_mouse.length() > 1.0:
			return to_mouse.normalized()
		return Vector2.ZERO

	var stick := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	if stick.length() < STICK_DEADZONE:
		return Vector2.ZERO
	return stick.normalized()


func _shoot(aim: Vector2) -> void:
	_fire_cooldown = maxf(_fire_cooldown + fire_interval, 0.0)
	if shot_recoil > 0.0:
		kick(-aim * shot_recoil)
	var shot_damage := damage
	if gun.has("heat_damage"):
		var by_heat: Vector2 = gun["heat_damage"]
		shot_damage = maxi(roundi(damage * lerpf(by_heat.x, by_heat.y, heat)), 1)
	if overheat_time > 0.0 and not is_cooled():
		heat = minf(heat + fire_interval / overheat_time, 1.0)
		overheated = heat >= 0.999  # Float sums fall just short of 1.
	gun_sprite.play_shot()
	trigger_pulls += 1
	for i in shot_pellets:
		var angle := 0.0
		if shot_pellets > 1:
			angle = lerpf(-shot_spread / 2.0, shot_spread / 2.0, i / float(shot_pellets - 1))
		elif shot_spread > 0.0:
			angle = randf_range(-shot_spread / 2.0, shot_spread / 2.0)
		var direction := aim.rotated(angle)
		var script: Script = shot_script.call() if shot_script.is_valid() else null
		var shot: Projectile = script.new() if script else Projectile.new()
		shot.direction = direction
		shot.damage = shot_damage
		shot.lifetime = shot_lifetime
		shot.speed = shot_speed
		shot.size = shot_size
		shot.knockback = shot_knockback
		shot.overkill = shot_overkill
		shot.shooter = self
		shot.trigger_pull = trigger_pulls
		shot.position = muzzle_position(direction)
		if shot_prepare.is_valid() and not shot_prepare.call(shot):
			shot.free()
			continue
		get_parent().add_child(shot)
		shot_fired.emit(shot)


func muzzle_position(direction: Vector2) -> Vector2:
	return global_position + gun_sprite.muzzle(direction)


## Tapping can't swing any faster than holding.
func _melee_held() -> bool:
	if bot:
		return bot.melee
	if device == Global.KEYBOARD:
		if keypad != null and is_instance_valid(keypad) \
				and keypad.station_actions(self).has(&"pick_lock"):
			return false
		return Input.is_action_pressed(&"melee")
	return Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > MELEE_TRIGGER_THRESHOLD


func melee_busy() -> bool:
	if is_instance_valid(_active_swing):
		return true
	return _melee_held() and not is_carrying() and not is_mounted() and not is_dead()


func _try_melee() -> void:
	var player_half := (body.size.x + body.size.y) / 4.0
	_melee_cooldown = maxf(_melee_cooldown + melee_interval, 0.0)
	melee_swung.emit()
	_play_swing_sound()
	var swing := MeleeSwing.new()
	swing.reach = player_half + melee_range
	swing.inner = player_half
	swing.arc = melee_arc
	swing.interval = melee_interval
	swing.speed = float(melee["interval"]) / maxf(melee_interval, 0.001)
	swing.weapon_type = melee.get("type", "")
	swing.clockwise = _swing_clockwise
	_swing_clockwise = not _swing_clockwise
	swing.rotation = body.rotation
	swing.attacker = self
	swing.damage = melee_damage
	swing.knockback = melee_knockback
	add_child(swing)
	_active_swing = swing
	swing_started.emit(swing)


func _play_swing_sound() -> void:
	if melee_interval < QUICK_SWING_INTERVAL:
		_quick_swing_sound.play()
	else:
		_slow_swing_sound.play()


func _swing_player(sounds: Array[AudioStream]) -> AudioStreamPlayer:
	var randomizer := AudioStreamRandomizer.new()
	randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	randomizer.random_pitch = 1.0
	for sound in sounds:
		randomizer.add_stream(-1, sound)
	var sound_player := AudioStreamPlayer.new()
	sound_player.stream = randomizer
	sound_player.bus = Global.SFX_BUS
	sound_player.volume_linear = SWING_VOLUME
	sound_player.max_polyphony = SWING_POLYPHONY
	add_child(sound_player)
	return sound_player


func equip_melee(id: String) -> void:
	melee = Melee.get_weapon(id)
	melee_id = melee["id"]
	melee_level = 0
	_recalculate_stats()
	melee_changed.emit(melee)


func tune_melee() -> void:
	melee_level = mini(melee_level + 1, Melee.MAX_LEVEL)
	_recalculate_stats()
	melee_changed.emit(melee)


func melee_name() -> String:
	return Melee.display_name(melee, melee_level)


func melee_stats(weapon: Dictionary, level: int = 0) -> Dictionary:
	return {
		"damage": maxi(Melee.upgraded_damage(weapon["damage"] * _stat_mult("melee_damage"), level), 1),
		"interval": weapon["interval"] / (_stat_mult("fire_rate") * Melee.level_mult("fire_rate", level))
			* CharacterClasses.perk(class_id, "melee_interval_mult", 1.0),
		"range": float(weapon["range"]) * Melee.level_mult("range", level)
			+ CharacterClasses.perk(class_id, "melee_reach_bonus", 0.0),
		"arc": deg_to_rad(weapon["arc"]),
		"knockback": weapon.get("knockback", 0) * _stat_mult("knockback"),
	}


func equip_gun(id: String) -> void:
	gun = Guns.get_gun(id)
	gun_id = gun["id"]
	gun_level = 0
	_recalculate_stats()
	heat = 0.0
	overheated = false
	if is_node_ready():
		gun_sprite.self_modulate = Color.WHITE
		gun_sprite.show_gun(gun["type"])
		_heat_bar.queue_redraw()
	gun_changed.emit(gun)


func tune_gun() -> void:
	gun_level = mini(gun_level + 1, Guns.MAX_LEVEL)
	_recalculate_stats()
	gun_changed.emit(gun)


func gun_name() -> String:
	return Guns.display_name(gun, gun_level)


func gun_stats(of_gun: Dictionary, level: int = 0) -> Dictionary:
	var speed: float = of_gun.get("speed", Projectile.SPEED)
	var heat_mod: Dictionary = ClassMod.mechanics(self).get("afterburner", {})
	var range_px: float = of_gun["range"] * _stat_mult("range") * Guns.level_mult("range", level) \
		* Kits.perk(self, "gun_range", 1.0)
	var base_damage: float = of_gun["damage"] * _stat_mult("ranged_damage") * Kits.perk(self, "gun_damage", 1.0)
	return {
		"damage": maxi(Guns.upgraded_damage(base_damage, level), 1),
		"pellets": int(of_gun.get("pellets", 1)),
		"interval": of_gun["interval"] / (_stat_mult("fire_rate") * Guns.level_mult("fire_rate", level)),
		"range": range_px,
		"lifetime": range_px / speed,
		"speed": speed,
		"size": of_gun.get("size", Projectile.SIZE),
		"spread": deg_to_rad(of_gun.get("spread", 0.0)),
		"knockback": of_gun.get("knockback", 0) * _stat_mult("knockback"),
		"recoil": float(of_gun.get("recoil", 0.0)),
		"overheat": float(of_gun.get("overheat", 0.0)) * float(heat_mod.get("heat", 1.0)),
		"lockout": float(of_gun.get("lockout", HEAT_LOCKOUT)) * float(heat_mod.get("cool", 1.0)),
		"overkill": bool(of_gun.get("overkill", false)),
	}


func add_points(amount: int) -> void:
	points += roundi(amount * score_multiplier)
	points_changed.emit(points)


func add_kill_points(amount: float) -> void:
	_kill_points_carry += amount * score_multiplier
	var whole := floori(_kill_points_carry + 0.001)
	_kill_points_carry -= whole
	points += whole
	points_changed.emit(points)


func record_kill() -> void:
	kills += 1
	var fangs := Items.owned(self, "vampire_fangs")
	if fangs > 0:
		_fang_kills += 1
		if _fang_kills >= Items.fang_kills(fangs):
			_fang_kills = 0
			heal(1, self)


func add_resources(amount: int) -> void:
	resources += amount
	_update_tightwad()
	resources_changed.emit(resources)


# "Full" pockets follow the shop's prices, or late in a run everyone would have
# them all the time.
func _update_tightwad() -> void:
	var most := Kits.perk(self, "tightwad")
	if most == 0.0:
		return
	var full := TIGHTWAD_FULL * Items.price_mult(shop_price_waves, self)
	var bonus := roundi(lerpf(-most, most, clampf(resources / full, 0.0, 1.0)))
	if bonus != tightwad_bonus:
		tightwad_bonus = bonus
		_recalculate_stats()


func harvest(amount: int) -> void:
	_harvest_carry += amount * harvest_rate
	var whole := int(_harvest_carry)
	_harvest_carry -= whole
	if whole > 0:
		add_resources(whole)


func receive_gift(amount: int, from: String) -> void:
	add_resources(amount)
	gift_received.emit(amount, from)


## Cashing leftovers in for points at the end of a run isn't shopping.
func spend_resources(amount: int, shopping := true) -> void:
	var paid := clampi(amount, 0, resources)
	resources = maxi(resources - amount, 0)
	_update_tightwad()
	resources_changed.emit(resources)
	if shopping and paid > 0 and is_inside_tree():
		var tracker := ChallengeTracker.find(self)
		if tracker:
			tracker.spent(self, paid)


func get_attribute(id: String) -> int:
	return attributes.get(id, CharacterClasses.default_value(id))


func stat_cap(id: String) -> int:
	return raised_caps.get(id, CharacterClasses.MAX_VALUE)


func change_attribute(id: String, delta: int) -> void:
	set_attribute(id, get_attribute(id) + delta)


func set_attribute(id: String, value: int) -> void:
	attributes[id] = CharacterClasses.clamp_attribute(id, value, stat_cap(id))
	_recalculate_stats()
	health_changed.emit(health)
	attributes_changed.emit(attributes)


## Engineering isn't cached here: it's read when equipment is used.
func _recalculate_stats() -> void:
	var old_max := max_health
	max_health = get_attribute("lives") * CharacterClasses.HALVES_PER_HEART
	if is_inside_tree() and not is_dead():
		health = clampi(health + maxi(max_health - old_max, 0), 0, max_health)

	move_speed = SPEED * _stat_mult("speed")
	hit_cooldown = CharacterClasses.perk(class_id, "hit_cooldown", HIT_COOLDOWN)
	var stats := gun_stats(gun, gun_level)
	damage = stats["damage"]
	fire_interval = stats["interval"]
	shot_range = stats["range"]
	shot_lifetime = stats["lifetime"]
	shot_pellets = stats["pellets"]
	shot_spread = stats["spread"]
	shot_speed = stats["speed"]
	shot_size = stats["size"]
	shot_knockback = stats["knockback"]
	shot_overkill = stats["overkill"]
	shot_recoil = stats["recoil"]
	overheat_time = stats["overheat"]
	overheat_lockout = stats["lockout"]
	var melee_now := melee_stats(melee, melee_level)
	melee_damage = melee_now["damage"]
	melee_interval = melee_now["interval"]
	melee_range = melee_now["range"]
	melee_arc = melee_now["arc"]
	melee_knockback = melee_now["knockback"]
	harvest_rate = _stat_mult("harvesting")
	magnet_reach = sqrt(CharacterClasses.stat_multiplier(
		mini(boosted_attribute("harvesting"), CharacterClasses.MAX_VALUE)))
	# The ground a blast covers grows as its damage does.
	blast_reach = sqrt(_stat_mult("ranged_damage"))
	block_chance = CharacterClasses.block_chance(boosted_attribute("armor"))
	extra_damage_chance = CharacterClasses.extra_damage_chance(boosted_attribute("armor"))


func _stat_mult(attribute_id: String) -> float:
	return CharacterClasses.stat_multiplier(boosted_attribute(attribute_id), attribute_id)


## Only the stat itself stops at its cap. What a kit, mod or piece of equipment
## adds for a while counts in full on top, or it would do nothing for a player
## who has built that stat up.
func boosted_attribute(id: String) -> int:
	var value := CharacterClasses.clamp_attribute(id, get_attribute(id), stat_cap(id))
	if id == "fire_rate":
		value += tightwad_bonus
	for effects: Dictionary in _boosts.values():
		value += int(effects.get(id, 0))
	return value


## Without `on_hud`, whoever adds it puts it on the HUD some other way.
func add_boost(source: Object, effects: Dictionary, on_hud := true) -> void:
	_boosts[source.get_instance_id()] = effects
	if on_hud:
		_hud_boosts[source.get_instance_id()] = effects
	_recalculate_stats()


func remove_boost(source: Object) -> void:
	_hud_boosts.erase(source.get_instance_id())
	if _boosts.erase(source.get_instance_id()):
		_recalculate_stats()


func hud_boosts() -> Array:
	return _hud_boosts.values()


func is_boosted() -> bool:
	return not _boosts.is_empty()


func reset_melee_cooldown() -> void:
	_melee_cooldown = 0.0


## Never banks a shot: the wait stops at 0.
func shorten_fire_cooldown(seconds: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - seconds, 0.0)


func extend_invulnerability(seconds: float) -> void:
	_hit_cooldown = maxf(_hit_cooldown, seconds)


func restore_all_lives() -> void:
	if is_dead():
		revive(max_health)
		return
	health = max_health
	health_changed.emit(health)


func revive(with_health: int = CharacterClasses.HALVES_PER_HEART) -> void:
	if not is_dead():
		return
	if is_dashing():
		_end_dash()
	health = clampi(with_health, 1, max_health)
	_hit_cooldown = hit_cooldown
	add_to_group("players")
	collision_layer = _live_collision_layer
	sprite.clear_flash()
	sprite.dimmed = false
	gun_sprite.set_dimmed(false)
	if is_instance_valid(_death_marker):
		_death_marker.queue_free()
	_death_marker = null
	health_changed.emit(health)
	revived.emit()


func take_hit(amount: int = 1, hit_position: Vector2 = global_position) -> void:
	if is_dead() or dummy or safe:
		return
	health = maxi(health - maxi(amount, 1), 0)
	_hit_cooldown = hit_cooldown
	health_changed.emit(health)
	_flash()
	Global.play_sfx(HURT_SOUNDS.pick_random(), HURT_VOLUME)
	if is_dead():
		_die(hit_position)


func record_damage(amount: float, kind := DamageStats.EQUIPMENT) -> void:
	if amount <= 0.0:
		return
	damage_by_kind[kind] = float(damage_by_kind.get(kind, 0.0)) + amount
	damage_total += amount
	var now := _dps_now()
	var i := now % _dps_damage.size()
	if _dps_slice[i] != now:
		_dps_slice[i] = now
		_dps_damage[i] = 0.0
	_dps_damage[i] += amount


func dps() -> float:
	var now := _dps_now()
	var sum := 0.0
	for i in _dps_damage.size():
		if now - _dps_slice[i] < _dps_damage.size():
			sum += _dps_damage[i]
	return sum / DPS_WINDOW


func _dps_now() -> int:
	if _dps_damage.is_empty():
		var count := roundi(DPS_WINDOW / DPS_SLICE)
		_dps_damage.resize(count)
		_dps_slice.resize(count)
		_dps_slice.fill(-count)
	@warning_ignore("integer_division")
	return Time.get_ticks_msec() / roundi(DPS_SLICE * 1000.0)


func hurt_by(amount: int, hit_position: Vector2 = global_position) -> void:
	if is_dead() or dummy or safe or _hit_cooldown > 0.0:
		return
	if hit_filter.is_valid() and hit_filter.call(amount, hit_position):
		_block_hit()
	elif randf() < block_chance:
		_block_hit()
	else:
		take_hit(maxi(amount, 1) + _armor_extra(), hit_position)


## Armor and shields can't stop a fully built boss rampage.
func hurt_unblockable(amount: int, hit_position: Vector2 = global_position) -> void:
	if is_dead() or dummy or safe or _hit_cooldown > 0.0:
		return
	take_hit(maxi(amount, 1) + _armor_extra(), hit_position)


func _armor_extra() -> int:
	return 1 if extra_damage_chance > 0.0 and randf() < extra_damage_chance else 0


static func _contact_damage(enemy: Node) -> int:
	var amount: Variant = enemy.get("contact_damage")
	return int(amount) if amount != null else 1


func _block_hit() -> void:
	_hit_cooldown = hit_cooldown
	_flash(BLOCK_FLASH_COLOR)
	Global.play_sfx(DODGE_SOUND, DODGE_VOLUME)


func _touching_enemy() -> Node2D:
	for other in hurtbox.get_overlapping_bodies():
		# Objective structures (nests) are shot like enemies but don't hurt.
		if not other.is_in_group("enemies") or other.is_in_group("objective_structures"):
			continue
		var amount: Variant = other.get("contact_damage")
		if amount != null and int(amount) <= 0:
			continue
		if other.has_method("is_frozen") and other.is_frozen():
			continue
		if not _contact_shields.is_empty() and other is CharacterBody2D:
			continue
		return other
	return null


func _flash(flash_color: Color = FLASH_COLOR) -> void:
	sprite.flash(flash_color, FLASH_HOLD, FLASH_FADE)


func _die(hit_position: Vector2) -> void:
	deaths += 1
	velocity = Vector2.ZERO
	if is_tossed():
		sprite.position = _toss.sprite_at
		gun_sprite.position = _toss.gun_at
		_toss = null
	remove_from_group("players")
	# Nothing bumps into a knocked-out player (they'd block a keypad, a doorway...).
	_live_collision_layer = collision_layer
	collision_layer = 0
	sprite.dimmed = true
	gun_sprite.set_dimmed(true)

	_death_marker = DeathMarker.new()
	_death_marker.color = color
	get_parent().add_child(_death_marker)
	# Not where the hit landed.
	_death_marker.global_position = global_position

	died.emit(hit_position)


func _read_direction() -> Vector2:
	if bot:
		return bot.move
	if device == Global.KEYBOARD:
		return Input.get_vector("left", "right", "up", "down")

	var stick := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if stick.length() < STICK_DEADZONE:
		stick = Vector2.ZERO
	var dpad := Vector2(
		float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT))
			- float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN))
			- float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP)))
	return (stick + dpad).limit_length(1.0)


func display_name() -> String:
	@warning_ignore("static_called_on_instance")
	return Global.player_label(player_index, player_name)
