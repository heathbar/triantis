extends Node

const BURST := 0.6
const REST := 1.3
const RANGE := 170.0
const REACHED := 4.0

var move := Vector2.ZERO
var aim := Vector2.ZERO
var melee := false
var interact := false

var path: Array[Vector2] = []
var shoots := false
var stroll := 0.5

var _spot := 0
var _clock := 0.0


func _ready() -> void:
	# Before the player's own physics step reads us.
	process_physics_priority = -1


func _physics_process(delta: float) -> void:
	var player: Player = get_parent()
	_clock += delta
	move = Vector2.ZERO
	aim = Vector2.ZERO
	if player.is_dead():
		return
	if not path.is_empty():
		var to := path[_spot] - player.global_position
		if to.length() < REACHED:
			_spot = (_spot + 1) % path.size()
		else:
			move = to.normalized() * stroll
	if shoots and fmod(_clock, BURST + REST) < BURST:
		var nearest: Node2D = null
		for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
			if player.global_position.distance_to(enemy.global_position) < RANGE and (nearest == null
					or player.global_position.distance_squared_to(enemy.global_position)
					< player.global_position.distance_squared_to(nearest.global_position)):
				nearest = enemy
		if nearest:
			aim = player.global_position.direction_to(nearest.global_position)
