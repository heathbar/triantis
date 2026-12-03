extends Node
## Squads game: our players' Barricades (scripts/equipment/barricade.gd) go
## up in every other squad's game too, as ghosts: just the wall, so their
## enemies can't walk through it either. Each game moves only its own
## enemies, so without this another squad's enemy (chasing one of our
## players across a strip of map we share, or in a Campaign junction or
## the boss room) walked straight through our Barricade: there was no wall
## in the game that moves it.
##
## A ghost is never worn down. The enemies pushing on it show up in the
## owner's game as mirrors, pressed against the real one, and wear that down
## like any other enemy. The ghost goes when the real one does (or, if that
## message never comes, a little after the real one's time runs out).
##
## The arena's link (scripts/net/squad_link.gd) and the Campaign's
## (scripts/braid/braid_link.gd) each add one.

const Barricade := preload("res://scripts/equipment/barricade.gd")
## A ghost outlasts the real one's time left by this much (seconds) before
## it goes by itself.
const GHOST_SLACK := 2.0

## The game scene (ghosts go under its players, as Barricades do).
var game: Node2D
## Our coordinates -> shared coordinates, and back (the same in the
## Campaign, where every game builds the same level).
var to_shared: Callable
var to_local: Callable

var _next_id := 1
## Vector2i(squad, id) -> another squad's Barricade, as a ghost.
var _ghosts := {}


func _ready() -> void:
	Squads.mode_message.connect(_on_mode_message)
	Squads.roster_changed.connect(_forget_departed_squads)


## One of our players put `barricade` up: put it up in the other squads'
## games too, and take it down there when it goes here.
func share(barricade: Node2D) -> void:
	var id := _next_id
	_next_id += 1
	var seconds: float = barricade.duration * barricade.time_left_fraction()
	Squads.send_mode_message(-1, ["barricade", id, to_shared.call(barricade.global_position),
		barricade.ring_radius(), seconds])
	barricade.tree_exiting.connect(_unshare.bind(id), CONNECT_ONE_SHOT)


func _unshare(id: int) -> void:
	Squads.send_mode_message(-1, ["barricade_gone", id])


func _on_mode_message(squad: int, data: Array) -> void:
	if data.is_empty() or squad == Squads.my_squad():
		return
	match str(data[0]):
		"barricade":
			if data.size() >= 5 and data[2] is Vector2 and game.is_wave_running():
				_put_up(Vector2i(squad, int(data[1])), to_local.call(data[2]), float(data[3]),
					float(data[4]))
		"barricade_gone":
			if data.size() >= 2:
				_take_down(Vector2i(squad, int(data[1])))


func _put_up(key: Vector2i, at: Vector2, radius: float, seconds: float) -> void:
	_take_down(key)
	for old in _ghosts.keys():  # (cleared away with the field at the wave's end)
		if not is_instance_valid(_ghosts[old]):
			_ghosts.erase(old)
	var ghost := Barricade.new()
	ghost.ghost = true
	ghost.kind = "barricade"
	ghost.stats = {"radius": radius}
	ghost.duration = seconds + GHOST_SLACK if seconds > 0.0 else 0.0
	ghost.position = at
	var world: Node = game.players_root
	world.add_child(ghost)
	world.move_child(ghost, 0)  # Under the players, as our own are.
	_ghosts[key] = ghost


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
