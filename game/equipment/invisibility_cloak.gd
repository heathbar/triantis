extends Deployable
## Invisibility Cloak: worn by its owner for its duration, not left in the
## world. While it's on the owner is drawn see-through (CLOAKED_ALPHA) and
## enemies can't hurt them by touching them (Player.set_contact_shield, the
## same rule as the Riot Shield: bosses still can). Shots, sprays,
## explosions and mortars still hurt as usual. Enemies can't see them either:
## they leave them be (going after someone else, or to the spot they last saw
## someone and waiting there: game/enemies/enemy_base.gd), the owner's
## players group "cloaked" and, in other squads' games, the ghost's group
## "cloak_ghosts" (see hides). Bosses still see them. A second use while one is on
## replaces it (the clock starts over). Engineering makes it last longer and
## recharge faster (game/equipment/equipment.gd).

const COLOR := Color(0.75, 0.7, 1.0)
## The owner's opacity while cloaked.
const CLOAKED_ALPHA := 0.5
const RING_RADIUS := 12.0
## Another squad's player counts as under a ghost cloak within this of it
## (both are eased between that squad's reports, so they drift a little).
const GHOST_MATCH := 16.0

var _shimmer := 0.0


func _ready() -> void:
	super()
	z_index = 5
	if ghost:
		add_to_group(&"cloak_ghosts")  # Another squad's: the shimmer, and hides.
		return
	# The group also holds things that aren't Deployables (blasts, spike traps).
	for other in get_tree().get_nodes_in_group("deployables"):
		if other != self and other is Deployable and other.kind == kind \
				and other.owner_player == owner_player:
			other.expire()
	if is_instance_valid(owner_player):
		owner_player.set_contact_shield(self, true)
		owner_player.modulate.a = CLOAKED_ALPHA
		owner_player.add_to_group(&"cloaked")


func _exit_tree() -> void:
	if ghost or not is_instance_valid(owner_player):
		return
	owner_player.set_contact_shield(self, false)
	# Only fade back in if no newer cloak of theirs is still on.
	for other in get_tree().get_nodes_in_group("deployables"):
		if other != self and other is Deployable and other.kind == kind \
				and other.owner_player == owner_player and not other.is_queued_for_deletion():
			return
	owner_player.modulate.a = 1.0
	owner_player.remove_from_group(&"cloaked")


## Whether enemies can't see `player` (one of ours, or another squad's shown
## here) for a cloak: ours in "cloaked", theirs with a cloak ghost from
## `ghosts` (the "cloak_ghosts" group) on them.
static func hides(player: Node2D, ghosts: Array) -> bool:
	if player.is_in_group(&"cloaked"):
		return true
	if not player.is_in_group(&"remote_players"):
		return false
	for g: Variant in ghosts:
		if is_instance_valid(g) and not g.is_queued_for_deletion() \
				and g.global_position.distance_squared_to(player.global_position) < GHOST_MATCH * GHOST_MATCH:
			return true
	return false


func _ghost_tick(delta: float) -> void:
	_shimmer += delta
	queue_redraw()


func _tick(delta: float) -> void:
	_shimmer += delta
	if not is_instance_valid(owner_player) or owner_player.is_dead():
		expire()
		return
	global_position = owner_player.global_position
	owner_player.modulate.a = CLOAKED_ALPHA
	queue_redraw()


func _draw() -> void:
	# A faint wobbling outline where the owner is, so they can still find
	# themselves.
	var wobble := 0.5 + 0.5 * sin(_shimmer * 6.0)
	var c := COLOR
	c.a = 0.15 + 0.15 * wobble
	draw_arc(Vector2.ZERO, RING_RADIUS + wobble, 0.0, TAU, 24, c, 1.0)
	draw_time_ring(RING_RADIUS + 4.0, COLOR, 1.0)
