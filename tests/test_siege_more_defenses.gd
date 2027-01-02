extends "res://tests/siege_defense_case.gd"

const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")

const RIGHT := Vector2.RIGHT


func _is_dead(enemy: Variant) -> bool:
	return not is_instance_valid(enemy) or enemy.is_dead()


func _dot(enemy: Enemy, kind: String) -> Node:
	for child in enemy.get_children():
		if child is ModFxCore.Dot and child.kind == kind and not child.is_queued_for_deletion():
			return child
	return null


func test_powder_wall() -> void:
	await _start()
	var wall := _build("powder_wall")
	var enemy := _enemy(wall.global_position + RIGHT * 34.0)
	wall.hurt(roundi(wall.max_hp * 0.8))
	await _frames(2)
	check_eq(_hurt(enemy), 0, "standing, it only fizzes")
	check(wall._frame() > 0, "(its fuse is lit)")
	wall.hurt(9999999)
	await _frames(2)
	check(_hurt(enemy) >= 100, "broken, it blows up (%d)" % _hurt(enemy))
	var first := _hurt(enemy)
	enemy.free()
	check(_game.try_rebuild(_player(), wall), "rebuilt")
	enemy = _enemy(wall.global_position + RIGHT * 34.0)
	wall.hurt(9999999)
	await _frames(2)
	check_eq(_hurt(enemy), first, "it's loaded again")
	await _clear(wall)
	_stop()


func test_riot_screen() -> void:
	await _start()
	for id: String in ["riot_screen", "wall"]:
		var wall := _build(id)
		var bullet: Node2D = EnemyBullet.new()
		bullet.direction = Vector2.LEFT
		bullet.position = wall.global_position + RIGHT * 24.0
		_game.add_child(bullet)
		await _frames(30)
		check(not is_instance_valid(bullet), "%s stops a bullet" % id)
		check_eq(wall.hp == wall.max_hp, id == "riot_screen", "and what's left of %s" % id)
		wall.take_enemy_hit(20, wall.global_position)
		check_eq(wall.hp == wall.max_hp, id == "riot_screen", "or after a blast")
		wall.restore()
		wall.hurt(10)
		check_eq(wall.hp, wall.max_hp - 10, "claws hurt %s" % id)
		await _clear(wall)
	_stop()


func test_suppressor_slows_a_cone() -> void:
	await _start()
	var tower := _build("suppressor")
	var ahead := _enemy(tower.global_position + RIGHT * 46.0)
	var beside := _enemy(tower.global_position + Vector2(70, 26))
	var behind := _enemy(tower.global_position + Vector2.LEFT * 60.0)
	await _frames(150)
	for enemy: Enemy in [ahead, beside]:
		check(enemy._slow_mult < 0.9 and enemy._slow_mult > 0.3, "slowed to %.2f" % enemy._slow_mult)
		check(_hurt(enemy) > 0, "and hurt")
	check(_hurt(behind) == 0, "nobody behind it")
	var turret := _build_beside(tower, "gun_turret")
	check(tower._damage() * 4 / 0.35 < turret._damage() / 0.3 * 1.2, "but it's no better than a Gun Turret at killing")
	await _clear(tower)
	_stop()


func test_ap_cannon_goes_through_a_line() -> void:
	await _start()
	var tower := _build("ap_cannon")
	var line := []
	for x: float in [40.0, 58.0, 76.0]:
		line.append(_enemy(tower.global_position + RIGHT * x))
	await _frames(30)
	var each: int = tower._damage()
	for enemy: Enemy in line:
		check_eq(_hurt(enemy), each, "each is hit once by the one shot")
	await _clear(tower)
	_stop()


func test_ricochet_tower_bounces() -> void:
	await _start()
	var tower := _build("ricochet_tower")
	var crowd := []
	for at: Vector2 in [Vector2(40, 0), Vector2(0, -44), Vector2(-40, 0), Vector2(0, 44)]:
		crowd.append(_enemy(tower.global_position + at))
	await _frames(3)
	tower._cooldown = 99.0
	await _frames(60)
	var hit := 0
	for enemy: Enemy in crowd:
		hit += int(_hurt(enemy) > 0)
	check(hit >= 3, "one shot, %d of them hit" % hit)
	for enemy: Enemy in crowd:
		check(_hurt(enemy) <= tower._damage(), "once each at most (%d)" % _hurt(enemy))
	await _clear(tower)
	_stop()


func test_ballista_pins() -> void:
	await _start()
	var tower := _build("ballista")
	var enemy := _enemy(tower.global_position + RIGHT * 90.0, "enemy", false)
	enemy.set_physics_process(true)
	check(await _until(func() -> bool: return _hurt(enemy) > 0, 200), "hit")
	var at := enemy.global_position
	await _frames(40)
	check(enemy.global_position.distance_to(at) < 6.0, "and stuck to the ground (%.0f px)" % enemy.global_position.distance_to(at))
	await _clear(tower)
	_stop()


func test_laser_tower_heats_up() -> void:
	await _start()
	var tower := _build("laser_tower")
	var enemy := _enemy(tower.global_position + RIGHT * 60.0)
	await _frames(60)
	var early := _hurt(enemy)
	await _frames(240)
	var before := _hurt(enemy)
	await _frames(60)
	check(_hurt(enemy) - before > early * 2, "%d in the first second, %d in the sixth" % [early, _hurt(enemy) - before])
	check_near(tower._heat(), tower.stat("most"), "as hot as it gets")
	var other := _enemy(tower.global_position + Vector2(0, 40))
	enemy.free()
	await _frames(15)
	check(_hurt(other) > 0 and tower._heat() < 1.5, "on somebody else it starts again")
	await _clear(tower)
	_stop()


