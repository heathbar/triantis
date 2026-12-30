extends "res://tests/test_case.gd"
## The end-of-run DAMAGE page's numbers (scripts/damage_stats.gd): what each
## hit counts as (gun, melee, equipment, Class Mods), marks' and shred's extra
## for whoever's mod it is, bomber blasts for the weapon that set them off,
## and the page itself (scripts/ui/wave_summary.gd).

const PLAYER_SCENE := "res://scenenodethings/player.tscn"
const ENEMY_SCENE := "res://scenenodethings/enemy.tscn"
const BOMBER_SCENE := "res://scenenodethings/enemies/bomber.tscn"
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const Projectile := preload("res://scripts/projectile.gd")
const WaveSummary := preload("res://scripts/ui/wave_summary.gd")


func test_hits_count_as_what_dealt_them() -> void:
	var world := _world()
	var player := _player(world, Vector2(500, 0))
	var enemy := _enemy(world, Vector2.ZERO, 100)
	DamageStats.push(DamageStats.GUN)
	enemy.take_damage(4, player)
	DamageStats.pop()
	DamageStats.push(DamageStats.MELEE)
	enemy.take_damage(3, player)
	DamageStats.pop()
	enemy.take_damage(2, player)
	check_eq(player.damage_by_kind, {DamageStats.GUN: 4.0, DamageStats.MELEE: 3.0,
		DamageStats.EQUIPMENT: 2.0}, "each hit counts as what dealt it (nothing said: equipment)")
	check_eq(player.damage_total, 9.0, "the debug total still counts every hit")
	DamageStats.push(DamageStats.GUN)
	DamageStats.push(DamageStats.CLASS_MOD)
	check_eq(DamageStats.current(), DamageStats.CLASS_MOD, "the innermost push wins")
	DamageStats.pop()
	check_eq(DamageStats.current(), DamageStats.GUN, "popping goes back to the outer one")
	DamageStats.pop()
	world.free()


func test_overkill_is_left_out() -> void:
	var world := _world()
	var player := _player(world, Vector2(500, 0))
	var enemy := _enemy(world, Vector2.ZERO, 10)
	DamageStats.push(DamageStats.GUN)
	enemy.take_damage(50, player)
	DamageStats.pop()
	check_eq(player.damage_by_kind, {DamageStats.GUN: 10.0}, "only the health it took counts")
	await _clear(world)


func test_a_marks_extra_goes_to_the_marker() -> void:
	var fx := _fx()
	var marker := _player(fx.game, Vector2(500, 0))
	var hitter := _player(fx.game, Vector2(-500, 0))
	var enemy := _enemy(fx.game, Vector2.ZERO, 100)
	fx.mark(enemy, 1.5, 5.0, 0.0, 0, marker)
	DamageStats.push(DamageStats.GUN)
	enemy.take_damage(10, hitter)
	DamageStats.pop()
	check_eq(enemy.health, 85, "the mark still makes it take +50%")
	check_eq(hitter.damage_by_kind, {DamageStats.GUN: 10.0}, "the hitter gets their hit's own damage")
	check_eq(marker.damage_by_kind, {DamageStats.CLASS_MOD: 5.0}, "the marker's Class Mods get the extra")
	_free_fx(fx)


func test_mark_and_shred_share_the_extra() -> void:
	var fx := _fx()
	var marker := _player(fx.game, Vector2(500, 0))
	var shredder := _player(fx.game, Vector2(-500, 0))
	var enemy := _enemy(fx.game, Vector2.ZERO, 1000)
	fx.mark(enemy, 1.5, 5.0, 0.0, 0, marker)
	fx._shred_hit(enemy, {"per": 0.1, "max": 5}, shredder, 10)  # x1.1
	DamageStats.push(DamageStats.MELEE)
	enemy.take_damage(20, shredder)  # 20 x 1.65 = 33
	DamageStats.pop()
	check_eq(enemy.health, 967, "mark and shred multiply")
	check_near(float(shredder.damage_by_kind.get(DamageStats.MELEE, 0.0)), 20.0, "the hit's own damage")
	# 13 extra, shared 0.5 : 0.1 between the mark and the shred.
	check_near(float(marker.damage_by_kind.get(DamageStats.CLASS_MOD, 0.0)), 13.0 * 5.0 / 6.0,
		"the mark's share", 0.01)
	check_near(float(shredder.damage_by_kind.get(DamageStats.CLASS_MOD, 0.0)), 13.0 / 6.0,
		"the shred's share", 0.01)
	fx._unmark(enemy.get_instance_id())
	check_eq(enemy.damage_taken_by.size(), 1, "an expired mark stops counting")
	_free_fx(fx)


