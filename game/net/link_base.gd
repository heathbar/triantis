extends Node2D

const EquipmentShare := preload("res://game/net/equipment_share.gd")

const SEND_INTERVAL := 0.05
const STALE_TIME := 0.5
## So each message fits in one network packet (19 bytes an enemy plus about 60,
## of ENet's 1392): one sent in pieces is lost whole if any piece is.
const ENEMIES_PER_MESSAGE := 64
## Several updates long, so a lost packet or a slow frame on its owner's side
## doesn't make it blink out and back in. Dead ones go at once, by enemy_died.
const MIRROR_LINGER := 0.4
## Every enemy scene in here is in the kind table, whether or not the run's waves
## use it: a boss's minions and enemies a Boss Rush or custom run leaves out
## still need their own kind.
const ENEMY_DIR := "res://game/enemies/"

var game: Node2D
var my_squad := -1

## Enemies are identified to other squads by their index in here, so it must be
## the same in every game.
var _kinds: Array[String] = []
var _scene_cache := {}
var _next_enemy_id := 1
var _owned := {}
var _mirrors := {}
var _mirror_seen := {}
## An update sent just before the death can arrive after it (the death comes
## reliably, the updates don't), and mustn't bring the enemy back.
var _mirror_dead := {}
var _mirrors_heard := {}
var _remote_players := {}
var _pending_shots := []
var _send_timer := 0.0
## Stops while the game is paused.
var _clock := 0.0
var _equipment: EquipmentShare


func setup(game_node: Node2D) -> void:
	game = game_node
	my_squad = Squads.my_squad()
	_build_kinds()


func _build_kinds() -> void:
	for file in ResourceLoader.list_directory(ENEMY_DIR):
		if file.ends_with(".tscn"):
			_add_kind(load(ENEMY_DIR + file))
	for wave in game.wave_set.waves:
		for group in wave.enemy_groups:
			if group.enemy_scene:
				_add_kind(group.enemy_scene)
	_kinds.sort()


func _add_kind(scene: PackedScene) -> void:
	if scene == null or scene.resource_path in _kinds:
		return
	_kinds.append(scene.resource_path)
	var probe := scene.instantiate()
	var child: Variant = probe.get("child_scene")
	probe.free()
	if child is PackedScene:
		_add_kind(child)


func _ready() -> void:
	Squads.remote_players.connect(_on_remote_players)
	Squads.remote_enemies.connect(_on_remote_enemies)
	Squads.enemy_hit.connect(_on_enemy_hit)
	Squads.enemy_died.connect(_on_enemy_died)
	Squads.mode_message.connect(_on_mode_message)
	Squads.roster_changed.connect(_forget_departed_squads)
	_equipment = EquipmentShare.new()
	_equipment.game = game
	_equipment.to_shared = _to_shared
	_equipment.to_local = _to_local
	_equipment.can_see = _can_see
	add_child(_equipment)


func _physics_process(delta: float) -> void:
	_clock += delta
	_send_timer -= delta
	if _send_timer <= 0.0:
		_send_timer = SEND_INTERVAL
		_send_update()
	_forget_stale()


func _to_shared(local_pos: Vector2) -> Vector2:
	return local_pos


func _to_local(shared_pos: Vector2) -> Vector2:
	return shared_pos


func _can_see(_local_pos: Vector2) -> bool:
	return true


func _round_index() -> int:
	return 0


func _send_update() -> void:
	pass


## Health and speed matter only for what it does to our side, such as a bomber's
## blast.
func _scale_mirror(_mirror: Enemy, _elite: bool) -> void:
	pass


func _on_remote_players(_squad: int, _states: Array, _shots: Array, _events: Array) -> void:
	pass


func _on_link_message(_squad: int, _kind: String, _data: Array) -> void:
	pass


func share_equipment(deployed: Node) -> void:
	_equipment.share(deployed)


static func _gun_of(state: Array) -> String:
	return str(state[6]) if state.size() >= 7 else ""


func remote_player_keys() -> Array:
	return _remote_players.keys()


func remote_player(key: int) -> Node2D:
	var proxy: Variant = _remote_players.get(key)
	return proxy if proxy != null and is_instance_valid(proxy) else null


func _remove_remote_player(key: int) -> void:
	var proxy: Variant = _remote_players.get(key)
	_remote_players.erase(key)
	if proxy != null and is_instance_valid(proxy):
		proxy.queue_free()


