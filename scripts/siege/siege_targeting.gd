extends RefCounted
## Siege mode: what each enemy goes after, and how it gets there
## (scripts/siege/siege_game.gd gives every enemy pick() as its
## `target_picker` and steer() as its `steering`).
##
## Every enemy has a siege role by its type (ROLES). Every RETARGET seconds
## it looks round within its role's sight for players and defenses it can
## see (no wall between), scores each as how much it wants it / distance,
## and goes for the best. A Lure Totem pulls in anything within its range
## that heeds lures. With nothing in sight it follows the flow field toward
## the crystal (siege_flow.gd), attacking whatever solid defense or gate
## fills the way ahead, and the crystal itself once it gets there.
##
## Roles (first drafts, unplaytested):
##   grunt, splitter: whatever's nearest and wanted (players, defenses)
##   runner: ignores players and defenses; runs for the crystal
##   swarmling: only chases players, from further off
##   brute: goes for walls; double damage to walls and gates
##   charger: smashes through; triple damage to anything built
##   bomber: heads for the thickest cluster of defenses
##   shooter, grenadier: go for towers from range (their shots hurt them)
##   sprayer: goes for traps and jams them for a few seconds

const SiegeTuning := preload("res://scripts/siege/siege_tuning.gd")

## sight: px it notices things within. player: how much it wants a player.
## structures: multiplies a defense's own `want`. blocker / tower / trap:
## added want for that kind of defense. lures: heeds Lure Totems.
## wall_mult: damage multiplier against walls and gates, built_mult against
## any defense or gate.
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
## A player standing right by an enemy always beats a defense further off:
## scores use at least this distance.
const MIN_DIST := 20.0
## Bombers: defenses within this of another count toward a cluster.
const CLUSTER_REACH := 56.0

var game: Node
var map: Node2D
var flow: RefCounted
var crystal: Node2D

## Per enemy (instance id): {"target": Node2D or null, "next": seconds on
## the clock when it looks again, "role": Dictionary}.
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


## The target_picker every Siege enemy gets (chasesplayer.gd): what it's after.
func pick(enemy: Node) -> Node2D:
	var id := enemy.get_instance_id()
	var memory: Variant = _memory.get(id)
	if memory == null:
		memory = {"target": null, "next": 0.0, "role": role_of(enemy)}
		_memory[id] = memory
	var target: Variant = memory["target"]
	var valid := _still_valid(target)
	if not valid or _clock >= memory["next"]:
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
	var candidates: Array = []  # [score, node]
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
	# Nothing in sight: whatever blocks the way to the crystal, if anything.
	var blocker: Node = flow.blocker_ahead(at)
	if blocker and blocker != enemy:
		return blocker
	return null


func _structure_want(node: Node, role: Dictionary) -> float:
	var kind_of: String = node.item.get("kind", "") if "item" in node else ""
	var want: float = node.want * role.get("structures", 0.0)
	if node.kind == "gate":
		return 0.0  # (only attacked when it's in the way: blocker_ahead)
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


## No wall between it and `node`.
func _can_see(enemy: Node2D, node: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(enemy.global_position, node.global_position,
		PhysicsLayers.WALLS)
	return enemy.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## The steering every Siege enemy gets: straight at a player or defense it's
## after, along the flow field toward the crystal otherwise.
func steer(enemy: Node2D, target: Node2D) -> Vector2:
	var at := enemy.global_position
	if target != null and target != crystal:
		# (It was in sight when picked: no wall between.)
		return at.direction_to(target.global_position)
	if target == crystal and at.distance_to(crystal.global_position) < 48.0:
		return at.direction_to(crystal.global_position)
	var way: Vector2 = flow.way_at(at)
	if way == Vector2.ZERO and target != null:
		return at.direction_to(target.global_position)
	return way


## How hard `enemy` hits `structure` (its role's multipliers).
static func damage_mult(enemy: Node, structure: Node) -> float:
	var role := role_of(enemy)
	var mult := 1.0
	var built: bool = structure.kind != "crystal"
	if built:
		mult *= role.get("built_mult", 1.0)
	var wall: bool = structure.kind == "gate" or ("item" in structure and structure.item.get("kind", "") == "blocker")
	if wall:
		mult *= role.get("wall_mult", 1.0)
	return mult


static func jams(enemy: Node) -> bool:
	return role_of(enemy).get("jams", false)
