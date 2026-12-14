extends Node
## Squads game: everything our players' equipment puts into the world
## (scripts/equipment/*.gd) shows up in every other squad's game too, as a
## ghost (Deployable.ghost): the same thing, drawn the same way, following
## the real one, but doing nothing there. Their shots and Tesla bolts aren't
## copied; blasts (mines, grenades, air strikes) are, wherever they can be
## seen.
##
## Two kinds of ghost do work in the other game, because each game moves and
## heals only its own:
##   Barricade      - stops that game's enemies (another squad's enemy,
##                    chasing one of our players across a strip of map we
##                    share or into a Campaign junction or the boss room,
##                    would otherwise walk straight through it). It's never
##                    worn down there: the enemies pushing on it show up in
##                    the owner's game as mirrors and wear the real one down.
##   Healing Bubble - revives and heals that game's players inside it.
##
## Messages (Squads mode messages, to every other squad):
##   ["equip", id, kind, at, stats, duration, age, colour, state, setup]
##       one of ours went down (reliable)
##   ["equip_at", ids, positions, states]
##       where they are and their ghost_state(), for those that changed
##       lately (unreliable, every SEND_INTERVAL)
##   ["equip_gone", id]           it went (reliable)
##   ["equip_blast", at, radius]  one of its blasts (unreliable)
##
## The arena's link (scripts/net/squad_link.gd) and the Campaign's
## (scripts/braid/braid_link.gd) each add one.

const Equipment := preload("res://scripts/equipment.gd")
const Blast := preload("res://scripts/equipment/blast.gd")

## Seconds between position updates (NetFollow expects about this).
const SEND_INTERVAL := 0.05
## After one stops changing, keep sending it for this long (seconds), so
## one lost update doesn't leave its ghosts wrong.
const RESEND_FOR := 0.5
## Updates per message, so each fits in one network packet.
const PER_MESSAGE := 64

## The game scene (ghosts go under its players, as our own equipment does).
var game: Node2D
## Our coordinates -> shared coordinates, and back (the same in the
## Campaign, where every game builds the same level).
var to_shared: Callable
var to_local: Callable
## Whether a position (ours) is somewhere we might see: blasts anywhere
## else aren't shown (or heard).
var can_see: Callable

var _next_id := 1
## id -> one of ours, shared.
var _shared := {}
## id -> [shared position, state, _clock when it last changed] as last sent.
var _sent := {}
## Vector2i(squad, id) -> another squad's, as a ghost.
var _ghosts := {}
var _send_timer := 0.0
var _clock := 0.0


func _ready() -> void:
	Squads.mode_message.connect(_on_mode_message)
	Squads.roster_changed.connect(_forget_departed_squads)


## One of our players put `deployed` into the world: show it in the other
## squads' games too, until it goes here.
func share(node: Node) -> void:
	if not node is Deployable:
		return
	var deployed: Deployable = node
	if deployed.ghost or not deployed.is_inside_tree() or not Equipment.SCRIPTS.has(deployed.kind):
		return
	var id := _next_id
	_next_id += 1
	_shared[id] = deployed
	deployed.on_blast = _send_blast
	var at: Vector2 = to_shared.call(deployed.ghost_position())
	var state := deployed.ghost_state()
	_sent[id] = [at, state, _clock]
	Squads.send_mode_message(-1, ["equip", id, deployed.kind, at, deployed.stats,
		deployed.duration, deployed.age(), deployed.owner_color(), state,
		_convert(deployed.ghost_setup(), to_shared)])
	deployed.tree_exiting.connect(_unshare.bind(id), CONNECT_ONE_SHOT)


func _unshare(id: int) -> void:
	_shared.erase(id)
	_sent.erase(id)
	Squads.send_mode_message(-1, ["equip_gone", id])


func _send_blast(at: Vector2, radius: float) -> void:
	Squads.send_mode_message(-1, ["equip_blast", to_shared.call(at), radius], false)


