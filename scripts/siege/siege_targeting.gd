extends RefCounted

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")

const ROLES := {
	"grunt": {"sight": 110.0, "player": 2.0, "structures": 1.0, "lures": true},
	"splitter": {"sight": 110.0, "player": 2.0, "structures": 1.0, "lures": true},
	"runner": {"sight": 0.0, "player": 0.0, "structures": 0.0, "lures": false},
	"swarmling": {"sight": 200.0, "player": 3.0, "structures": 0.0, "lures": false},
	"brute": {"sight": 130.0, "player": 1.0, "structures": 1.0, "blocker": 3.0, "lures": true,
		"wall_mult": 2.0},
	"charger": {"sight": 150.0, "player": 2.0, "structures": 1.0, "blocker": 2.0, "tower": 1.0,
		"lures": true, "built_mult": 3.0},
	"bomber": {"sight": 150.0, "player": 1.5, "structures": 1.0, "cluster": 1.0, "lures": true},
	"shooter": {"sight": 170.0, "player": 2.0, "structures": 1.0, "tower": 3.0, "lures": true},
	"grenadier": {"sight": 170.0, "player": 2.0, "structures": 1.0, "tower": 3.0, "lures": true},
	"sprayer": {"sight": 150.0, "player": 1.5, "structures": 0.5, "trap": 4.0, "lures": true,
		"jams": true},
}
const MIN_DIST := 20.0
const CLUSTER_REACH := 56.0

var game: Node
var map: Node2D
var flow: RefCounted
var crystal: Node2D

var _memory := {}
var _clock := 0.0
var _frame := -1
var _structures: Array = []
var _players: Array = []


func advance(delta: float) -> void:
	_clock += delta


func forget(enemy: Node) -> void:
	_memory.erase(enemy.get_instance_id())


static func role_name(enemy: Node) -> String:
	var name: String = enemy.scene_file_path.get_file().get_basename()
	return "grunt" if name == "enemy" or not ROLES.has(name) else name


static func role_of(enemy: Node) -> Dictionary:
	return ROLES[role_name(enemy)]


func pick(enemy: Node) -> Node2D:
	var id := enemy.get_instance_id()
	var memory: Variant = _memory.get(id)
	if memory == null:
		memory = {"target": null, "next": 0.0, "role": role_of(enemy), "from": enemy.global_position,
			"check": _clock + SiegeTuning.STUCK_TIME, "nudge": Vector2.ZERO, "nudged": 0.0}
		_memory[id] = memory
	var target: Variant = memory["target"]
	# Having no target must wait its turn too: looking again every frame
	# took half of a big wave's frame time.
	var lost: bool = target != null and not _still_valid(target)
	if lost or _clock >= memory["next"]:
		memory["next"] = _clock + SiegeTuning.RETARGET * randf_range(0.8, 1.2)
		target = _choose(enemy, memory["role"])
		memory["target"] = target
	return target if target != null else crystal


func _still_valid(target: Variant) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("is_dead") and target.is_dead():
		return false
	return target.is_in_group("players") or target.is_in_group("remote_players") \
		or target.is_in_group("siege_structures")


func _refresh_lists(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return
	_frame = frame
	_structures = tree.get_nodes_in_group("siege_structures")
	_players = tree.get_nodes_in_group("players") + tree.get_nodes_in_group("remote_players")


func _choose(enemy: Node2D, role: Dictionary) -> Node2D:
	_refresh_lists(enemy.get_tree())
	var at := enemy.global_position
	var sight: float = role["sight"]
	var candidates: Array = []
	if role["player"] > 0.0:
		for player in _players:
			if not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
				continue
			var d := at.distance_to(player.global_position)
			if d <= sight:
				candidates.append([role["player"] / maxf(d, MIN_DIST), player])
	for node in _structures:
		if not is_instance_valid(node) or node == crystal or node.is_dead():
			continue
		var want := _structure_want(node, role)
		var d: float = node.edge_distance(at)
		var reach := sight
		if node.kind == "lure_totem" and role.get("lures", false):
			reach = maxf(reach, node.stat("range"))
			want = maxf(want, node.want)
		if want <= 0.0 or d > reach:
			continue
		candidates.append([want / maxf(d, MIN_DIST), node])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(candidates.size(), 3):
		var node: Node2D = candidates[i][1]
		if _can_see(enemy, node):
			return node
	var blocker: Node = flow.blocker_ahead(at)
	if blocker and blocker != enemy:
		return blocker
	return null


func _structure_want(node: Node, role: Dictionary) -> float:
	var kind_of: String = node.item.get("kind", "") if "item" in node else ""
	var want: float = node.want * role.get("structures", 0.0)
	match kind_of:
		"blocker":
			want += role.get("blocker", 0.0)
		"tower":
			want += role.get("tower", 0.0)
		"trap":
			if not node.solid:
				return role.get("trap", 0.0)
			want += role.get("trap", 0.0) * 0.5
	if role.get("cluster", 0.0) > 0.0 and want > 0.0:
		var near := 0
		for other in _structures:
			if other != node and is_instance_valid(other) and not other.is_dead() \
					and other.global_position.distance_to(node.global_position) <= CLUSTER_REACH:
				near += 1
		want *= 1.0 + role["cluster"] * near
	return want


func _can_see(enemy: Node2D, node: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(enemy.global_position, node.global_position,
		PhysicsLayers.WALLS)
	return enemy.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func steer(enemy: Node2D, target: Node2D) -> Vector2:
	var at := enemy.global_position
	if target != null and target != crystal:
		# It was in sight when picked, so no wall is between.
		return at.direction_to(target.global_position)
	if target == crystal and at.distance_to(crystal.global_position) < 48.0:
		return at.direction_to(crystal.global_position)
	var way: Vector2 = flow.way_at(at)
	if way == Vector2.ZERO and target != null:
		return at.direction_to(target.global_position)
	return _unstuck(enemy, way)


func _unstuck(enemy: Node2D, way: Vector2) -> Vector2:
	var memory: Variant = _memory.get(enemy.get_instance_id())
	if memory == null:
		return way
	if _clock < memory["nudged"]:
		return memory["nudge"]
	if _clock >= memory["check"]:
		var at := enemy.global_position
		if at.distance_to(memory["from"]) < SiegeTuning.STUCK_DISTANCE and flow.blocker_ahead(at) == null:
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
