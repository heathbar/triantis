extends "res://scripts/tutorial/lessons/shoot.gd"
## Resources: some lie about the field, enemies drop more, and everyone
## collects a few.

## Lying there at the start, for each player.
const SCATTERED := 4
## They keep this far from everyone (px): further than they can be pulled in
## from, so nobody has them without moving.
const KEEP_OFF := 64.0
## Nothing left to pick up for this long: more turn up (seconds).
const RESTOCK := 3.0

## Player -> the resources they had when it began.
var _had := {}
var _bare := 0.0


func _init() -> void:
	title = "Collect Resources"
	picture = "resources"
	text = ["Enemies drop blue resources. Get near them and they fly to you; spend them in the shop.",
		"The Harvesting stat makes your pull reach further, and your squad mates often get a copy of what you pick up."]
	task = "Collect 5 resources"
	keyboard = ""
	goal = 5
	starts = 800.0
	barrier_at = 1904.0


func note_for(_player: Player) -> String:
	return ""


func begin() -> void:
	for player: Player in game.all_players:
		_had[player] = player.resources
	game.drops_on = true
	_scatter(SCATTERED * game.all_players.size())
	var enemies := send_enemies(game.OURS, FIELD_FROM, FIELD_TO, 2)
	enemies.every = 2.0


func _physics_process(delta: float) -> void:
	if not running:
		return
	for player: Player in _had:
		set_done(player, player.resources - int(_had[player]))
	_bare = _bare + delta if get_tree().get_nodes_in_group("pickups").is_empty() else 0.0
	if _bare > RESTOCK:
		_bare = 0.0
		_scatter(game.all_players.size())


## Drops `times` resources about the part of the field that's on screen.
func _scatter(times: int) -> void:
	var seen := game.view_rect()
	for i in times:
		for attempt in 20:
			var at := game.level.random_open_point_at(game.OURS, randf_range(
				maxf(seen.position.x + 24.0, FIELD_FROM), minf(seen.end.x - 24.0, FIELD_TO)))
			if at != Vector2.INF and game.all_players.all(func(p: Player) -> bool:
					return p.global_position.distance_to(at) >= KEEP_OFF):
				game._spawn_resource(at)
				break


## (It's what's picked up that counts.)
func counts(_player: Player, _enemy: Enemy) -> bool:
	return false
