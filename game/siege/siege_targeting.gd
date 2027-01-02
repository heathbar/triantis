extends RefCounted

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")

## "together" is the fewest that come in one pack (siege_packs.gd): towers stop a
## couple of ordinary enemies, so fewer than this are no threat, and many more of
## the big ones too much of one.
const ROLES := {
	"grunt": {"sight": 110.0, "together": 5, "player": 2.0, "lures": true},
	"splitter": {"sight": 110.0, "together": 2, "player": 2.0, "lures": true},
	"runner": {"sight": 0.0, "together": 5, "player": 0.0, "lures": false},
	"swarmling": {"sight": 200.0, "together": 10, "player": 3.0, "lures": false},
	"brute": {"sight": 130.0, "together": 2, "player": 1.0, "lures": true, "wall_mult": 2.0},
	"charger": {"sight": 150.0, "together": 2, "player": 2.0, "lures": true, "built_mult": 3.0},
	"bomber": {"sight": 150.0, "together": 3, "player": 1.5, "lures": true},
	"shooter": {"sight": 170.0, "together": 3, "player": 2.0, "lures": true},
	"grenadier": {"sight": 170.0, "together": 2, "player": 2.0, "lures": true, "lobs": true},
	"sprayer": {"sight": 150.0, "together": 3, "player": 1.5, "lures": true, "jams": true},
}
const LURE_WANT := 10.0
const MIN_DIST := 20.0

var game: Node
var map: Node2D
var flow: RefCounted
var crystal: Node2D
var grudge_chance := SiegeTuning.GRUDGE_CHANCE

var _memory := {}
var _clock := 0.0
var _frame := -1
var _structures: Array = []
var _players: Array = []


func advance(delta: float) -> void:
	_clock += delta


func forget(enemy: Node) -> void:
	_memory.erase(enemy.get_instance_id())


func lose(enemy: Enemy, seconds: float) -> void:
	pick(enemy)
	_memory[enemy.get_instance_id()]["lost"] = _clock + seconds


static func _width(enemy: Enemy) -> float:
	var shape := enemy._collision_shape()
	if shape and shape.shape is RectangleShape2D:
		var size: Vector2 = (shape.shape as RectangleShape2D).size * enemy.scale.abs()
		return maxf(size.x, size.y)
	return enemy.half_extent() * 2.0


static func role_for(scene_path: String) -> String:
	var name := scene_path.get_file().get_basename()
	return name if ROLES.has(name) else "grunt"


static func role_name(enemy: Node) -> String:
	return role_for(enemy.scene_file_path)


static func role_of(enemy: Node) -> Dictionary:
	return ROLES[role_name(enemy)]


func pick(enemy: Enemy) -> Node2D:
	var id := enemy.get_instance_id()
	var memory: Variant = _memory.get(id)
	if memory == null:
		var role := role_of(enemy)
		memory = {"target": null, "next": 0.0, "role": role, "width": _width(enemy),
			"grudge": role["lures"] and randf() < grudge_chance, "prey": null, "breaking": null,
			"from": enemy.global_position, "lost": 0.0,
			"check": _clock + SiegeTuning.STUCK_TIME, "nudge": Vector2.ZERO, "nudged": 0.0}
		_memory[id] = memory
	if _clock < memory["lost"]:
		return null
	var target: Variant = memory["target"]
	# Having no target must wait its turn too: looking again every frame
	# took half of a big wave's frame time.
	var lost: bool = target != null and not _still_valid(target)
	if lost or _clock >= memory["next"]:
		memory["next"] = _clock + SiegeTuning.RETARGET * randf_range(0.8, 1.2)
		target = _choose(enemy, memory)
		memory["target"] = target
	return target if target != null else crystal


func _still_valid(target: Variant) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("is_dead") and target.is_dead() or _is_hidden(target):
		return false
	return target.is_in_group("players") or target.is_in_group("remote_players") \
		or target.is_in_group("siege_structures")


func _is_hidden(player: Node) -> bool:
	return player.is_in_group(&"cloaked")


