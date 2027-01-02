extends Area2D
## In a Campaign Squads game the game a pickup dropped in owns it and the others
## show a mirror, so only the first squad to ask for it gets it.

signal collected(collector: Node)

const RADIUS := 3.0
const ART_SIZE := 8.0
const ResourceIcon := preload("res://game/ui/resource_icon.gd")
const FrameGroups := preload("res://game/core/frame_groups.gd")
const MAGNET_RADIUS := 36.0
## It keeps speeding up, so it always catches even a fast player running away.
const MAGNET_START_SPEED := 40.0
const MAGNET_ACCEL := 500.0
var blocked_by := 0
var share: Node
var share_id := -1
var owner_squad := -1
var is_mirror := false

var _taken := false
var _target: Node2D
var _speed := 0.0
var _claimed := false
var _granted := false
## Hidden meanwhile, so the player sees it caught at once.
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

	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	# Knocked-out players leave the "players" group.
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


func pull_to(player: Node2D) -> bool:
	if _taken or _waiting or not _clear_to(player) \
			or (is_instance_valid(_target) and _target != player):
		return false
	if _target == null:
		_target = player
		_speed = MAGNET_START_SPEED
		_caught(player)
	return true


func _caught(_by: Node2D) -> void:
	if share and not _claimed:
		_claimed = true
		share.pickup_caught(self)


func _player_in_reach() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for player: Node2D in FrameGroups.nodes(get_tree(), &"players"):
		var reach: float = player.magnet_reach if player is Player else 1.0
		var dist := global_position.distance_to(player.global_position)
		if dist <= MAGNET_RADIUS * reach and dist < best_dist \
				and _clear_to(player):
			best = player
			best_dist = dist
	return best


func _clear_to(player: Node2D) -> bool:
	if blocked_by == 0:
		return true
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position,
		blocked_by)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _on_body_entered(body: Node) -> void:
	# Knocked-out players leave the "players" group.
	if not body.is_in_group("players"):
		return
	_caught(body)
	collect(body)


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


func grant() -> void:
	_granted = true
	var to: Node = _waiting_for if _waiting else _target
	collect(to if is_instance_valid(to) else null)


func vanish() -> void:
	if _taken:
		return
	_taken = true
	remove_from_group("pickups")
	remove_from_group("pickup_mirrors")
	queue_free()


func _draw() -> void:
	ResourceIcon.draw_dot(self, Vector2.ZERO, ART_SIZE)