func test_prism_splits() -> void:
	await _start()
	var tower := _build("prism")
	var first := _enemy(tower.global_position + RIGHT * 40.0)
	var near := [_enemy(tower.global_position + RIGHT * 66.0), _enemy(tower.global_position + Vector2(40, 26))]
	var far := _enemy(tower.global_position + Vector2.LEFT * 60.0)
	await _frames(60)
	check(_hurt(first) > 0, "the nearest")
	for enemy: Enemy in near:
		check_eq(_hurt(enemy), _hurt(first), "and as much to the two beside it")
	check_eq(_hurt(far), 0, "nobody further off")
	await _clear(tower)
	_stop()


func test_missile_rack_hits_six() -> void:
	await _start()
	var tower := _build("missile_rack")
	var crowd := []
	for i in 6:
		crowd.append(_enemy(tower.global_position + Vector2.from_angle(i * TAU / 6.0) * 40.0, "enemy"))
	await _frames(2)
	check_eq(tower._shells.size(), 6, "six rockets")
	check(tower._cooldown > 4.0, "then a long reload")
	await _frames(110)
	for enemy: Enemy in crowd:
		check(_hurt(enemy) > 0, "one for each")
	crowd[0].global_position = tower.global_position + RIGHT * 60.0
	await _clear(tower)
	tower = _build("missile_rack")
	var runner := _enemy(tower.global_position + RIGHT * 150.0, "runner", false)
	check(await _until(func() -> bool: return _hurt(runner) > 0, 120), "they follow someone running")
	await _clear(tower)
	_stop()


func test_flak_gun_bursts() -> void:
	await _start()
	var tower := _build("flak_gun")
	var first := _enemy(tower.global_position + RIGHT * 44.0)
	var behind := _enemy(tower.global_position + RIGHT * 76.0)
	await _frames(3)
	tower._cooldown = 99.0
	await _frames(40)
	check(_hurt(first) >= tower._damage(), "the shell")
	check(_hurt(behind) > 0 and _hurt(behind) < _hurt(first), "and its fragments (%d, %d)" % [_hurt(first), _hurt(behind)])
	check_near(tower.damage_done, float(_hurt(first) + _hurt(behind)), "all counted")
	await _clear(tower)
	_stop()


func test_bulldozer_cannon_pushes() -> void:
	await _start()
	var tower := _build("bulldozer_cannon")
	var line := [_enemy(tower.global_position + RIGHT * 40.0, "splitter", false), _enemy(tower.global_position + RIGHT * 62.0, "splitter", false)]
	for enemy: Enemy in line:
		enemy.apply_slow(0.02, 9.0)
	var from := [line[0].global_position, line[1].global_position]
	await _frames(3)
	tower._cooldown = 99.0
	await _frames(50)
	for i in 2:
		check(_hurt(line[i]) > 0, "it rolls on through them")
		check(line[i].global_position.x - from[i].x > 12.0, "pushing them back (%.0f px)" % (line[i].global_position.x - from[i].x))
	await _clear(tower)
	_stop()


func test_napalm_mortar_leaves_fire() -> void:
	await _start()
	var tower := _build("napalm_mortar")
	var enemy := _enemy(tower.global_position + RIGHT * 84.0)
	await _frames(3)
	tower._cooldown = 99.0
	check(await _until(func() -> bool: return not tower._fires.is_empty(), 120), "it lands")
	check(ModFxCore.is_burning(enemy) or await _until(func() -> bool: return ModFxCore.is_burning(enemy), 10), "sets them alight")
	enemy.free()
	var late := _enemy(tower.global_position + RIGHT * 84.0)
	await _frames(60)
	check(ModFxCore.is_burning(late), "and anyone who walks in after")
	check(await _until(func() -> bool: return tower._fires.is_empty(), 400), "until it burns out")
	await _clear(tower)
	_stop()


func test_drone_hunts_whoever_got_furthest() -> void:
	await _start()
	var perch := _build("drone_perch")
	var up: Vector2 = _game.up_lane(perch.global_position)
	var late := _enemy(perch.global_position + up * 34.0)
	var leak := _enemy(_game.map.nearest_floor(perch.global_position - up * 90.0))
	check(_game.flow_dist(leak.global_position) < _game.flow_dist(late.global_position), "(the second is nearer the crystal)")
	await _frames(120)
	check(_hurt(leak) > 0, "the one who got by")
	check_eq(_hurt(late), 0, "not the one right beside it")
	leak.free()
	late.free()
	await _frames(240)
	check(perch.drone.position.distance_to(perch._home) < 2.0, "and home again")
	var drone: Node = perch.drone
	await _clear(perch)
	check(not is_instance_valid(drone), "sold with its perch")
	_stop()


func test_leech_coil_mends() -> void:
	await _start()
	var coil := _build("leech_coil")
	var wall := _build_beside(coil, "wall")
	_tweak(coil, {"range": coil.global_position.distance_to(wall.global_position) + 5.0})
	wall.hurt(80)
	var hp: int = wall.hp
	await _frames(60)
	check_eq(wall.hp, hp, "with nobody to drain, nothing")
	var enemy := _enemy(coil.global_position + RIGHT * 40.0)
	await _frames(90)
	check(_hurt(enemy) > 0 and wall.hp > hp, "what it takes from them mends the wall (%d)" % (wall.hp - hp))
	check(wall.hp - hp < _hurt(enemy) * 0.5, "a share of it")
	await _clear(coil)
	_stop()


