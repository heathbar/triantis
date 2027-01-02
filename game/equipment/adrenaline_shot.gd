extends Deployable

const COLOR := Color(1.0, 0.35, 0.45)
const RING_RADIUS := 13.0

var _pulse := 0.0


func _ready() -> void:
	super()
	if ghost:
		return
	# The group also holds things that aren't Deployables (blasts, spike traps).
	for other in get_tree().get_nodes_in_group("deployables"):
		if other != self and other is Deployable and other.kind == kind \
				and other.owner_player == owner_player:
			other.expire()
	if is_instance_valid(owner_player):
		owner_player.add_boost(self, {
			"speed": int(stats.get("speed", 0)),
			"fire_rate": int(stats.get("fire_rate", 0)),
			"armor": int(stats.get("armor", 0)),
		})


func melee_kill() -> void:
	if stats.has("kill_secs"):
		duration = minf(duration + stats["kill_secs"], maxf(stats["longest"], duration))


func ghost_state() -> float:
	return duration


func _exit_tree() -> void:
	if is_instance_valid(owner_player):
		owner_player.remove_boost(self)


func _ghost_tick(delta: float) -> void:
	_pulse += delta
	if ghost_value > 0.0:
		duration = ghost_value
	queue_redraw()


func _tick(delta: float) -> void:
	_pulse += delta
	if is_instance_valid(owner_player):
		global_position = owner_player.global_position
		# The recharge only starts once the boost wears off.
		owner_player.equipment_cooldown = owner_player.equipment_cooldown_total
	queue_redraw()


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(_pulse * 12.0)
	var glow := COLOR
	glow.a = 0.12 + 0.12 * beat
	draw_circle(Vector2.ZERO, RING_RADIUS + beat * 2.0, glow)
	draw_time_ring(RING_RADIUS + 3.0, COLOR, 1.0)
