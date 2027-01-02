extends "res://tests/test_case.gd"

const PLAYER_SCENE := "res://game/player/player.tscn"


func test_safe_players_take_no_hits() -> void:
	var world := Node2D.new()
	add_child(world)
	var player: Player = load(PLAYER_SCENE).instantiate()
	world.add_child(player)
	player.block_chance = 0.0
	var game := GameBase.new()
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
