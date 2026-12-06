extends Area2D
## A resource dropped by an eliminated enemy: a small dark blue dot with a
## white rim. The first living player to touch it collects it; the game
## (game_base.gd) gives it to them, and each of their squad mates gets a
## copy by chance (SQUAD_COPY_CHANCE there).
## Living players also pull nearby pickups in (a magnet whose reach grows with
## their harvesting attribute); once caught, a pickup chases that player,
## speeding up, until it reaches them.
##
## Campaign Squads game: every pickup shows up in every squad's game
## (scripts/braid/braid_link.gd). The game it dropped in owns it; the others
## show a copy (is_mirror) that only the owner squad may take for the first
## CLAIM_TIME seconds. Catching a copy asks the owner for it, and only the
## first squad to ask gets it (`share` handles that).

signal collected(collector: Node)

const RADIUS := 3.0
## White rim so the dot stands out against the ground.
const OUTLINE_WIDTH := 1.0
const ResourceIcon := preload("res://scripts/ui/resource_icon.gd")
## Magnet reach (pixels, from the player's centre) at average harvesting. It
## scales with the square root of the player's harvest rate: about 16px at
## -100 harvesting, 51px at +50, 72px at +100.
const MAGNET_RADIUS := 36.0
## A caught pickup starts at this speed (px/s) and keeps speeding up, so it
## always catches even a fast player running away.
const MAGNET_START_SPEED := 40.0
const MAGNET_ACCEL := 500.0
## Shared pickups: seconds only the squad whose game it dropped in may take
## it. Other squads see it dimmed (CLAIM_ALPHA) until then.
const CLAIM_TIME := 3.0
const CLAIM_ALPHA := 0.4

## Physics layers the magnet can't pull through (Braid walls and window
## glass); 0 pulls through anything.
var blocked_by := 0
## Shared pickups: the link that settles who gets it (braid_link.gd), else null.
var share: Node
## Shared pickups: its id in its owner's game, and the owner squad.
var share_id := -1
var owner_squad := -1
## True for another squad's pickup shown in our game.
var is_mirror := false

var _taken := false
## The player this pickup is flying to (null until one comes in range).
var _target: Node2D
var _speed := 0.0
var _age := 0.0
## A mirror: we've asked its owner for it.
var _claimed := false
## A mirror: its owner said it's ours.
var _granted := false
## A mirror that reached its player before the owner answered: hidden, and
## given to `_waiting_for` when the answer comes.
var _waiting := false
var _waiting_for: Node


func _ready() -> void:
	# Our own pickups are swept up and swallowed by the tide; mirrors only go
	# when their owner says so.
	add_to_group("pickup_mirrors" if is_mirror else "pickups")
	z_index = 5
	collision_layer = 0
	collision_mask = PhysicsLayers.PLAYERS
	monitorable = false
	if is_mirror:
		modulate.a = CLAIM_ALPHA

	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _claimable():
		return
	modulate.a = 1.0
	# Knocked-out players leave the "players" group: let go of them.
	if _target and (not is_instance_valid(_target) or not _target.is_in_group("players")):
		_target = null
	if not _target:
		_target = _player_in_reach()
		if not _target:
			return
		_speed = MAGNET_START_SPEED
		_caught(_target)
	_speed += MAGNET_ACCEL * delta
	global_position = global_position.move_toward(_target.global_position, _speed * delta)


## Whether our players may take it yet (a mirror waits out CLAIM_TIME).
func _claimable() -> bool:
	return not is_mirror or _age >= CLAIM_TIME


## A player of ours caught it: tell the link (it asks the owner for a mirror,
## and tells everyone our own one is taken).
func _caught(by: Node2D) -> void:
	if share and not _claimed:
		_claimed = true
		share.pickup_caught(self)


## The nearest living player whose magnet reaches this pickup, or null.
func _player_in_reach() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for player: Node2D in get_tree().get_nodes_in_group("players"):
		var rate: float = player.harvest_rate if player is Player else 1.0
		var dist := global_position.distance_to(player.global_position)
		if dist <= MAGNET_RADIUS * sqrt(maxf(rate, 0.0)) and dist < best_dist \
				and _clear_to(player):
			best = player
			best_dist = dist
	return best


## True unless a wall (or glass) in `blocked_by` stands between us and `player`.
func _clear_to(player: Node2D) -> bool:
	if blocked_by == 0:
		return true
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position,
		blocked_by)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _on_body_entered(body: Node) -> void:
	# Only living players (knocked-out ones leave the "players" group).
	if not body.is_in_group("players") or not _claimable():
		return
	_caught(body)
	collect(body)


## Gives this pickup out to `collector` (null: no one in particular, as when
## the leftovers are swept up at the end of a wave). A mirror only goes once
## its owner says it's ours (grant()).
func collect(collector: Node = null) -> void:
	if _taken:
		return
	if is_mirror and not _granted:
		if _claimed:
			_waiting = true
			_waiting_for = collector
			visible = false
			set_physics_process(false)
		return
	_taken = true
	collected.emit(collector)
	queue_free()


## A mirror: its owner says it's ours.
func grant() -> void:
	_granted = true
	var to: Node = _waiting_for if _waiting else _target
	collect(to if is_instance_valid(to) else null)


## Removes it without giving it to anyone (another squad got it, or the tide).
func vanish() -> void:
	if _taken:
		return
	_taken = true
	remove_from_group("pickups")
	remove_from_group("pickup_mirrors")
	queue_free()


func _draw() -> void:
	ResourceIcon.draw_dot(self, Vector2.ZERO, RADIUS, OUTLINE_WIDTH)
