extends "res://tests/test_case.gd"

const BraidLink := preload("res://scripts/braid/braid_link.gd")
const ResourcePickup := preload("res://scripts/resource_pickup.gd")
const Items := preload("res://scripts/items.gd")

const MATE := 1
const RIVAL := 2


class StubGame extends Node2D:
	var running := true
	var copies := 0
	var leftovers := 0
	var caught := 0
	var salvaged := 0

	func is_wave_running() -> bool:
		return running

	func new_pickup() -> Area2D:
		var pickup := ResourcePickup.new()
		pickup.collected.connect(func(_by: Node) -> void: caught += 1)
		return pickup

	func copy_to_squad(_collector: Node = null) -> void:
		copies += 1

	func hand_out_leftover() -> void:
		leftovers += 1

	func salvage_from_tide(count: int) -> void:
		salvaged += count


var _game: StubGame
var _link: Node


func _open() -> void:
	Squads.mode = Squads.Mode.HOST
	Squads.game_mode = Global.MODE_BRAID
	Squads.roster = {1: Squads._entry(0, "Us", 0), 5: Squads._entry(1, "Mate", 0),
		7: Squads._entry(2, "Rival", 1)}
	for id in Squads.roster:
		Squads.roster[id]["joined"] = 1
	_game = StubGame.new()
	add_child(_game)
	_link = BraidLink.new()
	_link.game = _game
	_link.my_squad = 0


## The runner frees a test only after the next one has started, too late to end
## the fake session.
func _close() -> void:
	_link.free()
	_game.free()
	Squads.game_mode = "standard"
	Squads.leave()


func _drop_here() -> int:
	var pickup := _game.new_pickup()
	_game.add_child(pickup)
	_link.share_pickup(pickup)
	return pickup.share_id


func test_catching_a_mates_pickup_pays_both_screens() -> void:
	_open()
	_link._on_remote_drops(MATE, [[1, Vector2.ZERO], [2, Vector2.ZERO], [3, Vector2.ZERO]])
	_link._on_pickup_taken(MATE, 1, MATE)
	check_eq(_game.copies, 1, "a mate caught it: we roll for copies")
	_link._on_pickup_taken(MATE, 2, RIVAL)
	check_eq(_game.copies, 1, "a rival caught it: nothing for us")
	_link._on_pickup_taken(MATE, 3, BraidLink.PICKUP_LOST)
	check_eq(_game.copies + _game.leftovers, 1, "it was lost: nothing for us")
	_close()


func test_a_mate_catching_a_rivals_pickup_pays_us() -> void:
	_open()
	_link._on_remote_drops(RIVAL, [[1, Vector2.ZERO], [2, Vector2.ZERO]])
	_link._on_pickup_taken(RIVAL, 1, MATE)
	check_eq(_game.copies, 1, "copies whoever's enemy dropped it")
	_link._on_pickup_taken(RIVAL, 2, BraidLink.PICKUP_LEFT_OVER)
	check_eq(_game.leftovers, 0, "a rival lane's leftovers aren't ours")
	_close()


func test_our_pickup_claimed_by_a_mate_or_a_rival() -> void:
	_open()
	_link._on_pickup_claim(MATE, _drop_here())
	check_eq(_game.copies, 1, "a mate got it: copies for us")
	_link._on_pickup_claim(RIVAL, _drop_here())
	check_eq(_game.copies, 1, "a rival got it: none")
	_close()


func test_the_tide_salvages_our_lanes_pickups_once() -> void:
	_open()
	_link._on_remote_drops(MATE, [[1, Vector2.ZERO], [2, Vector2.ZERO]])
	_link._on_remote_drops(RIVAL, [[1, Vector2.ZERO]])
	_link._on_remote_swallowed(MATE, [1])
	_link._on_remote_swallowed(MATE, [1])
	check_eq(_game.salvaged, 1, "a mate's pickup, once")
	_link._on_remote_swallowed(RIVAL, [1])
	check_eq(_game.salvaged, 1, "a rival lane's isn't ours")
	_link._on_pickup_taken(MATE, 2, MATE)
	_link._on_remote_swallowed(MATE, [2])
	check_eq(_game.salvaged, 1, "one already caught isn't salvaged too")
	check_eq(_game.copies + _game.leftovers, 1, "and nobody else is paid for the tide's")
	_close()


func test_our_swallowed_pickup_cant_be_claimed_or_left_over() -> void:
	_open()
	var id := _drop_here()
	var pickups: Array[Node2D] = [_link._shared_pickups[id]]
	_link.pickups_swallowed(pickups)
	_link._on_pickup_claim(MATE, id)
	_link.clear_wave()
	check_eq(_game.copies + _game.leftovers, 0, "settled the moment the tide took it")
	_close()


func test_leftovers_pay_once_whichever_screen_ends_first() -> void:
	_open()
	_link._on_remote_drops(MATE, [[1, Vector2.ZERO], [2, Vector2.ZERO]])
	_link._on_remote_drops(RIVAL, [[1, Vector2.ZERO]])
	_link._on_pickup_taken(MATE, 1, BraidLink.PICKUP_LEFT_OVER)
	check_eq(_game.leftovers, 1, "the lane host ended first")
	_link.clear_wave()
	check_eq(_game.leftovers, 2, "the other one when we end, and not the rival's")
	_link._on_pickup_taken(MATE, 2, BraidLink.PICKUP_LEFT_OVER)
	_link._on_pickup_taken(MATE, 2, MATE)
	check_eq(_game.leftovers + _game.copies, 2, "news that comes late pays nothing more")
	_game.running = false
	_link._on_remote_drops(MATE, [[3, Vector2.ZERO]])
	_link._on_remote_drops(RIVAL, [[3, Vector2.ZERO]])
	check_eq(_game.leftovers, 3, "a drop that arrives after we ended")
	_close()


func test_leftovers_are_even_between_screens() -> void:
	_open()
	var game: Node = load("res://scripts/braid/braid_game.gd").new()
	var player: Node = load("res://scripts/player/character_body.gd").new()
	game.all_players.append(player)
	game.squads_game = true
	game.my_team = 0
	for i in 4000:
		game.hand_out_leftover()
	check_near(player.resources / 4000.0, 0.875, "half of one sure thing and one 75% copy", 0.03)
	game.squads_game = false
	player.resources = 0
	for i in 200:
		game.hand_out_leftover()
	check_eq(player.resources, 200, "alone: all of it")
	player.free()
	game.free()
	_close()


func test_prices_count_mates_on_other_screens() -> void:
	_open()
	var player := Node.new()
	add_child(player)
	player.add_to_group("all_players")
	Squads._started = true
	check(Squads.in_game(), "in a squads game")
	check_near(Items.squad_mult(player), 1.5, "one player here, one on a mate's screen")
	Squads.roster[5]["team"] = 2
	check_near(Items.squad_mult(player), 1.0, "a lane to ourselves")
	Squads._started = false
	_close()
