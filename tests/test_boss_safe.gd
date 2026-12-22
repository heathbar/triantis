extends "res://tests/test_case.gd"
## A beaten boss leaves our players unhurtable (Player.safe, set through
## GameBase.set_players_safe by Boss.tick) until the next round starts.

const PLAYER_SCENE := "res://scenenodethings/player.tscn"


func test_safe_players_take_no_hits() -> void:
	var world := Node2D.new()
	add_child(world)
	var player: Player = load(PLAYER_SCENE).instantiate()
	world.add_child(player)
	player.block_chance = 0.0
	var game := GameBase.new()  # never in the tree: just its player list
	game.all_players.append(player)
	game.set_players_safe(true)
	check(game.players_safe, "the game knows its players are safe")
	player.hurt_by(2)
	player.hurt_unblockable(2)
	player.take_hit(2)
	check_eq(player.health, player.max_health, "nothing hurts a safe player")
	game.set_players_safe(false)
	player.hurt_by(2)
	check_eq(player.health, player.max_health - 2, "hurtable again once the next round starts")
	game.free()
	world.free()
