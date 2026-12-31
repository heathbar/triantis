extends Deployable
## Turret: stands where it was placed and shoots the nearest enemy in range.
## Its shots are the owner's (they get the kills). Engineering raises its
## range and fire rate (game/equipment/equipment.gd).

const Projectile := preload("res://game/weapons/projectile.gd")
const PlayerGun := preload("res://game/player/player_gun.gd")

## The art: a sentry gun on a tripod, drawn aimed at its target, with its
## head's pivot on the turret's position. Shots start at its muzzle.
const TurretArt := preload("res://game/equipment/turret_art.gd")
## A muzzle flash this long (seconds) after each shot.
const FLASH_TIME := 0.05
const FLASH := Color(1.0, 0.86, 0.45)
## For the time ring round it.
const SIZE := 22.0
const SHOT_SPEED := 480.0
## It sounds like a minigun (at the minigun's volume: PlayerGun.SHOT_SOUNDS).
const SOUND_TYPE := "minigun"
## Overlapping shot sounds allowed (Engineering makes it fire faster).
const SOUND_POLYPHONY := 3
## Every turret and drone together sounds at most SHARED_SHOTS shots in any
## SHARED_WINDOW_MS (about the loud part of the shot), and never two closer
## than SHOT_GAP_MS: drones round one player see an enemy at the same moment
## and fire in step, and the same sound started together just adds up
## louder. Shots past that fire silently. One alone, even at its fastest
## (Engineering +100), is always heard.
const SHARED_SHOTS := 3
const SHARED_WINDOW_MS := 250
const SHOT_GAP_MS := 60

## When (Time.get_ticks_msec) the turret and drone shots heard in the last
## SHARED_WINDOW_MS started, oldest first: shared by them all.
static var _heard: Array[int] = []

var _cooldown := 0.0
var _aim := 0.0
var _flash := 0.0
var _sound: AudioStreamPlayer


func _ready() -> void:
	super()
	if ghost:
		return  # Ghosts never fire.
	_sound = AudioStreamPlayer.new()
	_sound.stream = PlayerGun.shot_sound(SOUND_TYPE)
	_sound.volume_linear = PlayerGun.shot_volume(SOUND_TYPE)
	_sound.bus = Global.SFX_BUS
	_sound.max_polyphony = SOUND_POLYPHONY
	add_child(_sound)


func _tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	var target := _nearest_target()
	if target:
		_aim = global_position.direction_to(target.global_position).angle()
		if _cooldown == 0.0:
			_fire()
	queue_redraw()


## Ghosts (another squad's, in a Squads game) turn the way the real one
## aims, and never fire.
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
	shot.position = global_position + _muzzle()  # before add_child
	get_parent().add_child(shot)
	if may_sound(Time.get_ticks_msec()):
		_sound.play()
	_flash = FLASH_TIME


## Whether a turret or drone shot at `now` (msec) is heard (see SHARED_SHOTS);
## if it is, it counts against the rest.
static func may_sound(now: int) -> bool:
	while not _heard.is_empty() and now - _heard[0] >= SHARED_WINDOW_MS:
		_heard.pop_front()
	if _heard.size() >= SHARED_SHOTS:
		return false
	if not _heard.is_empty() and now - _heard[-1] < SHOT_GAP_MS:
		return false
	_heard.append(now)
	return true


## Where shots start, from the turret's position (the Drone has its own).
func _muzzle() -> Vector2:
	return TurretArt.muzzle(_aim)


func _draw() -> void:
	var color := owner_color()
	# Range: a faint line round the edge, like the Tesla Coil's.
	var range_color := color
	range_color.a = 0.15
	draw_arc(Vector2.ZERO, stats.get("range", 0.0), 0.0, TAU, 64, range_color, 1.0)
	TurretArt.draw(self, Vector2.ZERO, _aim)
	if _flash > 0.0:
		var tip := TurretArt.muzzle(_aim)
		draw_circle(tip, 2.5, Color(FLASH, 0.8))
		draw_circle(tip, 1.2, Color.WHITE)
	draw_time_ring(SIZE / 2.0 + 3.0, color.lightened(0.3))
	draw_pack_up_hint()
