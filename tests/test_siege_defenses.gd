extends "res://tests/test_case.gd"
## What each of Siege's defenses does (game/siege/defenses/), one at a
## time on a plate with enemies stood round it.

const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")
const SiegeProgress := preload("res://game/siege/siege_progress.gd")
const SiegeDefense := preload("res://game/siege/siege_defense.gd")
const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const ModFxCore := preload("res://game/class_mods/mod_fx_core.gd")
const EnemyBullet := preload("res://game/enemies/enemy_bullet.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const Guns := preload("res://game/weapons/guns.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")

const TEST_PATH := "user://test_siege_defenses.cfg"
const DEVICE := 90
const ENEMIES := "res://game/enemies/%s.tscn"

var _game: GameBase
var _real := {}


func _enter_tree() -> void:
	use_test_profiles(TEST_PATH)


func _exit_tree() -> void:
	_stop()
	release_test_profiles(TEST_PATH)


## A wave with nobody coming, and the player far away where nothing hurts them.
func _start() -> void:
	_real = {"players": Global.players, "game_mode": Global.game_mode, "run_seed": Global.run_seed}
	Global.players = [{"slot": 0, "device": DEVICE, "character": 0, "skin": 0, "name": "", "profile": "", "bot": false}] as Array[Dictionary]
	Global.game_mode = Global.MODE_SIEGE
	Global.run_seed = 7
	_game = (load(Global.game_scene()) as PackedScene).instantiate()
	add_child(_game)
	await _frames(3)
	_player().dummy = true
	_player().place_at(Vector2(-300, 200))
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


func _player() -> Player:
	return _game.all_players[0]


## A plate with open floor 48 px to its right and all round it.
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


## Standing still at `at`, whatever pulls or pushes it.
func _enemy(at: Vector2, kind := "brute", still := true, health := 100000) -> Enemy:
	var enemy: Enemy = _game.spawn_enemy_at(load(ENEMIES % kind if kind != "enemy" else "res://game/enemies/enemy.tscn"), at)
	enemy.health = health
	enemy.set_physics_process(not still)
	return enemy


func _hurt(enemy: Enemy, from := 100000) -> int:
	return from - enemy.health


# --- All of them -------------------------------------------------------------------------

func test_everything_has_its_art_and_script() -> void:
	for item: Dictionary in SiegeDefenses.LIST:
		var defense := SiegeDefenses.make(item)
		check(defense != null and defense.get_script() != null, "%s has its script" % item["id"])
		defense.item = item
		var sheet := SiegeDefense.sheet(item.get("art", item["id"]))
		check(sheet != null, "%s has its picture" % item["id"])
		var cell := sheet.get_size() / Vector2(int(item.get("frames", 1)), 2)
		check_eq(cell, cell.floor(), "%s's sheet holds its %d frames" % [item["id"], int(item.get("frames", 1))])
		check(str(item["blurb"]).length() <= 60, "%s's blurb fits" % item["id"])
		defense.free()


# Not through the importer: headless, textures have no pixels.
func _picture(sheet: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(SiegeDefense.ART % sheet))


## Asked for: equipment stands on the plate's level light, but mustn't hide it.
func test_every_defense_leaves_its_level_light_showing() -> void:
	var light := _picture("build-plate-level-1")
	var plate := light.get_width()
	var lit: Array[Vector2i] = []
	for y in plate:
		for x in plate:
			if light.get_pixel(x, plate + y).a > 0.9:
				lit.append(Vector2i(x, y) - Vector2i.ONE * plate / 2)
	check(lit.size() > 100, "the light's lines (%d px)" % lit.size())
	for item: Dictionary in SiegeDefenses.LIST:
		var art := _picture(str(item.get("art", item["id"])).replace("_", "-"))
		var frames := int(item.get("frames", 1))
		var cell := Vector2i(art.get_width() / frames, art.get_height() / 2)
		var least := 1.0
		for frame in frames:
			var showing := 0
			for p in lit:
				var at := p + Vector2i(cell.x / 2, cell.y - int(SiegeDefense.GROUND))
				if not Rect2i(Vector2i.ZERO, cell).has_point(at) or art.get_pixel(at.x + frame * cell.x, at.y).a < 0.5:
					showing += 1
			least = minf(least, float(showing) / lit.size())
		check(least >= 0.5, "%s hides too much of it (%d%% shows)" % [item["id"], roundi(least * 100.0)])


## Every one built, upgraded, fought round, broken and rebuilt, and as a
## ghost, without a script error.
func test_everything_survives_a_fight() -> void:
	await _start()
	for item: Dictionary in SiegeDefenses.LIST:
		var id: String = item["id"]
		var ghost := SiegeDefenses.make(item)
		ghost.ghost = true
		ghost.game = _game
		ghost.setup(item, _player(), 0, 0.0)
		ghost.position = _open_plate().position
		_game.add_child(ghost)
		await _frames(2)
		ghost.free()
		var defense := _build(id)
		var at: Vector2 = defense.global_position
		_enemy(at + Vector2(26, 0), "brute", true)
		_enemy(at + Vector2(40, 6), "runner", false, 40)
		_enemy(at + Vector2(0, 30), "swarmling", false, 30)
		await _frames(12)
		_game.try_upgrade(_player(), defense)
		_game.try_upgrade(_player(), defense)
		check_eq(defense.level, 3, "%s at its best" % id)
		await _frames(12)
		if defense.solid:
			defense.hurt(9999999)
			await _frames(3)
			check(defense.rubble, "%s broken" % id)
			for enemy in get_tree().get_nodes_in_group("enemies"):
				enemy.free()
			check(_game.try_rebuild(_player(), defense), "%s rebuilt" % id)
			await _frames(3)
			check_eq(defense.hp, defense.max_hp, "%s whole again" % id)
		_game._start_build_phase(45.0)
		await _frames(2)
		_new_wave()
		await _clear(defense)
	_stop()


# --- How strong they are ---------------------------------------------------------------------

## Both, or each step would be that much longer instead of there being more.
func _hurry(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60 * times


## How many of a tight group of `count` Grunts get past `defense`.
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


## Asked for: one tower stops a couple of enemies, but not a tight group.
func test_one_tower_stops_a_couple_but_not_a_crowd() -> void:
	await _start()
	_hurry(6)
	for id: String in ["gun_turret", "scrap_slinger", "dart_turret", "minigun_nest"]:
		var tower := _build(id)
		var past := await _get_past(tower, 2)
		check(past <= 1, "%s: %d of 2 get past" % [id, past])
		past = await _get_past(tower, 10)
		check(past >= 3, "%s: %d of 10 get past" % [id, past])
		await _clear(tower)
	_hurry(1)
	_stop()


## Or it would hurt a whole pack a little and stop nobody.
func test_a_tower_finishes_one_before_the_next() -> void:
	await _start()
	var tower := _build("gun_turret")
	var first := _enemy(tower.global_position + Vector2(60, 0), "enemy")
	await _frames(3)
	check_eq(tower._target, first, "aims at the only one there")
	var nearer := _enemy(tower.global_position + Vector2(0, 40), "enemy")
	await _frames(60)
	check_eq(tower._target, first, "and stays on it when someone comes nearer")
	check_eq(_hurt(nearer), 0, "who isn't touched")
	first.take_damage(999999)
	await _frames(30)
	check_eq(tower._target, nearer, "until it falls")
	nearer.global_position = tower.global_position + Vector2(300, 0)
	await _frames(30)
	check(tower._target == null, "or walks out of range")
	await _clear(tower)
	_stop()


## A shell or a slow shot aimed at where a walker is only lands behind it.
func test_slow_shots_lead_their_target() -> void:
	await _start()
	_hurry(6)
	for id: String in ["mortar", "grenade_launcher", "orb_spire"]:
		var tower := _build(id)
		var enemy := _enemy(tower.global_position + Vector2(180, 0), "enemy", false)
		var ahead: Vector2 = tower._ahead(enemy, 1.0) - enemy.global_position
		check_near(ahead.length(), 0.0, "standing still: right at it")
		tower._cooldown = 0.5  # Until it's on its way.
		for i in 600:
			await get_tree().physics_frame
			if tower.damage_done > 0.0:
				break
		check(tower.damage_done > 0.0, "%s hits someone walking" % id)
		await _clear(tower)
	_hurry(1)
	_stop()


## Hits are whole numbers, so one that's too small would hide a level, even
## from the class that builds the worst.
func test_every_level_hits_harder() -> void:
	await _start()
	_player().set_attribute("engineering", -30)
	for item: Dictionary in SiegeDefenses.LIST:
		if not item.has("damage"):
			continue
		var defense := _build(item["id"])
		var before := 0
		for level in 3:
			defense.level = level + 1
			check(defense._damage() > before, "%s hits harder at level %d (%d)" % [item["id"], level + 1, defense._damage()])
			before = defense._damage()
		await _clear(defense)
	_stop()


## Asked for: towers do most of the work, so no gun gets through a wave.
func test_players_alone_are_no_match_for_a_wave() -> void:
	await _start()
	_game._start_wave()
	var health := 0.0
	for entry in _game._schedule:
		var enemy: Enemy = entry["group"].enemy_scene.instantiate()
		health += enemy.max_health * _game.wave_enemy_health() * SiegeTuning.ENEMY_HEALTH * entry["count"]
		enemy.free()
	# From the first enemy out to the last one's walk to the crystal.
	var time: float = _game._schedule[-1]["time"] + 30.0
	for class_id: String in SiegeProgress.ORDER:
		var most := Guns.base_dps(Guns.get_gun(CharacterClasses.get_class_data(class_id)["gun"])) * time
		check(most < health, "%s never missing: %d of %d" % [class_id, most, health])
	_stop()


# --- What they've dealt ---------------------------------------------------------------------

func _panel(defense: Node) -> String:
	_game.builder.open(_player(), defense.plate)
	var text := str(_game.builder.panel(_player())["lines"])
	_game.builder.close(_player())
	return text


## Asked for: each keeps count of its own damage, and its panel says so.
func test_each_keeps_count_of_what_it_deals() -> void:
	await _start()
	for item: Dictionary in SiegeDefenses.LIST:
		if not item.has("damage") or item["id"] in ["stake_wall", "crystal_wall", "explosive_barrel", "riposte_wall"]:
			continue  # (Those need setting off: the next test.)
		var defense := _build(item["id"])
		var before := _player().damage_total
		var far := 100.0 if item.has("min_range") else 24.0
		var enemy := _enemy(defense.global_position + Vector2(far, 0))
		if item["id"] in ["spike_trap", "razor_grass", "goo_pool", "razor_wire", "caltrops"]:
			enemy.global_position = defense.global_position
		for i in 60:
			await _frames(5)
			if defense.damage_done > 0.0:
				break
		check(defense.damage_done > 0.0, "%s counts its damage" % item["id"])
		check_near(defense.damage_done, _player().damage_total - before, "%s: as much as its builder's credited" % item["id"])
		check("Damage dealt: %d" % roundi(defense.damage_done) in _panel(defense), "%s says so" % item["id"])
		await _clear(defense)
	_stop()


func test_the_count_outlives_hits_and_breaking() -> void:
	await _start()
	var turret := _build("dart_turret")
	var enemy := _enemy(turret.global_position + Vector2(48, 0))
	await _frames(40)
	turret._cooldown = 9999.0
	for shot in get_tree().get_nodes_in_group("projectiles"):
		shot.free()
	var before: float = turret.damage_done
	await _frames(70)
	check(turret.damage_done > before, "its poison counts while it ticks")
	check_near(turret.damage_done, float(_hurt(enemy)), "it did all of this")
	enemy.take_damage(50, _player())
	check_near(turret.damage_done, float(_hurt(enemy)) - 50.0, "but not the player's own hit")
	enemy.free()
	before = turret.damage_done
	turret.hurt(9999999)
	check("Damage dealt: %d" % roundi(before) in _panel(turret), "there on the wreck's panel")
	check(_game.try_rebuild(_player(), turret), "rebuilt")
	_game.try_upgrade(_player(), turret)
	check_near(turret.damage_done, before, "and still there after")
	await _clear(turret)
	for id: String in ["stake_wall", "deadfall_pit", "explosive_barrel", "crystal_wall"]:
		var defense := _build(id)
		check("Damage dealt: 0" in _panel(defense), "%s starts at nothing" % id)
		enemy = _enemy(defense.global_position + (Vector2.ZERO if id == "deadfall_pit" else Vector2(30, 0)),
			"runner", true, 40)
		match id:
			"stake_wall":
				defense.stop_charge(enemy)
			"explosive_barrel":
				defense._go_off()
			"crystal_wall":
				var bullet := EnemyBullet.new()
				bullet.direction = Vector2.LEFT
				_game.add_child(bullet)
				bullet.global_position = defense.global_position + Vector2(16, 0)
				bullet.set_physics_process(false)
				defense.bounce_bullet(bullet)
				bullet.free()
		await _frames(20)
		check(defense.damage_done > 0.0, "%s counts" % id)
		await _clear(defense)
	_stop()


## Asked for: no "back" hint at something built, and nothing about damage at
## what deals none.
func test_what_a_built_ones_panel_leaves_out() -> void:
	await _start()
	var wall := _build("wall")
	check("sell" in _panel(wall) and not "back" in _panel(wall), "sell, but no back")
	check(not "Damage" in _panel(wall), "a plain wall deals none")
	wall.hurt(9999999)
	check("clear" in _panel(wall) and not "back" in _panel(wall), "nor at a broken one")
	await _clear(wall)
	_stop()


# --- Walls ----------------------------------------------------------------------------------

func test_walls_that_hurt() -> void:
	await _start()
	var wall := _build("hazard_wall")
	var enemy := _enemy(wall.global_position + Vector2(24, 0))
	await _frames(5)
	check(_hurt(enemy) > 0, "touching a Hazard Wall hurts")
	var first := _hurt(enemy)
	enemy.global_position += Vector2(60, 0)
	await _frames(70)
	check(_hurt(enemy) > first, "and goes on hurting after")
	await _clear(wall)
	wall = _build("riposte_wall")
	enemy = _enemy(wall.global_position + Vector2(48, 0))  # In its reach, but not wearing it down.
	wall.hurt(roundi(wall.max_hp * 0.15))
	await _frames(5)
	check_eq(_hurt(enemy), 0, "a Riposte Wall waits until it's had enough")
	check_eq(wall._frame(), 1, "and glows")
	wall.hurt(roundi(wall.max_hp * 0.1))
	await _frames(5)
	check(_hurt(enemy) > 10, "then lets it all out")
	first = _hurt(enemy)
	await _frames(40)
	check_eq(_hurt(enemy), first, "once")
	await _clear(wall)
	_stop()


func test_piston_wall_and_springboard_shove() -> void:
	await _start()
	for id: String in ["piston_wall", "springboard"]:
		var defense := _build(id)
		var off := Vector2(24, 0) if id == "piston_wall" else Vector2(2, 0)
		var enemy := _enemy(defense.global_position + off, "splitter", false)
		enemy.apply_slow(0.02, 9.0)
		var from := enemy.global_position
		await _frames(30)
		var moved := enemy.global_position - from
		check(moved.length() > 25.0, "%s sends it flying (%.0f px)" % [id, moved.length()])
		if id == "springboard":
			check(moved.normalized().dot(_game.up_lane(defense.global_position)) > 0.6, "back up the lane")
			check(defense._cooldown > 3.0, "and winds itself up again")
		await _clear(defense)
	_stop()


func test_crystal_wall_returns_bullets() -> void:
	await _start()
	for id: String in ["crystal_wall", "wall"]:
		var wall := _build(id)
		var enemy := _enemy(wall.global_position + Vector2(56, 0))
		var bullet: Node2D = EnemyBullet.new()
		bullet.direction = Vector2.LEFT
		bullet.position = wall.global_position + Vector2(24, 0)
		_game.add_child(bullet)
		await _frames(40)
		check(not is_instance_valid(bullet), "%s stops it" % id)
		if id == "crystal_wall":
			check(_hurt(enemy) > 0, "and it comes back at them")
			check_eq(wall.hp, wall.max_hp, "without a scratch")
		else:
			check_eq(_hurt(enemy), 0, "an ordinary wall doesn't send it back")
			check(wall.hp < wall.max_hp, "and is hurt")
		await _clear(wall)
	_stop()


func test_scrap_heap_grows_on_the_fallen() -> void:
	await _start()
	var heap := _build("scrap_heap")
	var hp: int = heap.max_hp
	heap.hurt(10)
	_enemy(heap.global_position + Vector2(40, 0), "runner", true, 1).take_damage(5)
	check(heap.max_hp > hp and heap.hp > hp - 10, "one falls beside it: tougher")
	var grown: int = heap.max_hp
	_game._on_enemy_died(null, heap.global_position + Vector2(400, 0), _enemy(heap.global_position, "runner"))
	check_eq(heap.max_hp, grown, "one far away does nothing")
	for i in 60:
		heap.enemy_fell(heap.global_position)
	check_eq(heap.max_hp, hp * 2, "twice as tough at most")
	check_eq(heap._frame(), 2, "and a good deal bigger")
	heap.hurt(99999)
	_game.try_rebuild(_player(), heap)
	check_eq(heap.max_hp, hp, "rebuilt, it starts small again")
	await _clear(heap)
	_stop()


func test_stake_wall_stops_chargers() -> void:
	await _start()
	var stun := {}
	for id: String in ["stake_wall", "wall"]:
		var wall := _build(id)
		var charger := _enemy(wall.global_position + Vector2(56, 0), "charger", false)
		charger._aim = Vector2.LEFT
		charger._set_phase(charger.Phase.CHARGE, 1.0)
		for i in 40:
			await _frames(1)
			if charger._phase == charger.Phase.RECOVER:
				break
		check_eq(charger._phase, charger.Phase.RECOVER, "%s ends the charge" % id)
		stun[id] = charger._timer
		check_eq(_hurt(charger) > 0, id == "stake_wall", "%s: %d damage to it" % [id, _hurt(charger)])
		check_near(_game.structure_damage_mult(charger, wall), 1.0 if id == "stake_wall" else 3.0, "and what it does to %s" % id)
		await _clear(wall)
	check(stun["stake_wall"] > stun["wall"] + 1.0, "and leaves it reeling for longer")
	_stop()


func test_shooting_through_a_gun_slit() -> void:
	await _start()
	var wall := _build("gun_slit_wall")
	var hits := {}
	for from_equipment: bool in [false, true]:
		var enemy := _enemy(wall.global_position + Vector2(56, 0))
		var shot := Projectile.new()
		shot.direction = Vector2.RIGHT
		shot.damage = 100
		shot.shooter = _player()
		shot.from_equipment = from_equipment
		shot.position = wall.global_position + Vector2(-24, 0)
		_game.add_child(shot)
		await _frames(20)
		hits[from_equipment] = _hurt(enemy)
		enemy.free()
	check_eq(hits[false], ceili(100 * (1.0 + wall.effect(wall.stat("boost")))), "a player's shot hits harder")
	check(hits[false] >= 130, "by about a third (%d)" % hits[false])
	check_eq(hits[true], 100, "a tower's doesn't")
	await _clear(wall)
	_stop()


# --- Towers ---------------------------------------------------------------------------------

## Whatever's in reach of each is hurt, wherever round it.
func test_towers_hurt_what_comes_near() -> void:
	await _start()
	for item: Dictionary in SiegeDefenses.LIST:
		if item["kind"] != "tower":
			continue
		var id: String = item["id"]
		for way: Vector2 in [Vector2.RIGHT, Vector2.UP]:
			var tower := _build(id)
			var enemy := _enemy(tower.global_position + way * (84.0 if id == "mortar" else 34.0))
			if not _game.map.is_floor_at(enemy.global_position):
				await _clear(tower)
				continue
			await _frames(150)
			check(_hurt(enemy) > 0, "%s hurts one %s" % [id, way])
			await _clear(tower)
	_stop()


func test_what_makes_each_tower_different() -> void:
	await _start()
	var tower := _build("marksman_tower")
	var weak := _enemy(tower.global_position + Vector2(0, 34), "runner", true, 50)
	var tough := _enemy(tower.global_position + Vector2(50, 0), "brute", true, 9000)
	await _frames(2)
	check_eq(tower._target, tough, "the Marksman goes for the toughest")
	check_eq(weak.health, 50, "not the nearest")
	await _clear(tower)

	tower = _build("minigun_nest")
	var enemy := _enemy(tower.global_position + Vector2(50, 0))
	await _frames(60)
	check_eq(_hurt(enemy), 0, "the Minigun spins up first")
	await _frames(90)
	check(_hurt(enemy) > 20, "then shreds (%d)" % _hurt(enemy))
	await _clear(tower)

	tower = _build("dart_turret")
	enemy = _enemy(tower.global_position + Vector2(50, 0))
	await _frames(100)
	var stacks := 0
	for child in enemy.get_children():
		if child is ModFxCore.Dot and child.kind == "toxin":
			stacks = child.stacks
	check(stacks >= 2, "darts stack poison (%d)" % stacks)
	await _clear(tower)

	tower = _build("junkyard_dog")
	var near := _enemy(tower.global_position + Vector2(34, 0))
	var runner := _enemy(tower.global_position + Vector2(0, -40), "runner")
	await _frames(60)
	check(_hurt(runner) > 0, "the dog goes for a Runner")
	check_eq(_hurt(near), 0, "before whoever's nearer")
	runner.free()
	near.free()
	await _frames(90)
	check(tower.dog.position.distance_to(tower.position + tower._bed) < 2.0, "and comes home after")
	var dog: Node = tower.dog
	await _clear(tower)
	check(not is_instance_valid(dog), "sold with its kennel")

	tower = _build("wind_tower")
	var line := [_enemy(tower.global_position + Vector2(36, 0)), _enemy(tower.global_position + Vector2(56, 0))]
	await _frames(40)
	check(_hurt(line[0]) > 0 and _hurt(line[1]) > 0, "a wind blade cuts through a line")
	await _clear(tower)

	tower = _build("pounder")
	enemy = _enemy(tower.global_position + Vector2(40, 0))
	await _frames(3)
	check(enemy._slow_mult < 0.1, "the Pounder stuns")
	await _clear(tower)
	_stop()


func test_scrap_slinger_drops() -> void:
	await _start()
	var tower := _build("scrap_slinger")
	var before := get_tree().get_nodes_in_group("pickups").size()
	for i in 300:
		tower._maybe_bonus(Vector2(-280, 200))
	await _frames(2)
	var got := get_tree().get_nodes_in_group("pickups").size() - before + _player().resources
	check(got > 30 and got < 95, "about one kill in five (%d of 300)" % got)
	_stop()


# --- Traps and supports ------------------------------------------------------------------------

func test_floor_traps() -> void:
	await _start()
	for id: String in ["razor_wire", "caltrops", "goo_pool", "spike_trap", "razor_grass", "tar_pit"]:
		var trap := _build(id)
		var enemy := _enemy(trap.global_position + Vector2(3, 3))
		await _frames(20)
		check_eq(_hurt(enemy) > 0, trap.item.has("damage"), "%s: %d damage" % [id, _hurt(enemy)])
		check_eq(enemy._slow_mult < 1.0, trap.item.has("slow"), "%s: slowed to %.2f" % [id, enemy._slow_mult])
		await _clear(trap)
	var trap := _build("caltrops")
	var enemy := _enemy(trap.global_position + Vector2(44, 0))
	await _frames(10)
	check(_hurt(enemy) > 0, "caltrops lie well beyond the plate")
	await _clear(trap)
	trap = _build("razor_grass")
	enemy = _enemy(trap.global_position)
	enemy.velocity = Vector2(120, 0)
	var quick: float = trap._speed_mult(enemy)
	enemy.velocity = Vector2(15, 0)
	check(quick > trap._speed_mult(enemy) * 3.0, "razor grass is worst for the fast")
	await _clear(trap)
	_stop()


func test_tar_burns() -> void:
	await _start()
	var tar := _build("tar_pit")
	var enemy := _enemy(tar.global_position)
	await _frames(30)
	check(not ModFxCore.is_burning(enemy), "tar by itself doesn't burn")
	var lit := _enemy(tar.global_position + Vector2(8, 0))
	_game.class_mod_fx.poison(lit, 1.0, 1.0, 0.0, null, false, "burn")
	await _frames(60)
	check(tar._burning > 0.0 and ModFxCore.is_burning(enemy), "someone on fire sets it, and everyone in it, alight")
	await _clear(tar)
	_stop()


func test_deadfall_pit_takes_ordinary_enemies() -> void:
	await _start()
	var pit := _build("deadfall_pit")
	var brute := _enemy(pit.global_position)
	await _frames(5)
	check_eq(_hurt(brute), 0, "not a Brute")
	brute.free()
	var first := _enemy(pit.global_position, "enemy", true, 5000)
	var second := _enemy(pit.global_position + Vector2(4, 0), "enemy", true, 5000)
	await _frames(5)
	check_eq(int(is_instance_valid(first) and not first.is_dead()) + int(is_instance_valid(second) and not second.is_dead()), 1,
		"one at a time, however tough")
	check(pit._frame() != 0, "it's open")
	await _frames(ceili(pit._wait() * 60.0) + 5)
	check(not (is_instance_valid(first) and not first.is_dead()) and not (is_instance_valid(second) and not second.is_dead()),
		"then the next")
	await _clear(pit)
	_stop()


## It carries them up the lane, but rests, or slow enemies would never get by.
func test_conveyor_belt() -> void:
	await _start()
	var belt := _build("conveyor_belt")
	var way: Vector2 = Vector2.from_angle(belt._way * PI / 2.0)
	check(way.dot(_game.up_lane(belt.global_position)) > 0.6, "it runs up the lane")
	var enemy := _enemy(belt.global_position - way * 10.0, "enemy", false)
	var from := enemy.global_position
	belt._cooldown = belt.stat("runs") * 0.9
	await _frames(20)
	check((enemy.global_position - from).dot(way) > 5.0, "carrying them back")
	enemy.free()
	var rested := false
	for i in 400:
		await _frames(1)
		rested = rested or not belt._running()
	check(rested, "and it stops now and then")
	await _clear(belt)
	_stop()


func test_pulses() -> void:
	await _start()
	for id: String in ["freeze_pylon", "flashbang_post", "sleep_gas_vent"]:
		var post := _build(id)
		var enemy := _enemy(post.global_position + Vector2(40, 0))
		await _frames(4)
		match id:
			"freeze_pylon":
				check(enemy.is_frozen(), "frozen")
			"flashbang_post":
				check(enemy._slow_mult < 0.1 and not enemy.is_frozen(), "stunned, not in ice")
			"sleep_gas_vent":
				check(enemy.is_asleep(), "asleep")
		check(post._cooldown > 4.0, "%s then waits" % id)
		await _clear(post)
	_stop()


## defenses.json is edited by hand: a slip is named, and costs no more than itself.
func test_numbers_come_from_the_file() -> void:
	SiegeDefenses.read_numbers()
	check(SiegeDefenses.problems.is_empty(), "the file is in order %s" % [SiegeDefenses.problems])
	var text := FileAccess.get_file_as_string(SiegeDefenses.NUMBERS)
	var path := "user://test_defenses.json"
	var write := func(from: String, to: String) -> void:
		check(from in text, "(%s is in it)" % from)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text.replace(from, to))
		file.close()
		SiegeDefenses.read_numbers(path)
	var turret: Dictionary = SiegeDefenses.find("gun_turret").duplicate(true)
	var line := '"gun_turret": {"cost": %d,' % turret["cost"]

	write.call(line, '"gun_turret": {"cost": 77,')
	check_eq(SiegeDefenses.problems.size(), 0, "a changed price is no problem")
	check_eq(str(SiegeDefenses.find("gun_turret")["cost"]), "77", "and counts at once, as a whole number")
	check_eq(SiegeDefenses.find("gun_turret")["damage"], turret["damage"], "nothing else changes")
	write.call(line, '"gun_turret": {"cost": 78, "dmg": 3,')
	check("gun_turret" in SiegeDefenses.problems[0] and "dmg" in SiegeDefenses.problems[0], "a misspelt stat %s" % [SiegeDefenses.problems])
	check_eq(SiegeDefenses.find("gun_turret")["cost"], 78, "costs only itself")
	write.call(line, '"gun_turret": {"cost": "lots",')
	check("cost" in SiegeDefenses.problems[0], "words for a number %s" % [SiegeDefenses.problems])
	write.call('"gun_turret":', '"gnu_turret":')
	check_eq(SiegeDefenses.problems.size(), 2, "a misspelt defense %s" % [SiegeDefenses.problems])
	SiegeDefenses.read_numbers()
	write.call(line, line + ",")
	var at := text.substr(0, text.find(line)).count("\n") + 1
	check("line %d:" % at in SiegeDefenses.problems[0], "a stray comma, on line %d: %s" % [at, SiegeDefenses.problems])
	check_eq(SiegeDefenses.find("gun_turret"), turret, "leaves the last good numbers")

	DirAccess.remove_absolute(path)
	SiegeDefenses.read_numbers()
	check(SiegeDefenses.problems.is_empty(), "and back")


## However long its pull gets, it lets go: enemies held for good never end a wave.
func test_gravity_well_lets_go() -> void:
	await _start()
	var well := _build("gravity_well")
	well.level = SiegeDefenses.MAX_LEVEL
	well.power = 2.0
	_enemy(well.global_position + Vector2(60, 0))
	var held := 0
	var free := 0
	for i in 60 * 9:
		await _frames(1)
		if well._pulling > 0.0:
			held += 1
		elif held > 0:
			free += 1
	check(held > 60 * 5, "a long pull (%d frames)" % held)
	check(free >= 60 * 1.9, "then a rest (%d frames)" % free)
	await _clear(well)
	_stop()


func test_explosive_barrel() -> void:
	await _start()
	var barrel := _build("explosive_barrel")
	await _shoot(barrel, false)
	check(barrel._full, "a shot with nobody near doesn't waste it")
	var enemy := _enemy(barrel.global_position + Vector2(44, 0))
	await _shoot(barrel, true)
	check(barrel._full, "nor does a tower's")
	await _shoot(barrel, false)
	check(not barrel._full, "a player's sets it off")
	var first := _hurt(enemy)
	check(first >= 60, "with a bang (%d)" % first)
	await _shoot(barrel, false)
	check_eq(_hurt(enemy), first, "only once")
	_game._start_build_phase(45.0)
	check(barrel._full, "it's refilled for the next wave")
	_new_wave()
	barrel.hurt(9999)
	check(_hurt(enemy) > first, "broken, it goes off too")
	check(barrel.rubble, "and is gone")
	await _clear(barrel)
	_stop()


## A shot from a player (or a tower) across `defense`, stopping short of anyone beyond.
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


func test_supports() -> void:
	await _start()
	var depot := _build("ammo_depot")
	var before: int = _player().boosted_attribute("fire_rate")
	await _frames(20)
	check_eq(_player().boosted_attribute("fire_rate"), before, "out of its reach: nothing")
	_player().place_at(depot.global_position + Vector2(40, 0))
	await _frames(20)
	check(_player().boosted_attribute("fire_rate") > before, "beside it they fire faster")
	_player().place_at(Vector2(-300, 200))
	await _frames(60)
	check_eq(_player().boosted_attribute("fire_rate"), before, "and it wears off")
	await _clear(depot)

	var post := _build("spotter_post")
	var enemy := _enemy(post.global_position + Vector2(50, 0))
	await _frames(3)
	check_near(enemy.damage_taken_multiplier, 1.0 + post.effect(0.25), "marked: more from everyone")
	await _clear(post)

	var mender := _build("repair_post")
	var wall := _build("wall")
	mender.item = mender.item.duplicate()
	mender.item["range"] = 9999.0
	wall.hurt(60)
	var hp: int = wall.hp
	await _frames(70)
	check(wall.hp > hp, "the Repair Post still mends")
	check_eq(mender._frame(), 1, "with its lamp lit")
	_stop()


## Someone in front of a wall is drawn over it, someone behind it under it.
func test_things_are_drawn_in_order_of_depth() -> void:
	await _start()
	check(_game.y_sort_enabled and _game.players_root.y_sort_enabled, "players, enemies and defenses are sorted together")
	check(_game.map.z_index < -3, "over the map")
	var wall := _build("wall")
	check_eq(wall.z_index, _player().z_index, "a wall is on their layer")
	check(_build("spike_trap").z_index < wall.z_index, "a trap is under them")
	wall.hurt(99999)
	check(wall.z_index < _player().z_index, "and so is rubble")
	_stop()