func test_another_squads_mark_credits_nobody_extra() -> void:
	var fx := _fx()
	var hitter := _player(fx.game, Vector2(500, 0))
	var enemy := _enemy(fx.game, Vector2.ZERO, 100)
	fx.mark(enemy, 1.5, 5.0)  # (as a mark sent over from another squad arrives)
	DamageStats.push(DamageStats.GUN)
	enemy.take_damage(10, hitter)
	DamageStats.pop()
	check_eq(enemy.health, 85, "it still takes the extra")
	check_eq(hitter.damage_by_kind, {DamageStats.GUN: 10.0}, "the hitter only gets their own hit")
	_free_fx(fx)


func test_points_are_split_by_damage() -> void:
	var world := _world()
	var tank := _player(world, Vector2(500, 0))
	var sniper := _player(world, Vector2(-500, 0))
	sniper.player_index = tank.player_index + 1
	var enemy := _enemy(world, Vector2.ZERO, 100)
	enemy.points_value = 10
	enemy.take_damage(70, tank)
	enemy.take_remote_damage(20, 2, 3)
	enemy.take_damage(500, sniper)
	var shares := enemy.point_shares()
	check_near(float(shares[Vector2i(Enemy.OUR_SQUAD, tank.player_index)]), 7.0, "most of the damage, most of the points")
	check_near(float(shares[Vector2i(Enemy.OUR_SQUAD, sniper.player_index)]), 1.0, "overkill isn't worth points")
	check_near(float(shares[Vector2i(2, 3)]), 2.0, "a player on another screen")
	await _clear(world)


func test_unowned_damage_is_worth_nobodys_points() -> void:
	var world := _world()
	var player := _player(world, Vector2(500, 0))
	var enemy := _enemy(world, Vector2.ZERO, 100)
	enemy.points_value = 10
	enemy.take_damage(10, player)
	enemy.take_damage(500)
	var shares := enemy.point_shares()
	check_eq(shares.size(), 1, "only the player is paid")
	check_near(float(shares.values()[0]), 1.0, "and only for their own damage")
	await _clear(world)


func test_a_marks_extra_earns_the_marker_points() -> void:
	var fx := _fx()
	var marker := _player(fx.game, Vector2(500, 0))
	var hitter := _player(fx.game, Vector2(-500, 0))
	hitter.player_index = marker.player_index + 1
	var enemy := _enemy(fx.game, Vector2.ZERO, 150)
	enemy.points_value = 30
	fx.mark(enemy, 1.5, 5.0, 0.0, 0, marker)
	enemy.take_damage(100, hitter)
	var shares := enemy.point_shares()
	check_near(float(shares[Vector2i(Enemy.OUR_SQUAD, hitter.player_index)]), 20.0, "the hit's own damage")
	check_near(float(shares[Vector2i(Enemy.OUR_SQUAD, marker.player_index)]), 10.0, "the mark's extra")
	_free_fx(fx)


func test_a_bombers_blast_counts_as_the_weapon_that_killed_it() -> void:
	var world := _world()
	var player := _player(world, Vector2(800, 0))  # out of the blast
	var bomber: Enemy = load(BOMBER_SCENE).instantiate()
	world.add_child(bomber)
	var near := _enemy(world, Vector2(20, 0), 10000)
	var bomber_health := bomber.health
	DamageStats.push(DamageStats.MELEE)
	bomber.take_damage(99999, player)
	DamageStats.pop()
	var blast := 10000 - near.health
	check(blast > 0, "the blast hurt the enemy beside it")
	check_eq(player.damage_by_kind.keys(), [DamageStats.MELEE], "all of it is the killing weapon's")
	check_near(float(player.damage_by_kind.get(DamageStats.MELEE, 0.0)), float(bomber_health + blast),
		"the bomber's health and its blast's damage")
	await _clear(world)