func test_chain_winch_drags_the_toughest() -> void:
	await _start()
	var winch := _build("chain_winch")
	var weak := _enemy(winch.global_position + Vector2(0, 40), "enemy", false, 500)
	weak.apply_slow(0.02, 30.0)
	var tough := _enemy(winch.global_position + RIGHT * 100.0, "brute", false)
	check(await _until(func() -> bool: return _hurt(tough) > 0, 200), "it catches the Brute")
	check(winch.global_position.distance_to(tough.global_position) - tough.half_extent() < 34.0, "right beside it")
	check(tough._slow_mult < 0.1, "stunned")
	check(not winch._may_hold(tough), "and not again at once")
	await _clear(winch)
	_stop()


func test_wrecking_ball() -> void:
	await _start()
	var tower := _build("wrecking_ball")
	var enemy := _enemy(tower.global_position + RIGHT * 44.0, "splitter", false)
	enemy.apply_slow(0.02, 30.0)
	var from := enemy.global_position
	check(await _until(func() -> bool: return _hurt(enemy) > 0, 400), "hit as it comes round")
	check(_hurt(enemy) <= tower._damage(), "once")
	await _frames(20)
	check(enemy.global_position.distance_to(from) > 8.0, "and knocked away")
	var ball: Node = tower._ball
	tower.hurt(9999999)
	check(not ball.visible, "gone with the tower")
	await _clear(tower)
	check(not is_instance_valid(ball), "for good when it's sold")
	_stop()


func test_boulder_chute() -> void:
	await _start()
	var chute := _build("boulder_chute")
	var up: Vector2 = _game.up_lane(chute.global_position)
	var line := [_enemy(chute.global_position + up * 40.0), _enemy(chute.global_position + up * 70.0)]
	var behind := _enemy(chute.global_position - up * 40.0)
	check(await _until(func() -> bool: return _hurt(line[1]) > 0, 200), "it rolls up the lane")
	for enemy: Enemy in line:
		check_eq(_hurt(enemy), chute._damage(), "over each once")
	check_eq(_hurt(behind), 0, "nobody behind")
	check(await _until(func() -> bool: return chute._boulders.is_empty(), 400), "till it crumbles")
	await _clear(chute)
	_stop()


func test_executioner() -> void:
	await _start()
	var tower := _build("executioner")
	var hale := _enemy(tower.global_position + RIGHT * 40.0)
	hale.max_health = 100000
	hale.health = 60000
	await _frames(70)
	check_eq(_hurt(hale, 60000), 0, "not at 60% of their health")
	hale.health = 20000
	await _frames(70)
	check(_is_dead(hale), "at 20% they're done for")
	check_near(tower.damage_done, 20000.0, "and it counts")
	await _clear(tower)
	_stop()


func test_shadow_double() -> void:
	await _start()
	var double := _build("shadow_double")
	var enemy := _enemy(double.global_position + RIGHT * 30.0)
	await _frames(20)
	check_eq(_hurt(enemy), 0, "it stands there")
	_player()._try_melee()
	await _frames(2)
	check_eq(_hurt(enemy), double._swing_damage(), "until its builder swings, wherever they are")
	check_near(double._swing_damage(), _player().melee_damage * 1.5 * double.power, "half as hard again as they do", 0.6)
	check_near(double.damage_done, float(_hurt(enemy)), "and counts it")
	enemy.free()
	_player()._try_melee()
	await _frames(2)
	check(double._figure.get_child_count() <= 2, "with nobody there it saves its breath")
	await _clear(double)
	_player()._try_melee()
	await _frames(2)
	_stop()


func test_mounted_gun() -> void:
	await _start()
	var gun := _build("mounted_gun")
	var enemy := _enemy(gun.global_position + RIGHT * 60.0)
	await _frames(40)
	check_eq(_hurt(enemy), 0, "by itself it does nothing")
	var player := _player()
	_game.builder.open(player, gun.plate)
	player.place_at(gun.plate.global_position + Vector2(0, 30))
	await _frames(3)
	check(player.mount == gun, "on it")
	gun.mounted_aim(player, RIGHT, 0.5)
	for i in 40:
		gun.mounted_aim(player, RIGHT, 1.0 / 60.0)
		await _frames(1)
	check(_hurt(enemy) > 80, "aiming fires it (%d)" % _hurt(enemy))
	check("get off" in str(_game.builder.panel(player)["lines"]), "its panel says how to stop")
	check(not "sell" in str(_game.builder.panel(player)["lines"]), "and sells nothing meanwhile")
	_game.builder.close(player)
	check(player.mount == null and not player.building, "off again")
	_game.builder.open(player, gun.plate)
	await _frames(2)
	_game._start_build_phase(45.0)
	_game.builder.open(player, gun.plate)
	await _frames(3)
	check(player.mount == null, "between waves it's a plate like any other")
	check("sell" in str(_game.builder.panel(player)["lines"]), "with everything on its panel")
	_new_wave()
	_game.builder.open(player, gun.plate)
	await _frames(3)
	check(player.mount == gun, "back on it")
	gun.hurt(9999999)
	await _frames(3)
	check(player.mount == null, "broken, it throws them off")
	await _clear(gun)
	_stop()


