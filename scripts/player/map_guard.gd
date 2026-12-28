extends Node
## Keeps every player on the map, whatever moves them.
##
## Walking is physics, so walls stop it. But some things move a player by
## setting their position (a boss shoves whoever it runs over, or bursts up
## under, out past its side), and a wall is only 16 px thick: a shove next to
## one could put them clean through it, out in the void with no way back. (The
## Crusher did it to about 1 in 10 players it hit against a wall, and the Great
## Mole did it too: 2026-12-27.) And the ground itself can go: Siege's lanes
## change shape when they grow.
##
## So, last thing every physics frame (players move at priority 0, bosses at
## 10), before anything is drawn:
##   - whoever went through a wall or off the map makes that move again as a
##     push, which walls stop, so they end up against the wall;
##   - if the ground they were on is gone too, they go to the nearest open
##     floor.
## Players who are down as well: nobody could revive one out there.
##
## Each mode says what its map is (GameBase.on_map, nearest_on_map). Putting a
## player somewhere on purpose, walls or no walls, is Player.place_at.
## GameBase adds one of these (_spawn_players).

## What stops a player's body (the arena game has none of either).
const WALLS := PhysicsLayers.WALLS | PhysicsLayers.FENCES
## Nothing shoves a player this far (px): a longer jump onto open floor is
## someone being put there.
const LONGEST_SHOVE := 160.0

var game: GameBase


func _ready() -> void:
	process_physics_priority = 100


func _physics_process(_delta: float) -> void:
	for player: Player in game.revivable_players():
		keep(player)


## Puts `player` back if they're off the map or went through a wall since last
## time.
func keep(player: Player) -> void:
	# (A dummy squad's players walk through walls on purpose. One in the air is
	# over whatever's there: they're checked when they land.)
	if player.dummy or player.is_tossed():
		return
	player.stay_in_bounds()
	var at := player.global_position
	var from := player.map_spot if player.map_spot != Vector2.INF else at
	if not _is_fine(player, from, at):
		if game.on_map(from):
			at = _push(player, from, at)
		if not game.on_map(at):
			at = game.nearest_on_map(at)
		player.place_at(at)
	elif player.is_dead() and at != from:
		player.place_at(at)  # (shoved by what knocked them out: the X goes too)
	player.map_spot = at


## Whether `player` may be at `at`, having been at `from` last time.
func _is_fine(player: Player, from: Vector2, at: Vector2) -> bool:
	# The arena game has no walls to go through, only an edge (stay_in_bounds).
	if not player.collision_mask & WALLS:
		return true
	return game.on_map(at) and (at.distance_to(from) > LONGEST_SHOVE
		or not wall_between(player.get_world_2d(), from, at))


## Moves `player` from `from` towards `to` as a push: up to the first wall and
## along it. Returns where that leaves them.
func _push(player: Player, from: Vector2, to: Vector2) -> Vector2:
	player.global_position = from
	var left := to - from
	for i in 3:
		var hit := player.move_and_collide(left)
		if hit == null:
			break
		left = hit.get_remainder().slide(hit.get_normal())
	return player.global_position


## Whether the straight line `from` -> `to` touches a wall or fence.
static func wall_between(world: World2D, from: Vector2, to: Vector2) -> bool:
	if from.is_equal_approx(to):
		return false
	var query := PhysicsRayQueryParameters2D.create(from, to, WALLS)
	query.hit_from_inside = true
	return not world.direct_space_state.intersect_ray(query).is_empty()
