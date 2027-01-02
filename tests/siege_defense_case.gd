extends "res://tests/test_case.gd"

const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeDefense := preload("res://game/siege/siege_defense.gd")
const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const ModFxCore := preload("res://game/class_mods/mod_fx_core.gd")
const EnemyBullet := preload("res://game/enemies/enemy_bullet.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const Guns := preload("res://game/weapons/guns.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")

const DEVICE := 90
const ENEMIES := "res://game/enemies/%s.tscn"

var _game: GameBase
var _real := {}
var _kit := {}
# One each: a file's last test is still going as the next file's first starts.
var _profiles := "user://%s.cfg" % get_script().resource_path.get_file().get_basename()


func _enter_tree() -> void:
	use_test_profiles(_profiles)


func _exit_tree() -> void:
	_stop()
	release_test_profiles(_profiles)


func _start(players := 1) -> void:
	_real = {"players": Global.players, "game_mode": Global.game_mode, "run_seed": Global.run_seed}
	Global.players = [] as Array[Dictionary]
	for i in players:
		Global.players.append({"slot": i, "device": DEVICE + i, "character": i, "skin": i, "name": "", "profile": "", "bot": false})
	Global.players[0].merge(_kit, true)
	Global.game_mode = Global.MODE_SIEGE
	Global.run_seed = 7
	_game = (load(Global.game_scene()) as PackedScene).instantiate()
	add_child(_game)
	# One enemy in twenty stops to break a tower first, and would fail a test by chance.
	_game.targeting.grudge_chance = 0.0
	await _frames(3)
	for i in players:
		_player(i).dummy = true
		_player(i).place_at(Vector2(-300 + 30 * i, 200))
	_new_wave()


func _new_wave() -> void:
	_game._start_wave()
	_game._schedule.clear()
	_game._schedule.append({"time": 9999.0, "group": null, "elites": 0, "count": 1})


func _stop() -> void:
	if _game == null:
		return
	_game.free()
	_game = null
	SiegeProgress.reset_guests()
	get_tree().paused = false
	Global.players = _real["players"]
	Global.game_mode = _real["game_mode"]
	Global.run_seed = _real["run_seed"]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _player(index := 0) -> Player:
	return _game.all_players[index]


func _open_plate() -> Node:
	for plate: Node in _game.plates:
		if plate.defense != null:
			continue
		var clear := true
		for d: Vector2 in [Vector2(56, 0), Vector2(40, 0), Vector2(0, 40), Vector2(0, -40), Vector2(-40, 0)]:
			clear = clear and _game.map.is_floor_at(plate.global_position + d)
		if clear:
			return plate
	return null


func _build(id: String) -> Node:
	_game.give_bp(_player(), 1000)
	var plate := _open_plate()
	check(plate != null, "somewhere to put %s" % id)
	check(_game.try_place(_player(), SiegeDefenses.find(id), plate), "%s goes up" % id)
	plate.defense._cooldown = 0.0
	return plate.defense


func _clear(defense: Node) -> void:
	for group: String in ["enemies", "projectiles"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	if is_instance_valid(defense):
		_game.try_sell(_player(), defense)
	await _frames(2)


func _enemy(at: Vector2, kind := "brute", still := true, health := 100000) -> Enemy:
	var enemy: Enemy = _game.spawn_enemy_at(load(ENEMIES % kind if kind != "enemy" else "res://game/enemies/enemy.tscn"), at)
	enemy.health = health
	enemy.set_physics_process(not still)
	return enemy


func _hurt(enemy: Enemy, from := 100000) -> int:
	return from - enemy.health


## Both, or each step would be that much longer instead of there being more.
func _hurry(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60 * times


func _get_past(defense: Node, count: int) -> int:
	var from: Vector2 = defense.global_position + Vector2(260, 0)
	for i in count:
		var at := from + Vector2.from_angle(i * 2.4) * 12.0 * sqrt(i)
		_game.spawn_enemy_at(load("res://game/enemies/enemy.tscn"), _game.map.nearest_floor(at))
	var past := 0
	for i in 3000:
		await get_tree().physics_frame
		var left := 0
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_dead():
				continue
			if enemy.global_position.distance_to(_game.crystal.global_position) < 60.0:
				past += 1
				enemy.free()
			else:
				left += 1
		if left == 0:
			break
	return past


func _panel(defense: Node) -> String:
	_game.builder.open(_player(), defense.plate)
	var text := str(_game.builder.panel(_player())["lines"])
	_game.builder.close(_player())
	return text


func _shoot(defense: Node, from_equipment: bool) -> void:
	var shot := Projectile.new()
	shot.direction = Vector2.UP
	shot.speed = 240.0
	shot.lifetime = 0.2
	shot.shooter = _player()
	shot.from_equipment = from_equipment
	shot.position = defense.global_position + Vector2(0, 24)
	_game.add_child(shot)
	await _frames(16)


func _build_beside(first: Node, id: String) -> Node:
	var best: Node = null
	for plate: Node in _game.plates:
		if plate.defense != null or not first._in_the_open(plate):
			continue
		if best == null or first.global_position.distance_squared_to(plate.global_position) \
				< first.global_position.distance_squared_to(best.global_position):
			best = plate
	check(best != null, "somewhere to put %s" % id)
	_game.give_bp(_player(), 1000)
	check(_game.try_place(_player(), SiegeDefenses.find(id), best), "%s goes up" % id)
	best.defense._cooldown = 0.0
	return best.defense


## Plates are far apart.
func _tweak(defense: Node, stats: Dictionary) -> void:
	defense.item = defense.item.duplicate()
	defense.item.merge(stats, true)


func _until(condition: Callable, most := 300) -> bool:
	for i in most:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()