func _physics_process(delta: float) -> void:
	_clock += delta
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer = SEND_INTERVAL
	var ids := PackedInt32Array()
	var positions := PackedVector2Array()
	var states := PackedFloat32Array()
	for id in _shared.keys():
		var deployed: Variant = _shared[id]
		if not is_instance_valid(deployed):
			_shared.erase(id)
			_sent.erase(id)
			continue
		var at: Vector2 = to_shared.call(deployed.ghost_position())
		var state: float = deployed.ghost_state()
		var last: Array = _sent[id]
		if not at.is_equal_approx(last[0]) or not is_equal_approx(state, last[1]):
			_sent[id] = [at, state, _clock]
		elif _clock - float(last[2]) > RESEND_FOR:
			continue  # Settled, and its ghosts know.
		ids.append(id)
		positions.append(at)
		states.append(state)
		if ids.size() >= PER_MESSAGE:
			Squads.send_mode_message(-1, ["equip_at", ids, positions, states], false)
			ids = PackedInt32Array()
			positions = PackedVector2Array()
			states = PackedFloat32Array()
	if not ids.is_empty():
		Squads.send_mode_message(-1, ["equip_at", ids, positions, states], false)


func _on_mode_message(squad: int, data: Array) -> void:
	if data.is_empty() or squad == Squads.my_squad() or squad < 0:
		return
	match str(data[0]):
		"equip":
			if data.size() >= 10 and data[3] is Vector2 and data[4] is Dictionary \
					and data[7] is Color and data[9] is Dictionary and game.is_wave_running():
				_put_up(Vector2i(squad, int(data[1])), str(data[2]), to_local.call(data[3]),
					data[4], float(data[5]), float(data[6]), data[7], float(data[8]),
					_convert(data[9], to_local))
		"equip_at":
			if data.size() >= 4 and data[1] is PackedInt32Array and data[2] is PackedVector2Array \
					and data[3] is PackedFloat32Array:
				_move(squad, data[1], data[2], data[3])
		"equip_gone":
			if data.size() >= 2:
				_take_down(Vector2i(squad, int(data[1])))
		"equip_blast":
			if data.size() >= 3 and data[1] is Vector2 and game.is_wave_running():
				var at: Vector2 = to_local.call(data[1])
				if can_see.call(at):
					Blast.spawn(game.players_root, at, float(data[2]))


func _put_up(key: Vector2i, kind: String, at: Vector2, stats: Dictionary, duration: float,
		age: float, color: Color, state: float, setup: Dictionary) -> void:
	var script: Variant = Equipment.SCRIPTS.get(kind)
	if script == null:
		return
	_take_down(key)
	for old in _ghosts.keys():  # (cleared away with the field at the wave's end)
		if not is_instance_valid(_ghosts[old]):
			_ghosts.erase(old)
	var ghost: Deployable = script.new()
	ghost.kind = kind
	ghost.stats = stats
	ghost.start_ghost(at, duration, age, color, state)
	var world: Node = game.players_root
	world.add_child(ghost)
	world.move_child(ghost, 0)  # Under the players, as our own are.
	ghost.apply_ghost_setup(setup)
	_ghosts[key] = ghost


func _move(squad: int, ids: PackedInt32Array, positions: PackedVector2Array,
		states: PackedFloat32Array) -> void:
	for i in mini(ids.size(), mini(positions.size(), states.size())):
		var ghost: Variant = _ghosts.get(Vector2i(squad, ids[i]))
		if ghost != null and is_instance_valid(ghost):
			ghost.ghost_report(to_local.call(positions[i]), states[i])


func _take_down(key: Vector2i) -> void:
	var ghost: Variant = _ghosts.get(key)
	_ghosts.erase(key)
	if ghost != null and is_instance_valid(ghost):
		ghost.expire()


func _forget_departed_squads() -> void:
	var present := Squads.squads_present()
	for key in _ghosts.keys():
		if key.x not in present:
			_take_down(key)


## `setup` with its positions (Vector2, PackedVector2Array) passed through
## `convert` (to_shared or to_local).
static func _convert(setup: Dictionary, to_coords: Callable) -> Dictionary:
	var out := {}
	for key in setup:
		var value: Variant = setup[key]
		if value is Vector2:
			out[key] = to_coords.call(value)
		elif value is PackedVector2Array:
			var moved := PackedVector2Array()
			for p in value:
				moved.append(to_coords.call(p))
			out[key] = moved
		else:
			out[key] = value
	return out
