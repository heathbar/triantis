extends Node
## An NPC teammate, for testing how a full squad plays (a 4-player lane, say)
## alone. Added from character select's "+ NPC player" button, which only
## shows while Global.sandbox_enabled() (run from the editor, or
## TRIANTIS_SANDBOX=1). game_base.gd gives a player whose Global.players entry
## has "bot" one of these as a child and sets player.bot to it; the player
## then reads its stick, trigger and X button from here instead of a
## controller (character_body.gd: _read_direction, _read_aim, _melee_held,
## interact_held).
##
## What it does, re-thought a few times a second:
##   - follows the nearest living human player (the leader), keeping a spot
##     beside them; with no human standing it holds its ground,
##   - backs away from enemies that get too close,
##   - shoots the nearest enemy it can see (walls block the view;
##     fences don't), and swings its melee at anything in its face,
##   - uses its equipment when crowded,
##   - goes and revives a downed teammate when it's quiet enough,
##   - jumps back to the leader if it falls far behind or gets stuck on a
##     wall (it doesn't path-find).
## In the shop it buys one gun Upgrade Kit (or promotion) a visit when it can
## afford it, and nothing else (scripts/ui/shop.gd, open()); the shop readies
## up a player with no controller, so it never holds the shop up.

## The device id of slot `slot`'s NPC: no real controller gets one this high
## (the dummy squad's is 90).
const DEVICE_BASE := 100
## Seconds between re-picking a target (rays aren't free with a crowd).
const THINK_EVERY := 0.15
## Only shoots at enemies this close (px; the view is 640 x 360), or as far
## as its gun reaches if that's less (a Flamethrower).
const SHOOT_RANGE := 240.0
## Swings at enemies this close.
const MELEE_RANGE := 22.0
## Backs off from enemies this close...
const KEEP_AWAY := 40.0
## ...and only walks back to its spot beside the leader once it's this far
## from it, so it doesn't shadow every step.
const FOLLOW_SLACK := 32.0
## Spots around the leader by slot (px): a loose ring, not a huddle.
const FORMATION := [Vector2(-44, -36), Vector2(-44, 36), Vector2(-70, 0), Vector2(10, -50)]
## Farther than this from the leader (or stuck this long) and it hops back.
const LEASH := 200.0
const STUCK_TIME := 1.2
## Uses its equipment with this many enemies within CROWD_RADIUS.
const CROWD_COUNT := 2
const CROWD_RADIUS := 80.0
## Goes to revive a downed teammate this close, with no enemy within
## REVIVE_SAFE of them.
const REVIVE_RANGE := 160.0
const REVIVE_SAFE := 50.0

## What the player reads (character_body.gd).
var move := Vector2.ZERO
var aim := Vector2.ZERO
var melee := false
var interact := false

var player: Player
var slot := 0
var _think := 0.0
var _target: Node2D = null
var _stuck := 0.0
var _last_position := Vector2.INF


static func device_for(slot_index: int) -> int:
	return DEVICE_BASE + slot_index


static func is_bot_device(device: int) -> bool:
	return device >= DEVICE_BASE and device < DEVICE_BASE + Global.MAX_PLAYERS


func _ready() -> void:
	player = get_parent() as Player
	slot = player.player_index
	# Before the player's own physics step reads us.
	process_physics_priority = -1