func test_poison_remembers_what_made_it() -> void:
	var fx := _fx()
	var player := _player(fx.game, Vector2(500, 0))
	var poisoned := _enemy(fx.game, Vector2.ZERO, 1000)
	var burning := _enemy(fx.game, Vector2(0, 100), 1000)
	DamageStats.push(DamageStats.CLASS_MOD)  # (as Toxin's hit does)
	fx.poison(poisoned, 4.0, 3.0, 0.0, player)
	DamageStats.pop()
	DamageStats.push(DamageStats.GUN)  # (the Flamethrower's own fire)
	fx.poison(burning, 4.0, 3.0, 0.0, player, false, "burn")
	DamageStats.pop()
	for enemy: Enemy in [poisoned, burning]:
		for child in enemy.get_children():
			if child is ClassModFx.Dot:
				child._physics_process(0.6)  # one tick, outside any hit
	check_eq(player.damage_by_kind.get(DamageStats.CLASS_MOD, 0.0), 2.0, "Toxin's ticks are the mod's")
	check_eq(player.damage_by_kind.get(DamageStats.GUN, 0.0), 2.0, "the Flamethrower's fire is the gun's")
	_free_fx(fx)


func test_grenade_bursts_are_the_mods_and_orb_pops_the_guns() -> void:
	var world := _world()
	var player := _player(world, Vector2(800, 0))
	var enemy := _enemy(world, Vector2(10, 0), 1000)
	var grenade := _burst_shot(world, player)
	grenade.burst_by_mod = true
	grenade._pop()
	var orb := _burst_shot(world, player)
	orb._pop()
	check_eq(player.damage_by_kind, {DamageStats.CLASS_MOD: 10.0, DamageStats.GUN: 10.0},
		"an Underbarrel burst is the mod's, the gun's own pop is the gun's")
	check_eq(enemy.health, 980, "both hit")
	var focus := _burst_shot(world, player)
	focus._pop(null, true)  # Focus III's extra pop
	check_eq(player.damage_by_kind.get(DamageStats.CLASS_MOD), 20.0, "a pop a mod set off is the mod's")
	await _clear(world)


func test_what_shots_count_as() -> void:
	var shot := Projectile.new()
	check_eq(shot.damage_kind(), DamageStats.GUN, "a player's own shot is their gun's")
	shot.from_equipment = true
	check_eq(shot.damage_kind(), DamageStats.EQUIPMENT, "a turret's or drone's is equipment")
	shot.from_equipment = false
	shot.source_kind = "gun_port"
	check_eq(shot.damage_kind(), DamageStats.EQUIPMENT, "a Campaign wall turret's is equipment")
	var modded := ModShot.new()
	check_eq(modded.damage_kind(), DamageStats.GUN, "a modded shot is still the gun's")
	modded.set_meta("melee", true)
	check_eq(modded.damage_kind(), DamageStats.CLASS_MOD, "a Wind Cutter blade is the mod's")
	shot.free()
	modded.free()


func test_snapshot_rounds_and_totals() -> void:
	var player: Player = load(PLAYER_SCENE).instantiate()
	player.damage_by_kind = {DamageStats.GUN: 10.4, DamageStats.CLASS_MOD: 2.6}
	var row := DamageStats.snapshot(player)
	check_eq(row["gun"], 10, "gun")
	check_eq(row["melee"], 0, "nothing dealt is 0")
	check_eq(row["class_mod"], 3, "class mods")
	check_eq(DamageStats.total(row), 13, "total")
	player.free()


func test_damage_text() -> void:
	check_eq(WaveSummary.damage_text(0), "0", "zero")
	check_eq(WaveSummary.damage_text(999), "999", "under a thousand")
	check_eq(WaveSummary.damage_text(1234), "1,234", "thousands")
	check_eq(WaveSummary.damage_text(100000), "100,000", "hundreds of thousands")
	check_eq(WaveSummary.damage_text(1234567), "1.23M", "millions")


