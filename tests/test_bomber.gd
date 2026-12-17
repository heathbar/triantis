extends "res://tests/test_case.gd"
## Bombers (scripts/enemyai/bomber.gd): a melee kill's blast, and the blasts
## it sets off, spare the player who struck it.

const PLAYER_SCENE := "res://scenenodethings/player.tscn"
const BOMBER_SCENE := "res://scenenodethings/enemies/bomber.tscn"


func test_melee_kill_spares_the_striker_but_not_others() -> void:
	var world := Node2D.new()
	add_child(world)
	var striker := _player(world, Vector2(10, 0))
	var other := _player(world, Vector2(-10, 0))
	var bomber := _bomber(world, Vector2.ZERO)
	_melee_kill(bomber, striker)
	check_eq(striker.health, striker.max_health, "the striker isn't hurt by their own melee kill")
	check(other.health < other.max_health, "a squadmate in the blast still is")
	await _clear(world)


func test_bombers_set_off_by_a_melee_kill_spare_the_striker() -> void:
	var world := Node2D.new()
	add_child(world)
	var first := _bomber(world, Vector2.ZERO)
	var second := _bomber(world, Vector2(50, 0))  # in the first one's blast
	second.health = 1
	# Both near the second bomber only (out of the first's reach).
	var striker := _player(world, Vector2(120, 0))
	var other := _player(world, Vector2(120, 8))
	_melee_kill(first, striker)
	check(second.is_dead(), "the first blast sets off the second bomber")
	check_eq(striker.health, striker.max_health, "the chained blast spares the striker")
	check(other.health < other.max_health, "the chained blast still hurts others")
	await _clear(world)


func test_shot_kill_still_hurts_the_shooter() -> void:
	var world := Node2D.new()
	add_child(world)
	var shooter := _player(world, Vector2(10, 0))
	var bomber := _bomber(world, Vector2.ZERO)
	bomber.take_damage(9999, shooter)
	check(shooter.health < shooter.max_health, "only melee kills spare the killer")
	check_eq(Enemy.melee_striker, null, "no striker left behind")
	await _clear(world)


## Lets the blasts' deferred clouds land, then removes everything.
func _clear(world: Node2D) -> void:
	await get_tree().process_frame
	world.free()


func _melee_kill(bomber: Enemy, player: Node) -> void:
	var outer: Node = Enemy.melee_striker
	Enemy.melee_striker = player
	bomber.take_damage(9999, player)
	Enemy.melee_striker = outer


func _player(world: Node2D, at: Vector2) -> Player:
	var player: Player = load(PLAYER_SCENE).instantiate()
	player.position = at
	world.add_child(player)
	player.block_chance = 0.0
	return player


func _bomber(world: Node2D, at: Vector2) -> Enemy:
	var bomber: Enemy = load(BOMBER_SCENE).instantiate()
	bomber.position = at
	world.add_child(bomber)
	return bomber