func _physics_process(delta: float) -> void:
	if player == null or player.is_dead() or player.game == null:
		move = Vector2.ZERO
		aim = Vector2.ZERO
		melee = false
		interact = false
		return
	_think -= delta
	if _think <= 0.0:
		_think = THINK_EVERY
		_target = _pick_target()
	var here := player.global_position
	var leader := _leader()

	# Aim and swing.
	aim = Vector2.ZERO
	melee = false
	if is_instance_valid(_target) and _target.is_in_group("enemies"):
		var to := _target.global_position - here
		aim = to.normalized() if to.length() > 0.5 else Vector2.RIGHT
		melee = to.length() <= MELEE_RANGE + _half_size(_target)

	# Where to stand: beside the leader, or over a downed teammate.
	var downed := _downed_to_revive()
	var goal := here
	if downed:
		goal = downed.global_position
	elif leader:
		goal = leader.global_position + FORMATION[slot % FORMATION.size()]
	var want := Vector2.ZERO
	var from_goal := goal - here
	if from_goal.length() > (4.0 if downed else FOLLOW_SLACK):
		want = from_goal.normalized()
	interact = downed != null and from_goal.length() < 16.0
	# Back away from anything too close (not while reviving).
	if not interact:
		var away := Vector2.ZERO
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			var off := here - e.global_position
			var d := off.length()
			var reach := KEEP_AWAY + _half_size(e)
			if d < reach and d > 0.01:
				away += off / d * (1.0 - d / reach)
		if away != Vector2.ZERO:
			want = (want * 0.5 + away.normalized() * 1.5)
	move = want.limit_length(1.0)

	_use_equipment_if_crowded(here)
	_unstick(delta, leader, here)


## The nearest living human (non-NPC) player of ours, or null.
func _leader() -> Player:
	var best: Player = null
	var best_d := INF
	for p: Player in player.game.all_players:
		if p.bot != null or p.is_dead():
			continue
		var d := p.global_position.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


## The nearest enemy in range with no wall between, or null.
func _pick_target() -> Node2D:
	var here := player.global_position
	var space := player.get_world_2d().direct_space_state
	var candidates: Array = []
	var reach := minf(SHOOT_RANGE, player.shot_range)
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		var d := here.distance_squared_to(e.global_position)
		if d <= reach * reach:
			candidates.append([d, e])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Ray-check the nearest few only.
	for k in mini(candidates.size(), 6):
		var e: Node2D = candidates[k][1]
		var ray := PhysicsRayQueryParameters2D.create(here, e.global_position, PhysicsLayers.WALLS)
		if space.intersect_ray(ray).is_empty():
			return e
	return null


## A downed teammate worth going to revive right now, or null.
func _downed_to_revive() -> Player:
	if not player.game.is_wave_running():
		return null
	for p: Player in player.game.all_players:
		if p == player or not p.is_dead() or not player.game.can_revive(p):
			continue
		if p.global_position.distance_to(player.global_position) > REVIVE_RANGE:
			continue
		var safe := true
		for e: Node2D in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(p.global_position) < REVIVE_SAFE:
				safe = false
				break
		if safe:
			return p
	return null


func _use_equipment_if_crowded(here: Vector2) -> void:
	if not player.has_equipment() or player.equipment_cooldown > 0.0:
		return
	# use_equipment packs up our own deployable if we're standing by one
	# that can be packed away: leave that one be (others don't matter).
	for deployed in get_tree().get_nodes_in_group("deployables"):
		if deployed is Deployable and deployed.owner_player == player \
				and deployed.owner_can_pack_up():
			return
	var near := 0
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_squared_to(here) < CROWD_RADIUS * CROWD_RADIUS:
			near += 1
	if near >= CROWD_COUNT:
		player.use_equipment()


## Hops to the leader when far behind or stuck against something while
## trying to walk (no path-finding).
func _unstick(delta: float, leader: Player, here: Vector2) -> void:
	if leader == null or player.is_mounted() or player.is_tossed():
		_stuck = 0.0
		_last_position = here
		return
	var moved := _last_position.distance_to(here) if _last_position != Vector2.INF else INF
	_last_position = here
	if move.length() > 0.5 and moved < player.move_speed * delta * 0.25:
		_stuck += delta
	else:
		_stuck = maxf(_stuck - delta, 0.0)
	if _stuck >= STUCK_TIME or here.distance_to(leader.global_position) > LEASH:
		_stuck = 0.0
		player.global_position = leader.global_position
		_last_position = leader.global_position


static func _half_size(node: Node2D) -> float:
	return node.half_extent() if node.has_method("half_extent") else 6.0