func test_damage_page_lists_players_by_total() -> void:
	var summary := WaveSummary.new()
	add_child(summary)
	summary._table_holder = VBoxContainer.new()
	summary.add_child(summary._table_holder)
	var results := {"damage": [
		{"label": "Low", "slot": 0, "color": Color.RED, "gun": 5, "melee": 0, "equipment": 0, "class_mod": 0},
		{"label": "High", "slot": 1, "color": Color.BLUE, "gun": 1000, "melee": 20, "equipment": 3,
			"class_mod": 400},
	]}
	summary._build_damage_table(results)
	var table: Node = summary._table_holder.get_child(0)
	check_eq(table.get_child_count(), 3, "a heading and a row per player")
	var heading: Node = table.get_child(0)
	check_eq(heading.get_child(4).text, "Class Mods", "the columns")
	var first: Node = table.get_child(1).get_child(0)
	check_eq(first.get_child(0).text, "High", "most damage first")
	check_eq(first.get_child(1).text, "1,000", "gun")
	check_eq(first.get_child(5).text, "1,423", "total")
	summary._table_holder.get_child(0).free()
	summary._build_damage_table({})
	check_eq(summary._table_holder.get_child(0).text, "No damage stats from this game",
		"an older game's results say so")
	summary.free()


func test_team_results_merge_damage_rows() -> void:
	var a := {"players": [], "stats": [], "damage": [{"label": "A", "slot": 0, "gun": 1}]}
	var b := {"players": [], "stats": [], "damage": [{"label": "B", "slot": 0, "gun": 2}]}
	var merged := WaveSummary.merge_results(WaveSummary.merge_results({}, a, 0), b, 1)
	check_eq(merged["damage"].size(), 2, "both games' players")
	check_eq(merged["damage"][1]["slot"], Global.MAX_PLAYERS, "the second game's slots moved up")


func test_tabs_shrink_to_fit_four_squads() -> void:
	var summary := WaveSummary.new()
	# Siege, whose DEFENSES tab makes five, is never a squads game.
	var pages := WaveSummary.Page.values().filter(func(page: int) -> bool: return page != WaveSummary.Page.DEFENSES)
	for squad in 4:
		summary._squads.append({})
		for page in pages:
			summary._pages.append([squad, page])
	var size := summary._tab_font_size()
	check(size < WaveSummary.TAB_FONT_SIZE, "sixteen tabs shrink")
	check(summary._tab_bar_width(size) <= WaveSummary.TAB_BAR_MAX_WIDTH, "and fit")
	summary._squads.resize(1)
	summary._pages.resize(4)
	check_eq(summary._tab_font_size(), WaveSummary.TAB_FONT_SIZE, "one squad's four tabs don't")
	check_eq(summary._tab_name(WaveSummary.Page.SCOREBOARD), "SCOREBOARD", "nor lose their full names")
	summary.free()


func _world() -> Node2D:
	var world := Node2D.new()
	add_child(world)
	return world


## Lets deferred blast clouds land, then removes everything.
func _clear(world: Node2D) -> void:
	await get_tree().process_frame
	world.free()


func _fx() -> Node:
	var fx := ClassModFx.new()
	fx.game = _world()
	add_child(fx)
	return fx


func _free_fx(fx: Node) -> void:
	fx.game.free()
	fx.free()


func _player(world: Node2D, at: Vector2) -> Player:
	var player: Player = load(PLAYER_SCENE).instantiate()
	player.position = at
	world.add_child(player)
	return player


func _enemy(world: Node2D, at: Vector2, health: int) -> Enemy:
	var enemy: Enemy = load(ENEMY_SCENE).instantiate()
	enemy.position = at
	world.add_child(enemy)
	enemy.health = health
	return enemy


## A shot that bursts for its full damage (10) within 30 px, fired by `player`.
func _burst_shot(world: Node2D, player: Player) -> Node:
	var shot := ModShot.new()
	shot.shooter = player
	shot.damage = 10
	shot.burst_radius = 30.0
	shot.burst_mult = 1.0
	world.add_child(shot)
	shot.set_physics_process(false)  # (it stays put: only _pop hits anything)
	return shot
