extends "res://game/equipment/cluster_grenade.gd"

const ART := preload("res://assets/weapons/equipment/flashbang.png")
const BANG := preload("res://assets/weapons/equipment/flashbang.wav")
const BANG_VOLUME := 0.2
const FLASH_TIME := 0.45

var _flash := 0.0


func _ready() -> void:
	super()
	if not ghost and is_instance_valid(owner_player):
		_to = throw_spot(_from, Vector2.from_angle(owner_player.body.rotation), stats["throw"],
			owner_player.move_bounds)


func _ghost_tick(delta: float) -> void:
	if _landed:
		_flash += delta
		queue_redraw()
	else:
		super(delta)


func _tick(delta: float) -> void:
	if not _landed:
		super(delta)
		return
	_flash += delta
	if _flash >= FLASH_TIME:
		expire()
	queue_redraw()


func _burst() -> void:
	_landed = true
	Global.play_sfx(BANG, BANG_VOLUME)
	for enemy in enemies_within(global_position, stats["radius"]):
		if not enemy is BossBody and enemy.has_method("apply_slow"):
			enemy.apply_slow(0.02, stats["stun"])


func _draw() -> void:
	var t := minf(_flight / FLIGHT_TIME, 1.0)
	if not _landed:
		draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2(0, -ARC_HEIGHT * 4.0 * t * (1.0 - t)).round(), int(t * 6.0) * PI / 2.0)
		draw_centered(ART)
		draw_set_transform(Vector2.ZERO, 0.0)
		return
	if _flash >= FLASH_TIME:
		return
	var k := _flash / FLASH_TIME
	var radius: float = stats["radius"]
	draw_circle(Vector2.ZERO, radius * minf(0.6 + k, 1.0), Color(1.0, 0.98, 0.85, 0.75 * (1.0 - k)))
	draw_circle(Vector2.ZERO, radius * 0.45 * (1.0 - k), Color(1, 1, 1, 1.0 - k))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.9 * (1.0 - k)), 2.0)
	for i in 10:
		var out := Vector2.from_angle(TAU * i / 10.0 + 0.2)
		draw_line(out * radius * (0.3 + 0.5 * k), out * radius * (0.45 + 0.55 * k), Color(1, 1, 1, 1.0 - k), 1.0)
