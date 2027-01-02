extends Deployable

const Projectile := preload("res://game/weapons/projectile.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")

const TurretArt := preload("res://game/equipment/turret_art.gd")
const FLASH_TIME := 0.05
const FLASH := Color(1.0, 0.86, 0.45)
const SIZE := 22.0
const SHOT_SPEED := 480.0
const SOUND_TYPE := "minigun"
const SOUND_POLYPHONY := 3
## Drones round one player see an enemy at the same moment and fire in step, and
## the same sound started together just adds up louder. So turrets and drones
## share a limit; one alone, even at its fastest, is always heard.
const SHARED_SHOTS := 3
const SHARED_WINDOW_MS := 250
const SHOT_GAP_MS := 60

static var _heard: Array[int] = []

var _cooldown := 0.0
var _aim := 0.0
var _flash := 0.0
var _sound: AudioStreamPlayer


func _ready() -> void:
	super()
	if ghost:
		return
	_sound = AudioStreamPlayer.new()
	_sound.stream = PlayerGun.shot_sound(SOUND_TYPE)
	_sound.volume_linear = PlayerGun.shot_volume(SOUND_TYPE)
	_sound.bus = Global.SFX_BUS
	_sound.max_polyphony = SOUND_POLYPHONY
	add_child(_sound)


func can_hurry() -> bool:
	return true


func _tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - _recharge(delta), 0.0)
	_flash = maxf(_flash - delta, 0.0)
	var target := _nearest_target()
	if target:
		_aim = global_position.direction_to(target.global_position).angle()
		if _cooldown == 0.0:
			_fire()
	queue_redraw()


func ghost_state() -> float:
	return _aim


func _ghost_tick(_delta: float) -> void:
	_aim = ghost_value
	queue_redraw()


func _nearest_target() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for enemy in enemies_within(global_position, stats["range"]):
		var d := global_position.distance_squared_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func _fire() -> void:
	_cooldown = stats["interval"]
	var direction := Vector2.from_angle(_aim)
	var shot := Projectile.new()
	shot.direction = direction
	shot.damage = int(stats["damage"])
	shot.knockback = stats.get("knockback", 0.0)
	shot.speed = SHOT_SPEED
	# A little past the range, so it reaches an enemy at the edge of it.
	shot.lifetime = (stats["range"] + 30.0) / SHOT_SPEED
	shot.size = Vector2(4, 2)
	shot.shooter = credit()
	shot.from_equipment = true
	shot.source_kind = kind
	shot.position = global_position + _muzzle()
	get_parent().add_child(shot)
	if may_sound(Time.get_ticks_msec()):
		_sound.play()
	_flash = FLASH_TIME


static func may_sound(now: int) -> bool:
	while not _heard.is_empty() and now - _heard[0] >= SHARED_WINDOW_MS:
		_heard.pop_front()
	if _heard.size() >= SHARED_SHOTS:
		return false
	if not _heard.is_empty() and now - _heard[-1] < SHOT_GAP_MS:
		return false
	_heard.append(now)
	return true


func _muzzle() -> Vector2:
	return TurretArt.muzzle(_aim, TurretArt.MINI_TIP if _is_mini() else TurretArt.TIP)


func _is_mini() -> bool:
	return kind == "mini_turret"


func _draw() -> void:
	var color := owner_color()
	var range_color := color
	range_color.a = 0.15
	draw_arc(Vector2.ZERO, stats.get("range", 0.0), 0.0, TAU, 64, range_color, 1.0)
	TurretArt.draw(self, Vector2.ZERO, _aim, TurretArt.MINI_SHEET if _is_mini() else TurretArt.SHEET)
	if _flash > 0.0:
		var tip := _muzzle()
		draw_circle(tip, 2.5, Color(FLASH, 0.8))
		draw_circle(tip, 1.2, Color.WHITE)
	draw_hurry(Vector2.ZERO, SIZE / 2.0 + 5.0)
	draw_time_ring(SIZE / 2.0 + 3.0, color.lightened(0.3))
	draw_pack_up_hint()