## A scene missing from the kind table isn't sent at all, rather than turning up
## in other games as some other enemy.
func register_enemy(enemy: Node, scene_path: String) -> void:
	enemy.net_id = _next_enemy_id
	_next_enemy_id += 1
	var kind := _kinds.find(scene_path)
	if kind < 0:
		push_error("Squads link: enemy scene %s has no kind (not in %s or the waves)" % [scene_path, ENEMY_DIR])
		enemy.net_kind = -1
	else:
		enemy.net_kind = kind * 2 + int(enemy.is_elite)
	_owned[enemy.net_id] = enemy


func _prune_owned() -> void:
	for id in _owned.keys():
		var enemy: Variant = _owned[id]
		if not is_instance_valid(enemy) or enemy.is_dead():
			_owned.erase(id)


func _send_enemy_ids(squad: int, picked: Array) -> void:
	for first in range(0, picked.size(), ENEMIES_PER_MESSAGE):
		var ids := PackedInt32Array()
		var positions := PackedVector2Array()
		var kinds := PackedByteArray()
		var states := PackedByteArray()
		var healths := PackedInt32Array()
		var statuses := PackedByteArray()
		for k in range(first, mini(first + ENEMIES_PER_MESSAGE, picked.size())):
			var id: int = picked[k]
			var enemy: Variant = _owned[id]
			ids.append(id)
			positions.append(_to_shared(enemy.global_position))
			kinds.append(enemy.net_kind)
			states.append(enemy.net_state())
			healths.append(enemy.damage_to_kill())
			statuses.append(enemy.net_status())
		Squads.send_enemies(squad, _round_index(), ids, positions, kinds, states, healths, statuses)


func _owned_in(rect: Rect2) -> Array:
	var picked := []
	for id in _owned:
		var enemy: Variant = _owned[id]
		if enemy.net_kind >= 0 and rect.has_point(enemy.global_position):
			picked.append(id)
	return picked


## A big update takes several messages, so what isn't in this one may be in the
## next.
func _on_remote_enemies(owner_squad: int, wave: int, ids: PackedInt32Array,
		positions: PackedVector2Array, kinds: PackedByteArray, states: PackedByteArray,
		healths: PackedInt32Array, statuses: PackedByteArray) -> void:
	if owner_squad == my_squad or not game.is_wave_running() or wave != _round_index():
		return
	_mirrors_heard[owner_squad] = _clock
	for i in mini(ids.size(), mini(positions.size(), kinds.size())):
		var key := Vector2i(owner_squad, ids[i])
		if _mirror_dead.has(key):
			continue
		var at := _to_local(positions[i])
		var mirror: Variant = _mirrors.get(key)
		if mirror != null and is_instance_valid(mirror):
			mirror.mirror_report(at)
		else:
			mirror = _make_mirror(owner_squad, ids[i], kinds[i], at)
			if mirror:
				_mirrors[key] = mirror
		if mirror:
			_mirror_seen[key] = _clock
		if mirror and i < states.size():
			mirror.mirror_state(states[i])
		if mirror and i < healths.size():
			mirror.mirror_health(healths[i])
		if mirror and i < statuses.size():
			mirror.mirror_status(statuses[i])


func _make_mirror(owner_squad: int, id: int, kind: int, at: Vector2) -> Node:
	var kind_index := kind >> 1
	if kind_index >= _kinds.size():
		return null
	var path := _kinds[kind_index]
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var node := (_scene_cache[path] as PackedScene).instantiate()
	if not node is Enemy:
		node.free()
		return null
	var mirror: Enemy = node
	mirror.is_mirror = true
	mirror.forward_hit = _on_mirror_hit.bind(owner_squad, id)
	mirror.forward_status = _on_mirror_status.bind(owner_squad, id)
	mirror.forward_shove = _on_mirror_shove.bind(owner_squad, id)
	_scale_mirror(mirror, (kind & 1) == 1)
	mirror.mirror_report(at)  # Also places it, before it enters the tree.
	add_child(mirror)
	return mirror


func _remove_mirror(key: Vector2i) -> void:
	var mirror: Variant = _mirrors.get(key)
	_mirrors.erase(key)
	_mirror_seen.erase(key)
	if mirror != null and is_instance_valid(mirror):
		mirror.remove_from_group("enemies")
		mirror.queue_free()