func test_claymore() -> void:
	await _start()
	var mine := _build("claymore")
	var way := Vector2.from_angle(mine._way * PI / 2.0)
	check(way.dot(_game.up_lane(mine.global_position)) > 0.6, "it faces up the lane")
	var behind := _enemy(mine.global_position - way * 30.0)
	await _frames(10)
	check_eq(_hurt(behind), 0, "nobody sets it off from behind")
	var ahead := _enemy(mine.global_position + way * 44.0)
	await _frames(3)
	check(_hurt(ahead) >= 100, "ahead of it they do (%d)" % _hurt(ahead))
	check_eq(_hurt(behind), 0, "and it only goes that way")
	var first := _hurt(ahead)
	await _frames(60)
	check_eq(_hurt(ahead), first, "one blast")
	check(await _until(func() -> bool: return _hurt(ahead) > first, 480), "until it has rearmed itself")
	await _clear(mine)
	_stop()


func test_bear_trap_holds_one() -> void:
	await _start()
	var trap := _build("bear_trap")
	var first := _enemy(trap.global_position + Vector2(3, 0), "enemy", false)
	var second := _enemy(trap.global_position + Vector2(-6, 3), "enemy", false, 50000)
	second.apply_slow(0.02, 30.0)
	await _frames(3)
	check(_hurt(first) > 0 and first._slow_mult < 0.1, "the toughest one's caught")
	check_eq(_hurt(second, 50000), 0, "the other isn't")
	second.free()
	await _frames(150)
	check(first.global_position.distance_to(trap.global_position) < 14.0, "and stays there")
	check(await _until(func() -> bool: return first.global_position.distance_to(trap.global_position) > 60.0, 500), "then goes free")
	check_eq(_hurt(first), trap._damage(), "without being caught again on the way off")
	await _clear(trap)
	_stop()


func test_shredder_gets_worse() -> void:
	await _start()
	var trap := _build("shredder")
	var enemy := _enemy(trap.global_position)
	await _frames(30)
	var early := _hurt(enemy)
	await _frames(240)
	var before := _hurt(enemy)
	await _frames(30)
	check(_hurt(enemy) - before > early * 2, "%d at first, %d after a while" % [early, _hurt(enemy) - before])
	await _clear(trap)
	_stop()


func test_arc_fence_takes_two() -> void:
	await _start()
	var post := _build("arc_fence")
	var enemy := _enemy(post.global_position + RIGHT * 40.0)
	await _frames(60)
	check_eq(_hurt(enemy), 0, "one does nothing by itself")
	var other := _build_beside(post, "arc_fence")
	for each: Node in [post, other]:
		_tweak(each, {"range": post.global_position.distance_to(other.global_position) + 5.0})
	enemy.global_position = post.global_position.lerp(other.global_position, 0.5)
	await _frames(60)
	check(_hurt(enemy) > 0 and enemy._slow_mult < 1.0, "between two it hurts and slows")
	check(post.damage_done > 0.0 and other.damage_done > 0.0, "both count what they do")
	var so_far := _hurt(enemy)
	other.hurt(9999999)
	await _frames(40)
	so_far = _hurt(enemy)
	await _frames(60)
	check_eq(_hurt(enemy), so_far, "with one broken the line's gone")
	await _clear(post)
	_stop()


func test_saw_rail_slides() -> void:
	await _start()
	var rail := _build("saw_rail")
	check(absf(rail._along.dot(_game.up_lane(rail.global_position))) < 0.75, "across the lane")
	check(rail._to - rail._from > 40.0, "with room to slide (%.0f px)" % (rail._to - rail._from))
	await _frames(60)
	check_near(rail._at, 0.0, "still with nobody about")
	var ends := [rail.global_position + rail._along * rail._from, rail.global_position + rail._along * rail._to]
	var on := [_enemy(ends[0]), _enemy(ends[1])]
	await _frames(180)
	check(_hurt(on[0]) > 0 and _hurt(on[1]) > 0, "it reaches both ends")
	await _clear(rail)
	_stop()


func test_breaching_charge() -> void:
	await _start()
	var charge := _build("breaching_charge")
	var at: Vector2 = charge.global_position
	var one := _enemy(at, "enemy")
	await _frames(10)
	check_eq(_hurt(one), 0, "it isn't wasted on one Grunt")
	var group := [one, _enemy(at + Vector2(10, 4), "enemy"), _enemy(at + Vector2(-8, 6), "enemy")]
	await _frames(3)
	for enemy: Enemy in group:
		check(_hurt(enemy) >= 200, "three set it off (%d)" % _hurt(enemy))
	check_eq(charge.hand_hold(), 1.5, "then it needs a hand")
	await _frames(60)
	check(_hurt(one) < 400, "one blast")
	for enemy: Enemy in group:
		enemy.free()
	var player := _player()
	player.place_at(at + Vector2(-20, 0))
	await _frames(2)
	_hold_x(true)
	await _frames(60)
	check(not charge._full, "part of a hold isn't enough")
	await _frames(45)
	check(charge._full, "holding {X} rearms it")
	_hold_x(false)
	await _frames(2)
	check(not _game.builder.is_building(player), "without opening its panel")
	var brute := _enemy(at)
	await _frames(3)
	check(_hurt(brute) > 0, "a Brute's worth it alone")
	_game._start_build_phase(45.0)
	check(charge._full, "between waves it's rearmed for free")
	_new_wave()
	await _clear(charge)
	_stop()


