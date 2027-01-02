extends Node
## Projectiles only look for enemies, so something else has to stop them at
## walls.

const BraidTuning := preload("res://game/braid/braid_tuning.gd")

var _query := PhysicsRayQueryParameters2D.new()


func _ready() -> void:
	# Before the projectiles' own _physics_process (lower runs first).
	process_physics_priority = -100
	_query.collision_mask = BraidTuning.WALL_LAYER
	_query.hit_from_inside = true  # It may be fired with the muzzle in a wall.


func _physics_process(delta: float) -> void:
	var space := get_viewport().world_2d.direct_space_state
	for shot: Node2D in get_tree().get_nodes_in_group("projectiles"):
		# Other squads' shots, shown just for show, stop at walls too.
		if shot.is_queued_for_deletion():
			continue
		# A modded Shockwave goes through walls into the next lane.
		if shot.get("through_walls"):
			continue
		var from := shot.global_position
		_query.from = from
		_query.to = from + shot.direction * shot.speed * delta
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			continue
		# An enemy in front of the wall still gets hit (the shot does that
		# itself).
		if shot.enemy_between(from, hit["position"]) != null:
			continue
		# A modded shot may bounce (or leave something where it stops).
		if shot.on_wall(hit["position"], hit["normal"]):
			continue
		shot.set_physics_process(false)
		shot.remove_from_group("projectiles")
		shot.queue_free()
