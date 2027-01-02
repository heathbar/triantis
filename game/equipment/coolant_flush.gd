extends Deployable

const ModArt := preload("res://game/class_mods/mod_art.gd")
const COLOR := Color(0.6, 0.9, 1.0)
const HISS := preload("res://assets/weapons/equipment/coolant_flush.wav")
const HISS_VOLUME := 0.12
const CLOUD_TIME := 0.7
const PUFFS := 14
const WISPS := 4
const WISP_TIME := 0.8


func _ready() -> void:
	super()
	z_index = 6
	if ghost:
		return
	if is_instance_valid(owner_player):
		owner_player.set_cooled(self, true)
	Global.play_sfx(HISS, HISS_VOLUME)
	for enemy in enemies_within(global_position, stats["radius"]):
		if enemy is BossBody or not enemy.has_method("apply_slow"):
			continue
		var away := global_position.direction_to(enemy.global_position)
		enemy.apply_knockback((away if away != Vector2.ZERO else Vector2.RIGHT) * stats["knockback"])
		enemy.apply_slow(stats["slow"], stats["slow_secs"])


func _exit_tree() -> void:
	if not ghost and is_instance_valid(owner_player):
		owner_player.set_cooled(self, false)


func _tick(_delta: float) -> void:
	if not is_instance_valid(owner_player) or owner_player.is_dead():
		expire()
		return
	global_position = owner_player.global_position
	queue_redraw()


func _draw() -> void:
	var frames := ModArt.frames("steam")
	if frames.is_empty():
		return
	if _age < CLOUD_TIME:
		var k := _age / CLOUD_TIME
		var out := 1.0 - pow(1.0 - k, 3.0)
		for i in PUFFS:
			var a := TAU * i / PUFFS + 0.3 * sin(i * 2.4)
			var reach: float = stats.get("radius", 60.0) * out * (0.65 + 0.35 * fposmod(i * 0.618, 1.0))
			draw_centered(frames[mini(int(k * frames.size()), frames.size() - 1)],
				(Vector2.from_angle(a) * reach).round(), Color(1, 1, 1, 0.9 * (1.0 - k * k)))
	for i in WISPS:
		var t := fposmod(_age / WISP_TIME + float(i) / WISPS, 1.0)
		var at := Vector2(6.0 * sin(i * 2.1 + floorf(_age / WISP_TIME + float(i) / WISPS)), -4.0 - 16.0 * t)
		draw_centered(frames[mini(1 + int(t * (frames.size() - 1)), frames.size() - 1)], at.round(),
			Color(1, 1, 1, 0.55 * (1.0 - t)))
	draw_time_ring(14.0, COLOR, 1.0)