func _hold_x(down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = DEVICE
	event.button_index = JOY_BUTTON_X
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_frost_rune() -> void:
	await _start()
	var rune := _build("frost_rune")
	var enemy := _enemy(rune.global_position)
	await _frames(2)
	var first := enemy._slow_mult
	await _frames(20)
	check(first < 1.0 and enemy._slow_mult < first, "slower and slower (%.2f, %.2f)" % [first, enemy._slow_mult])
	check(not enemy.is_frozen(), "not frozen yet")
	await _frames(40)
	check(enemy.is_frozen(), "then frozen")
	check(not rune._may_hold(enemy), "and left alone for a while")
	await _clear(rune)
	_stop()


func test_blink_gate_sends_each_back_once() -> void:
	await _start()
	var gate := _build("blink_gate")
	var enemy := _enemy(gate.global_position, "enemy")
	var before: int = _game.flow_dist(enemy.global_position)
	await _frames(2)
	check(_game.flow_dist(enemy.global_position) > before, "back to the start of the lane (%d, %d)" % [before, _game.flow_dist(enemy.global_position)])
	check(_game.map.is_floor_at(enemy.global_position), "on solid ground")
	enemy.global_position = gate.global_position
	gate._cooldown = 0.0
	await _frames(5)
	check(enemy.global_position.distance_to(gate.global_position) < 5.0, "only once")
	await _clear(gate)
	_stop()


func test_plague_spreads() -> void:
	await _start()
	var pit := _build("plague_pit")
	var host := _enemy(pit.global_position)
	var near := _enemy(pit.global_position + RIGHT * 34.0)
	await _frames(40)
	check(_dot(host, "toxin") != null, "poisoned")
	check(_dot(near, "toxin") == null, "beside it: not yet")
	host.take_damage(9999999)
	await _frames(20)
	check(_dot(near, "toxin") != null, "it jumps when its host dies")
	await _clear(pit)
	_stop()


func test_minefield_grows_back() -> void:
	await _start()
	var field := _build("minefield")
	check_eq(field._up.count(true), 3, "three mines")
	var enemy := _enemy(field.global_position + field._spots[0])
	await _frames(3)
	check(_hurt(enemy) >= 60, "stepped on (%d)" % _hurt(enemy))
	check_eq(field._up.count(true), 2, "one gone")
	enemy.free()
	await _frames(240)
	check_eq(field._up.count(true), 2, "for a while")
	await _frames(70)
	check_eq(field._up.count(true), 3, "then it's back")
	for i in 3:
		field._up[i] = false
	field._cooldown = field.stat("interval")
	await _frames(310)
	check_eq(field._up.count(true), 1, "one at a time")
	_game._start_build_phase(45.0)
	check_eq(field._up.count(true), 3, "all of them for the next wave")
	_new_wave()
	await _clear(field)
	_stop()


func test_furnace_grate() -> void:
	await _start()
	var grate := _build("furnace_grate")
	var enemy := _enemy(grate.global_position)
	await _frames(30)
	check(ModFxCore.is_burning(enemy), "alight")
	check_near(enemy.damage_taken_multiplier, 1.2, "and worse off for it", 0.05)
	await _clear(grate)
	_stop()


func test_smoke_vent_confuses() -> void:
	await _start()
	var vent := _build("smoke_vent")
	var enemy := _enemy(vent.global_position + RIGHT * 20.0, "enemy", false)
	await _frames(20)
	check(_game.targeting.pick(enemy) == null, "it doesn't know where to go")
	var at := enemy.global_position
	await _frames(60)
	check(enemy.global_position.distance_to(at) < 20.0, "and gets nowhere")
	check(await _until(func() -> bool: return _game.targeting.pick(enemy) != null, 300), "until the smoke clears")
	check(not vent._may_hold(enemy), "then it's let go")
	await _clear(vent)
	_stop()


func test_foxhole() -> void:
	await _start()
	var hole := _build("foxhole")
	var player := _player()
	var before: int = player.boosted_attribute("armor")
	await _frames(10)
	check_eq(player.boosted_attribute("armor"), before, "nothing from afar")
	player.place_at(hole.global_position)
	await _frames(12)
	check(player.global_position.distance_to(hole.global_position) < 2.0, "they can stand in it")
	check_near(player.boosted_attribute("armor") - before, 40.0 * clampf(hole.power, 0.75, 1.5), "and are harder to hurt", 1.0)
	player.place_at(Vector2(-300, 200))
	await _frames(30)
	check_eq(player.boosted_attribute("armor"), before, "until they step out")
	await _clear(hole)
	_stop()


func test_what_helps_towers() -> void:
	await _start()
	for id: String in ["rally_banner", "generator", "flare_post"]:
		var post := _build(id)
		var tower := _build_beside(post, "gun_turret")
		var away: float = post.global_position.distance_to(tower.global_position)
		_tweak(post, {"range": away - 5.0})
		await _frames(50)
		check(tower._aids.is_empty(), "%s: too far off" % id)
		var reach: float = tower.stat("range")
		_tweak(post, {"range": away + 5.0})
		await _frames(20)
		if id == "flare_post":
			check(tower.stat("range") > reach * 1.15, "it sees further")
		else:
			check(tower.aided("haste") > 0.1, "%s: it's quicker" % id)
			tower._cooldown = 1.0
			await _frames(30)
			check_near(tower._cooldown, 1.0 - 0.5 * (1.0 + tower.aided("haste")), "by that much", 0.05)
		post.hurt(9999999)
		await _frames(60)
		check(tower._aids.is_empty(), "%s: broken, that's over" % id)
		check_near(tower.stat("range"), reach, "all of it")
		await _clear(post)
		_game.try_sell(_player(), tower)
		await _frames(2)
	_stop()


## Ammo Depot has its own test.
func test_what_helps_players() -> void:
	await _start()
	for case: Array in [["rally_banner", ["fire_rate"]], ["stim_post", ["fire_rate", "speed"]]]:
		var post := _build(case[0])
		var before := {}
		for id: String in case[1]:
			before[id] = _player().boosted_attribute(id)
		_player().place_at(post.global_position + RIGHT * 40.0)
		await _frames(20)
		for id: String in case[1]:
			check(_player().boosted_attribute(id) > before[id], "%s: better %s" % [case[0], id])
		_player().place_at(Vector2(-300, 200))
		await _frames(60)
		for id: String in case[1]:
			check_eq(_player().boosted_attribute(id), before[id], "for as long as they're there")
		await _clear(post)
	_stop()


func test_close_quarters_post() -> void:
	await _start()
	var post := _build("close_quarters_post")
	var player := _player()
	player.place_at(post.global_position + RIGHT * 40.0)
	var before := [player.boosted_attribute("ranged_damage"), player.boosted_attribute("melee_damage")]
	await _frames(20)
	check_eq(player.boosted_attribute("melee_damage"), before[1], "nobody close, nothing")
	_enemy(player.global_position + Vector2(0, 40))
	await _frames(20)
	check(player.boosted_attribute("ranged_damage") > before[0] and player.boosted_attribute("melee_damage") > before[1],
		"someone close: they hit harder")
	await _clear(post)
	_stop()


func test_magnet_post() -> void:
	await _start()
	var post := _build("magnet_post")
	_tweak(post, {"bonus": 0.0})
	var before: int = _player().resources
	_game.drop_extra(post.global_position + RIGHT * 90.0, 1)
	_game.drop_extra(post.global_position + RIGHT * 200.0, 1)
	await _frames(150)
	check_eq(_player().resources, before + 1, "the near one's pulled in for its builder")
	check_eq(get_tree().get_nodes_in_group("pickups").size(), 1, "the far one's left")
	await _clear(post)
	_stop()


func test_recycler() -> void:
	await _start()
	var post := _build("recycler")
	var tower := _build_beside(post, "gun_turret")
	_tweak(post, {"range": 9999.0})
	var player := _player()
	tower.hurt(10)
	var part: int = _game.repair_price(tower)
	tower.hurt(9999999)
	check_eq(part, ceili(30 * 10 / 60.0 / (tower.max_hp / 60.0)), "repairs cost what they cost")
	check_eq(_game.repair_price(tower), ceili(30 * (1.0 - post.cheaper(tower))), "a wreck about half")
	check(post.cheaper(tower) >= 0.4 and post.cheaper(tower) <= 0.6, "(%.2f off)" % post.cheaper(tower))
	var bp: int = _game.bp_of(player)
	var price: int = _game.repair_price(tower)
	check(_game.try_rebuild(player, tower), "rebuilt")
	check_eq(_game.bp_of(player), bp - price, "for that")
	check(_game.refunds(tower).get(player, 0) <= price, "and selling it doesn't pay")
	await _clear(post)
	_stop()


func test_bounty_post() -> void:
	await _start()
	var post := _build("bounty_post")
	var player := _player()
	var bp: int = _game.bp_of(player)
	var kill := func(at: Vector2) -> void:
		post.enemy_fell(at)
	kill.call(post.global_position + RIGHT * 300.0)
	check_eq(_game.bp_of(player), bp, "nothing for one far off")
	for i in 100:
		kill.call(post.global_position + RIGHT * 40.0)
	var limit: float = post.effect(post.stat("limit"))
	check_near(_game.bp_of(player) - bp, limit, "up to its limit", 1.0)
	check_eq(post._frame(), 1, "and it shows that's all")
	_game._start_build_phase(45.0)
	_new_wave()
	bp = _game.bp_of(player)
	kill.call(post.global_position)
	kill.call(post.global_position)
	check(_game.bp_of(player) > bp, "again in the next wave")
	await _clear(post)
	_stop()


func test_shield_generator() -> void:
	await _start()
	var post := _build("shield_generator")
	var shoot := func() -> Node2D:
		var bullet: Node2D = EnemyBullet.new()
		bullet.direction = Vector2.LEFT
		bullet.position = post.global_position + RIGHT * 62.0
		_game.add_child(bullet)
		return bullet
	var bullet: Node2D = shoot.call()
	await _frames(4)
	check(not is_instance_valid(bullet), "a bullet stops at the bubble")
	var grenade: Node2D = load("res://game/enemies/enemy_grenade.gd").new()
	grenade.from = post.global_position + RIGHT * 200.0
	grenade.to = post.global_position + RIGHT * 30.0
	grenade.flight_time = 0.5
	_game.add_child(grenade)
	await _frames(27)
	check(not is_instance_valid(grenade), "so does a grenade")
	var out: Node2D = EnemyBullet.new()
	out.direction = RIGHT
	out.position = post.global_position + RIGHT * 40.0
	_game.add_child(out)
	await _frames(2)
	check(is_instance_valid(out), "one on its way out goes on")
	for i in 12:
		shoot.call()
		await _frames(2)
	check(not post._up(), "too many and it's down")
	bullet = shoot.call()
	await _frames(4)
	check(is_instance_valid(bullet), "for now")
	check(await _until(func() -> bool: return post._up(), 400), "then up again")
	for left in get_tree().get_nodes_in_group("enemy_bullets"):
		left.free()
	await _clear(post)
	_stop()


func test_hex_totem() -> void:
	await _start()
	var totem := _build("hex_totem")
	var weak := _enemy(totem.global_position + Vector2(0, 40), "enemy", true, 500)
	var tough := _enemy(totem.global_position + RIGHT * 60.0, "brute", false)
	var bite := tough.contact_damage
	await _frames(3)
	check(not tough.visible and tough.is_asleep(), "the toughest is a frog")
	check_eq(tough.contact_damage, 0, "that can't hurt anyone")
	check(weak.visible, "one at a time")
	weak.free()
	var frogs := func() -> int:
		return _game.get_children().filter(func(node: Node) -> bool: return node.get_script() == totem.HexFrog).size()
	check_eq(frogs.call(), 1, "(one frog)")
	check(await _until(func() -> bool: return tough.visible, 400), "then itself again")
	check(not tough.is_asleep() and tough.contact_damage == bite, "as it was")
	await _frames(2)
	check_eq(frogs.call(), 0, "(no frog)")
	check(not totem._may_hold(tough), "and free to go")
	tough.free()
	totem._cooldown = 0.0
	tough = _enemy(totem.global_position + RIGHT * 60.0)
	await _frames(3)
	tough.take_damage(9999999)
	await _frames(3)
	check_eq(frogs.call(), 0, "a dead one leaves no frog behind")
	await _clear(totem)
	_stop()


func test_echo_stone_repeats() -> void:
	await _start()
	var stone := _build("echo_stone")
	var tower := _build_beside(stone, "tesla_coil")
	_tweak(stone, {"range": 9999.0})
	_tweak(tower, {"range": 9999.0})
	await _frames(30)
	check_eq(stone._of, tower, "it listens to the nearest tower")
	var enemy := _enemy(stone.global_position + RIGHT * 40.0)
	await _frames(100)
	check(tower.damage_done > 0.0, "(which fires)")
	check(stone.damage_done > 0.0 and stone.damage_done <= tower.damage_done * 0.7,
		"and repeats it more weakly (%d, %d)" % [stone.damage_done, tower.damage_done])
	check_near(stone.damage_done + tower.damage_done, float(_hurt(enemy)), "each counts its own")
	var copy: Node = stone._copy
	_game.try_sell(_player(), tower)
	await _frames(30)
	check(not is_instance_valid(copy) and stone._of == null, "sold, there's nothing to repeat")
	var before: float = stone.damage_done
	await _frames(60)
	check_near(stone.damage_done, before, "so it's quiet")
	await _clear(stone)
	_stop()


func test_healing_station() -> void:
	await _start(2)
	var post := _build("healing_station")
	var hurt := _player(1)
	_player().place_at(post.global_position + RIGHT * 40.0)
	hurt.place_at(post.global_position + Vector2(0, 40))
	hurt.health = hurt.max_health - 3
	await _frames(5)
	check_eq(hurt.health, hurt.max_health - 2, "half a heart for whoever needs it")
	await _frames(120)
	check_eq(hurt.health, hurt.max_health - 2, "and only now and then")
	check(await _until(func() -> bool: return hurt.health == hurt.max_health, 1200), "till they're whole")
	post._cooldown = 0.0
	await _frames(5)
	check_eq(post._cooldown, 0.0, "then it saves it")
	await _clear(post)
	_stop()


func test_revive_beacon() -> void:
	await _start()
	var post := _build("revive_beacon")
	var player := _player()
	player.dummy = false
	player.take_hit(999, player.global_position)
	check(player.is_dead() and _game.state == _game.State.WAVE, "the last one down, but the beacon's up")
	check(await _until(func() -> bool: return not player.is_dead(), 240), "and brings them back")
	check_eq(post._frame(), 1, "once")
	player.take_hit(999, player.global_position)
	check_eq(_game.state, _game.State.GAME_OVER, "the second time it's over")
	_stop()

	await _start()
	post = _build("revive_beacon")
	player = _player()
	player.dummy = false
	player.take_hit(999, player.global_position)
	await _frames(20)
	check_eq(_game.state, _game.State.WAVE, "waiting for it")
	post.hurt(9999999)
	await _frames(3)
	check_eq(_game.state, _game.State.GAME_OVER, "but if it's broken first, that's that")
	_stop()


func test_tracer_post() -> void:
	await _start()
	var post := _build("tracer_post")
	var tower := _build_beside(post, "gun_turret")
	_tweak(post, {"range": 9999.0})
	_tweak(tower, {"range": 9999.0})
	var player := _player()
	player.place_at(post.global_position + RIGHT * 40.0)
	var near := _enemy(_game.map.nearest_floor(tower.global_position + Vector2(0, 30)))
	await _frames(20)
	check_eq(tower._target, near, "by itself the tower takes the nearest")
	var way := RIGHT if _game.map.is_floor_at(player.global_position + RIGHT * 50.0) else Vector2.LEFT
	var picked := _enemy(player.global_position + way * 50.0)
	post.set_physics_process(false)
	for i in 40:
		player.body.rotation = way.angle()
		player.aiming = true
		post._cooldown = 0.0
		post._act(0.0)
		await _frames(1)
	check_eq(post._look, picked, "it sees who they aim at")
	check(tower._target == picked or not tower._in_the_open(picked), "and that's who it shoots")
	post.set_physics_process(true)
	await _frames(60)
	check(tower._target != null, "after that it picks for itself again")
	await _clear(post)
	_stop()


func test_guardian_statue() -> void:
	await _start()
	var statue := _build("guardian_statue")
	var wall := _build_beside(statue, "wall")
	var away: float = statue.global_position.distance_to(wall.global_position)
	_tweak(statue, {"range": away - 5.0})
	wall.hurt(20)
	check_eq(wall.max_hp - wall.hp, 20, "too far off to help")
	wall.restore()
	_tweak(statue, {"range": away + 5.0})
	wall.hurt(20)
	var kept: int = statue.max_hp - statue.hp
	check(kept >= 8 and kept <= 12, "it takes about half (%d of 20)" % kept)
	check_eq(wall.max_hp - wall.hp, 20 - kept, "off the other")
	statue.restore()
	statue.hurt(20)
	check_eq(statue.max_hp - statue.hp, 20, "its own it takes in full")
	statue.hurt(9999999)
	wall.restore()
	wall.hurt(20)
	check_eq(wall.max_hp - wall.hp, 20, "broken, it takes nothing")
	await _clear(statue)
	_stop()


func test_dash_pad() -> void:
	await _start()
	var pad := _build("dash_pad")
	var player := _player()
	var speed: int = player.boosted_attribute("speed")
	player.place_at(pad.global_position)
	await _frames(3)
	check(player.boosted_attribute("speed") > speed, "off they go")
	var swings := []
	player.swing_started.connect(func(swing: Node) -> void: swings.append(swing.damage))
	player._try_melee()
	player._try_melee()
	check(swings[0] > player.melee_damage * 1.4, "the next swing hits harder (%d, not %d)" % [swings[0], player.melee_damage])
	check_eq(swings[1], player.melee_damage, "just that one")
	player.place_at(Vector2(-300, 200))
	await _frames(300)
	check_eq(player.boosted_attribute("speed"), speed, "and it wears off")
	await _clear(pad)
	player._try_melee()
	_stop()


func test_duel_banner() -> void:
	await _start()
	var banner := _build("duel_banner")
	var tough := _enemy(banner.global_position + RIGHT * 50.0)
	var weak := _enemy(banner.global_position + Vector2(0, 40), "enemy", true, 50000)
	await _frames(25)
	check_eq(banner._foe, tough, "it calls out the toughest")
	var player := _player()
	for enemy: Enemy in [tough, weak]:
		Enemy.melee_striker = player
		enemy.take_damage(10, player)
		Enemy.melee_striker = null
	await _frames(2)
	check_eq(_hurt(weak, 50000), 10, "the others take what they take")
	check(_hurt(tough) > 10, "the challenged one more (%d)" % _hurt(tough))
	check_near(banner.damage_done, float(_hurt(tough) - 10), "which counts as the banner's")
	var before := _hurt(tough)
	tough.take_damage(10, player)
	await _frames(2)
	check_eq(_hurt(tough), before + 10, "but not from shots")
	var points: float = _player().damage_total
	tough.health = 5
	Enemy.melee_striker = player
	tough.take_damage(10, player)
	Enemy.melee_striker = null
	await _frames(20)
	check_eq(banner._foe, weak, "that one down, the next")
	check(_player().damage_total >= points, "(and nobody's killed twice)")
	await _clear(banner)
	_stop()


func test_frozen_in_a_pool_they_still_thaw() -> void:
	await _start()
	for id: String in ["tar_pit", "goo_pool"]:
		var pool := _build(id)
		var enemy := _enemy(pool.global_position, "enemy", false)
		enemy.apply_slow(0.0, 1.0)
		await _frames(30)
		check(enemy.is_frozen(), "%s: frozen" % id)
		check(await _until(func() -> bool: return not enemy.is_frozen(), 40), "then not")
		check(await _until(func() -> bool: return enemy._slow_mult < 1.0, 40), "only slowed")
		await _clear(pool)
	_stop()


## However strong they get, or a wave would never end.
func test_everyone_gets_past_in_the_end() -> void:
	await _start()
	_hurry(8)
	for id: String in ["bear_trap", "chain_winch", "hex_totem", "smoke_vent", "frost_rune", "ballista", "suppressor", "blink_gate",
			"wrecking_ball", "bulldozer_cannon"]:
		await _check_lets_go(id, 3600)
	# These keep shoving whoever comes to break them.
	_game.targeting.grudge_chance = 1.0
	for id: String in ["wrecking_ball", "bulldozer_cannon"]:
		await _check_lets_go(id, 12000)
	_hurry(1)
	_stop()


func _check_lets_go(id: String, most: int) -> void:
	var defense := _build(id)
	defense.level = SiegeDefenses.MAX_LEVEL
	defense.power = 2.0
	var enemy: Enemy = _game.spawn_enemy_at(load("res://game/enemies/enemy.tscn"),
		_game.map.nearest_floor(defense.global_position + _game.up_lane(defense.global_position) * 80.0))
	enemy.health = 9999999
	check(await _until(func() -> bool: return enemy.global_position.distance_to(_game.crystal.global_position) < 60.0, most),
		"%s lets a Grunt go%s" % [id, " who came to break it" if _game.targeting.grudge_chance > 0.0 else ""])
	await _clear(defense)
