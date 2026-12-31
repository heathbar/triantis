extends "res://game/net/link_base.gd"
## Connects this squad's game to the other squads' games (squads game only;
## arena_game.gd adds it). Messages travel through the Squads autoload; what this
## shares with Braid's link is in game/net/link_base.gd.
##
## Maps: every squad plays on its own copy of the map. The copies tile a 2x2
## grid (Squads.SQUAD_GRID) and neighbours overlap by Squads.MAP_OVERLAP, so
## the strips along shared edges (and the centre, shared by all four) are on
## two or more squads' maps at once. Positions sent between games are in
## shared coordinates: a squad's own (local) position plus its map's offset.
##
## Players: every squad sends its players' positions to everyone. Another
## squad's player shows up here as a RemotePlayer while they're on our map,
## which (as nobody can leave their own map) means in a strip we share. Our
## enemies chase them too. Their shots are copied over just for show.
##
## Enemies: each enemy belongs to the squad that spawned it, and only that
## squad's game moves it, damages it and kills it. Enemies can't leave their
## owner's map. While one is near another squad's map, the owner sends its
## position there and that game shows a mirror: it hurts to touch (decided by
## the game whose player touched it) and can be shot, but hits on it are sent
## to the owner. Whoever lands the final blow gets the kill and the resource
## drops; the points are split by damage (Enemy.point_shares).
## Freezes, slows and sleeps put on a mirror go to its owner too (Enemy
## forward_status), and each update says which its enemies are under
## (Enemy.net_status), so mirrors show the ice cube, blue tint or moon.
##
## Equipment: whatever our players' equipment puts down shows up in the
## other squads' games too (game/net/equipment_share.gd): Healing Bubbles
## heal their players as well.
##
## Everything here is drawn as a child of this node, which sits at the world
## origin like the game scene's root.