## The damage is for its owner to apply.
func _on_mirror_hit(amount: int, source: Node, knockback: Vector2,
		owner_squad: int, id: int) -> void:
	var slot := -1
	if is_instance_valid(source) and "player_index" in source:
		slot = source.player_index
	Squads.send_enemy_hit(owner_squad, id, amount, slot, knockback)


## For its owner to apply too (Enemy.forward_status).
func _on_mirror_status(kind: String, mult: float, seconds: float,
		owner_squad: int, id: int) -> void:
	Squads.send_mode_message(owner_squad, ["enemy_status", id, kind, mult, seconds])


## Its owner moves it (Enemy.forward_shove).
func _on_mirror_shove(knockback: Vector2, owner_squad: int, id: int) -> void:
	Squads.send_mode_message(owner_squad, ["enemy_shove", id, knockback])


func _on_mode_message(squad: int, data: Array) -> void:
	if data.is_empty() or squad == my_squad:
		return
	var kind := str(data[0])
	match kind:
		"enemy_status":
			_apply_enemy_status(data)
		"enemy_shove":
			if data.size() >= 3 and data[2] is Vector2 and game.is_wave_running():
				var enemy: Variant = _owned.get(int(data[1]))
				if enemy != null and is_instance_valid(enemy) and not enemy.is_dead():
					enemy.apply_knockback(data[2])
		_:
			_on_link_message(squad, kind, data)


func _apply_enemy_status(data: Array) -> void:
	if data.size() < 5 or not game.is_wave_running():
		return
	var enemy: Variant = _owned.get(int(data[1]))
	if enemy == null or not is_instance_valid(enemy) or enemy.is_dead():
		return
	if str(data[2]) == "sleep":
		enemy.apply_sleep(float(data[4]))
	else:
		enemy.apply_slow(clampf(float(data[3]), 0.0, 1.0), float(data[4]))


func _on_enemy_hit(shooter_squad: int, id: int, amount: int, shooter_slot: int,
		knockback: Vector2) -> void:
	if not game.is_wave_running():
		return
	var enemy: Variant = _owned.get(id)
	if enemy != null and is_instance_valid(enemy) and not enemy.is_dead():
		enemy.take_remote_damage(amount, shooter_squad, shooter_slot, knockback)


## A bomber's blasts here before it goes.
func _on_enemy_died(owner_squad: int, id: int, killer_squad: int, killer_slot: int,
		point_shares: Dictionary, drops: int, at: Vector2) -> void:
	var key := Vector2i(owner_squad, id)
	var mirror: Variant = _mirrors.get(key)
	if mirror != null and is_instance_valid(mirror) and game.is_wave_running():
		mirror.mirror_died(_to_local(at))
	_remove_mirror(key)
	_mirror_dead[key] = _clock
	game.pay_point_shares(point_shares, my_squad)
	if killer_squad == my_squad:
		game.credit_remote_kill(killer_slot, drops, _to_local(at))


func clear_wave() -> void:
	for key in _mirrors.keys():
		_remove_mirror(key)
	_mirror_seen.clear()
	_mirror_dead.clear()
	_mirrors_heard.clear()
	_owned.clear()


func _forget_stale() -> void:
	for key in _remote_players.keys():
		var proxy: Variant = _remote_players[key]
		if not is_instance_valid(proxy) or _clock - proxy.heard_at > STALE_TIME:
			_remove_remote_player(key)
	for owner_squad in _mirrors_heard.keys():
		if _clock - _mirrors_heard[owner_squad] > STALE_TIME:
			_mirrors_heard.erase(owner_squad)
			for key in _mirrors.keys():
				if key.x == owner_squad:
					_remove_mirror(key)
	var gone := []
	for key in _mirror_seen:
		if _clock - _mirror_seen[key] > MIRROR_LINGER:
			gone.append(key)
	for key in gone:
		_remove_mirror(key)
	gone.clear()
	for key in _mirror_dead:
		if _clock - _mirror_dead[key] > STALE_TIME:
			gone.append(key)
	for key in gone:
		_mirror_dead.erase(key)


func _forget_departed_squads() -> void:
	var present := Squads.squads_present()
	for key in _remote_players.keys():
		if (key >> 4) not in present:
			_remove_remote_player(key)
	for key in _mirrors.keys():
		if key.x not in present:
			_remove_mirror(key)