func _refresh_lists(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return
	_frame = frame
	_structures = tree.get_nodes_in_group("siege_structures")
	_players = tree.get_nodes_in_group("players") + tree.get_nodes_in_group("remote_players")


func _choose(enemy: Enemy, memory: Dictionary) -> Node2D:
	_refresh_lists(enemy.get_tree())
	var role: Dictionary = memory["role"]
	var at := enemy.global_position
	if memory["grudge"]:
		var prey := _prey(enemy, memory)
		if prey:
			return prey
	var candidates: Array = []
	if role["player"] > 0.0:
		for player in _players:
			if not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()) \
					or _is_hidden(player):
				continue
			var d := at.distance_to(player.global_position)
			if d <= role["sight"]:
				candidates.append([role["player"] / maxf(d, MIN_DIST), player])
	if role["lures"]:
		for node in _structures:
			if not is_instance_valid(node) or node.kind != "lure_totem" or node.is_dead():
				continue
			var d: float = node.edge_distance(at)
			if d <= maxf(role["sight"], node.stat("range")):
				candidates.append([LURE_WANT / maxf(d, MIN_DIST), node])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(candidates.size(), 3):
		var node: Node2D = candidates[i][1]
		if _can_reach(enemy, node, role.get("lobs", false)):
			return node
	var breaking: Variant = memory["breaking"]
	if breaking == null or not is_instance_valid(breaking) or breaking.is_dead() \
			or not flow.is_shut_in(at, memory["width"]) or breaking.edge_distance(at) > memory["width"]:
		memory["breaking"] = flow.blocker_ahead(at, memory["width"])
	return memory["breaking"]


# One is enough: once it's down, on to the crystal like everyone else.
func _prey(enemy: Enemy, memory: Dictionary) -> Node2D:
	var prey: Variant = memory["prey"]
	if prey != null:
		if is_instance_valid(prey) and not prey.is_dead():
			return prey if _can_reach(enemy, prey) else null
		memory["grudge"] = false
		return null
	var best_d := SiegeTuning.GRUDGE_REACH
	for node in _structures:
		if not is_instance_valid(node) or node == crystal or not node.solid or node.is_dead():
			continue
		var d: float = node.edge_distance(enemy.global_position)
		if d <= best_d and _can_reach(enemy, node):
			best_d = d
			memory["prey"] = node
	return memory["prey"]


# Whoever stands behind a defense isn't worth breaking it for: the way to
# the crystal may lead round to them.
func _can_reach(enemy: Enemy, node: Node2D, over_defenses := false) -> bool:
	var mask := PhysicsLayers.WALLS if over_defenses else PhysicsLayers.WALLS | PhysicsLayers.BARRICADES
	var query := PhysicsRayQueryParameters2D.create(enemy.global_position, node.global_position, mask)
	var hit := enemy.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == node \
		or (hit["collider"].collision_layer & PhysicsLayers.WALLS == 0 and not hit["collider"].is_in_group("siege_structures"))


## Only what it's after: a crowd squeezing past a tower doesn't wear it down.
func is_attacking(enemy: Node, structure: Node) -> bool:
	if structure == crystal:
		return true
	var memory: Variant = _memory.get(enemy.get_instance_id())
	return memory != null and is_same(memory["target"], structure) and _clock >= memory["lost"]


func steer(enemy: Node2D, target: Node2D) -> Vector2:
	var at := enemy.global_position
	if target != null and target != crystal:
		# Nothing was in between when it was picked.
		return at.direction_to(target.global_position)
	if target == crystal and at.distance_to(crystal.global_position) < 48.0:
		return at.direction_to(crystal.global_position)
	var way: Vector2 = flow.way_at(at, _width_of(enemy))
	if way == Vector2.ZERO and target != null:
		return at.direction_to(target.global_position)
	return _unstuck(enemy, way)


func _width_of(enemy: Node2D) -> float:
	var memory: Variant = _memory.get(enemy.get_instance_id())
	return memory["width"] if memory != null else 0.0


func _unstuck(enemy: Node2D, way: Vector2) -> Vector2:
	var memory: Variant = _memory.get(enemy.get_instance_id())
	if memory == null:
		return way
	if _clock < memory["nudged"]:
		return memory["nudge"]
	if _clock >= memory["check"]:
		var at := enemy.global_position
		if at.distance_to(memory["from"]) < SiegeTuning.STUCK_DISTANCE and flow.blocker_ahead(at, memory["width"]) == null:
			# Sideways or back, whichever: that's what breaks up a jam.
			memory["nudge"] = way.rotated(randf_range(PI / 3.0, PI) * (1.0 if randf() < 0.5 else -1.0))
			memory["nudged"] = _clock + SiegeTuning.NUDGE_TIME
		memory["from"] = at
		memory["check"] = _clock + SiegeTuning.STUCK_TIME
	return way


static func damage_mult(enemy: Node, structure: Node) -> float:
	var role := role_of(enemy)
	var mult := 1.0
	var built: bool = structure.kind != "crystal"
	if built and not ("item" in structure and structure.item.get("stops_chargers", false)):
		mult *= role.get("built_mult", 1.0)
	var wall: bool = "item" in structure and structure.item.get("kind", "") == "blocker"
	if wall:
		mult *= role.get("wall_mult", 1.0)
	return mult


static func jams(enemy: Node) -> bool:
	return role_of(enemy).get("jams", false)