const RemotePlayer := preload("res://game/net/remote_player.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const Guns := preload("res://game/weapons/guns.gd")
const ModShot := preload("res://game/class_mods/mod_shot.gd")

## An enemy this close to another squad's map (or on it) is mirrored there.
## It's also how far past their map edge their shots can still hit.
const NEAR_MAP_MARGIN := 60.0

## Size of one step across the grid: a map minus the strip it shares.
var _stride := Vector2.ZERO
## Our map's offset in shared coordinates.
var _offset := Vector2.ZERO


## Call before adding to the tree.
func setup(game_node: Node2D) -> void:
	super(game_node)
	_stride = game.grass_bounds.size * (1.0 - Squads.MAP_OVERLAP)
	_offset = _grid(my_squad) * _stride


func _can_see(local_pos: Vector2) -> bool:
	return game.grass_bounds.grow(NEAR_MAP_MARGIN).has_point(local_pos)


func _round_index() -> int:
	return game.director.index


func _send_update() -> void:
	_send_players()
	if game.is_wave_running():
		_send_enemies()


# --- Maps ---------------------------------------------------------------------

func _grid(squad: int) -> Vector2:
	return Vector2(Squads.SQUAD_GRID[squad])


func _to_shared(local_pos: Vector2) -> Vector2:
	return local_pos + _offset


func _to_local(shared_pos: Vector2) -> Vector2:
	return shared_pos - _offset


## A shared-coordinates position in our map's coordinates, and back.
func shared_to_local(shared_pos: Vector2) -> Vector2:
	return _to_local(shared_pos)


func local_to_shared(local_pos: Vector2) -> Vector2:
	return _to_shared(local_pos)


## Another squad's map, in our coordinates.
func _map_rect(squad: int) -> Rect2:
	var bounds: Rect2 = game.grass_bounds
	return Rect2(bounds.position + (_grid(squad) - _grid(my_squad)) * _stride, bounds.size)


## True if `local_pos` is also on another squad's map (a strip we share).
func is_shared(local_pos: Vector2) -> bool:
	for squad in Squads.squads_present():
		if squad != my_squad and _map_rect(squad).has_point(local_pos):
			return true
	return false


# --- Players ------------------------------------------------------------------

## One of our players fired (connected to each player's shot_fired).
func report_shot(shot: Node) -> void:
	_pending_shots.append([_to_shared(shot.global_position), shot.direction, shot.lifetime,
		shot.shooter.gun_id if is_instance_valid(shot.shooter) else ""])


func _send_players() -> void:
	var states := []
	for player in game.all_players:
		states.append([player.player_index, _to_shared(player.global_position),
			player.body.rotation, player.color, not player.is_dead(), player.skin,
			player.gun_id])
	Squads.send_players(states, _pending_shots, [])
	_pending_shots = []


func _on_remote_players(squad: int, states: Array, shots: Array, _events: Array) -> void:
	if squad == my_squad or squad < 0 or squad >= Squads.MAX_SQUADS:
		return
	for state in states:
		if not (state is Array and state.size() >= 5):
			continue
		var slot := int(state[0])
		var key := (squad << 4) | slot
		var proxy: Variant = _remote_players.get(key)
		if proxy == null or not is_instance_valid(proxy):
			proxy = RemotePlayer.new()
			proxy.map_bounds = game.grass_bounds
			proxy.setup(state[3], int(state[5]) if state.size() >= 6 else 0)
			proxy.apply(_to_local(state[1]), state[2], state[4], _gun_of(state))
			add_child(proxy)
			_remote_players[key] = proxy
		else:
			proxy.apply(_to_local(state[1]), state[2], state[4], _gun_of(state))
		proxy.heard_at = _clock
	for shot in shots:
		if shot is Array and shot.size() >= 3:
			_show_shot(squad, _to_local(shot[0]), shot[1], shot[2],
				str(shot[3]) if shot.size() >= 4 else "")


## Another squad's shot, just for show. It stops at the first enemy it meets,
## as the real one (in their game) does, and vanishes where theirs could no
## longer hit anything.
func _show_shot(squad: int, origin: Vector2, direction: Vector2, lifetime: float,
		gun_id: String) -> void:
	if not game.grass_bounds.grow(NEAR_MAP_MARGIN).has_point(origin):
		return  # Nowhere near our map.
	var gun := Guns.get_gun(gun_id)
	# A gun with its own look (a Flamethrower's puffs, an Arcane Staff's
	# orbs): drawn as it, flying through everything as the real one does.
	var shot: Node2D = ModShot.new() if gun.has("art") else Projectile.new()
	if gun.has("art"):
		shot.wave_art = gun["art"]
	shot.cosmetic = true
	shot.cosmetic_bounds = _map_rect(squad).grow(NEAR_MAP_MARGIN)
	shot.direction = direction
	shot.lifetime = lifetime
	shot.speed = gun.get("speed", Projectile.SPEED)
	shot.size = gun.get("size", Projectile.SIZE)
	shot.position = origin  # before add_child, so it never appears at the origin
	add_child(shot)


# --- Enemies ------------------------------------------------------------------

func register_enemy(enemy: Node, scene_path: String) -> void:
	super(enemy, scene_path)
	enemy.move_bounds = game.grass_bounds


## Send each other squad where our enemies near their map are. (Nothing near:
## nothing to send. Their mirrors of ours time out.)
func _send_enemies() -> void:
	_prune_owned()
	for squad in Squads.squads_present():
		if squad != my_squad:
			_send_enemy_ids(squad, _owned_in(_map_rect(squad).grow(NEAR_MAP_MARGIN)))


func _scale_mirror(mirror: Enemy, elite: bool) -> void:
	var wave: WaveDefinition = game.director.wave
	var scaling: PlayerScaling = game.wave_set.get_player_scaling()
	if wave:
		mirror.apply_modifiers(
			wave.enemy_health_multiplier * scaling.health_multiplier(game.director.player_count),
			wave.enemy_speed_multiplier)
	if elite:
		mirror.make_elite(scaling)


## One of our enemies died (arena_game.gd calls this from the enemy's `died`). Tells
## the other squads, so their mirrors of it go, and if one of their players
## landed the final blow, that squad gets the kill and the drops.
## Returns true if it was another squad's kill.
func owned_enemy_died(enemy: Node, at: Vector2) -> bool:
	_owned.erase(enemy.net_id)
	var killer: Vector2i = enemy.remote_killer
	Squads.send_enemy_died(enemy.net_id, killer.x, killer.y,
		enemy.point_shares(), enemy.resource_drops, _to_shared(at))
	return killer.x >= 0
