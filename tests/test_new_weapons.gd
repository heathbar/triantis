extends "res://tests/test_case.gd"
## The Tank's Flamethrower, the Mage (Arcane Staff, Staff, its Class Mods)
## and the Tank's Searing and Bulwark (2026-12-18, reworked 2026-12-28).

const CharacterClasses := preload("res://scripts/character_classes.gd")
const Guns := preload("res://scripts/guns.gd")
const Melee := preload("res://scripts/melee.gd")
const ClassMod := preload("res://scripts/class_mods/class_mod.gd")
const ModShot := preload("res://scripts/class_mods/mod_shot.gd")
const ClassModFx := preload("res://scripts/class_mods/class_mod_fx.gd")
const MeleeSwing := preload("res://scripts/melee_swing.gd")
const PlayerGun := preload("res://scripts/player/player_gun.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")


func test_kits() -> void:
	check_eq(CharacterClasses.starting_gun("tank"), "scrap_flamethrower", "Tank: Flamethrower")
	check_eq(CharacterClasses.starting_gun("mage"), "scrap_arcane_staff", "Mage: Arcane Staff")
	check_eq(CharacterClasses.starting_melee("mage"), "scrap_staff", "Mage: Staff")
	check_eq(CharacterClasses.starting_equipment("mage"), "gravity_well", "Mage: Gravity Well")
	check(not CharacterClasses.CLASSES.has("scout"), "no Scout")
	check_eq(CharacterClasses.get_class_data("scout")["name"], "Mage", "an old Scout lands on the Mage")
	check_eq(CharacterClasses.class_name_of("scout"), "Scout", "old high scores keep the name")
	var cyan := {}
	for c in Global.CHARACTERS:
		if c["name"] == "Cyan":
			cyan = c
	check_eq(cyan.get("class", ""), "mage", "Cyan is the Mage")


func test_staff_is_weaker_than_the_knife_but_reaches_and_pushes_further() -> void:
	var staff := Melee.find("scrap_staff")
	var knife := Melee.find("scrap_knife")
	check(staff["damage"] < knife["damage"], "less damage")
	check(staff["range"] > knife["range"], "more reach")
	check(staff["knockback"] > knife["knockback"], "more push")


func test_flame_cone_keeps_its_width() -> void:
	check_near(float(Guns.find("mythic_flamethrower")["spread"]), 14.0, "Mythic flames spread as wide")
	check(float(Guns.find("mythic_assault_rifle")["spread"]) < 3.0, "other single shots still tighten")


func test_gun_features_go_on_the_shot() -> void:
	var fx := _fx_with_game()
	var flame := ModShot.new()
	fx._gun_features(flame, Guns.shot_features(Guns.find("scrap_flamethrower")))
	check(flame.pierce_left >= 99, "flames go through everything")
	check_near(flame.burn_secs, 2.5, "and burn")
	check_eq(flame.burn_stacks, 10, "up to 10 stacks")
	check_eq(flame.wave_art, "flame", "drawn as flame")
	var orb := ModShot.new()
	fx._gun_features(orb, Guns.shot_features(Guns.find("scrap_arcane_staff")))
	check(orb.pierce_left >= 99, "orbs go through everything")
	check_near(orb.burst_radius, 20.0, "and pop")
	check_eq(orb.wave_art, "arcane_orb", "drawn as an orb")
	check(Guns.shot_features(Guns.find("scrap_pistol")).is_empty(), "a pistol has none")
	flame.free()
	orb.free()
	fx.game.free()
	fx.free()


func test_flames_stack_fire() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var tank := _FakeShooter.new()
	tank.class_id = "tank"
	fx._st[tank] = fx._new_state(tank)
	var enemy := _Target.new()
	fx.game.add_child(enemy)
	var flame := ModShot.new()
	flame.shooter = tank
	flame.damage = 2
	flame.burn_dps = 0.3
	flame.burn_secs = 2.5
	flame.burn_stacks = 10
	for i in 3:
		fx.on_shot_hit(flame, enemy)
	var fire: Node = ClassModFx.burn_of(enemy)
	check(fire != null, "on fire")
	if fire:
		check_eq(fire.stacks, 3, "a stack a hit")
		check_near(fire.dps, 1.8, "0.3 x 2 damage per stack", 0.001)
	flame.free()
	tank.free()
	fx.free()


func test_orb_goes_through_the_line_and_pops() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var a := _Body.new()
	a.position = Vector2(30, 0)
	var b := _Body.new()
	b.position = Vector2(60, 0)
	var side := _Body.new()  # off the orb's path, inside its pop
	side.position = Vector2(120, 16)
	for e in [a, b, side]:
		fx.game.add_child(e)
	await get_tree().physics_frame
	var orb := ModShot.new()
	orb.fx = fx
	orb.direction = Vector2.RIGHT
	orb.speed = 600.0
	orb.lifetime = 0.2
	orb.damage = 10
	fx._gun_features(orb, Guns.shot_features(Guns.find("scrap_arcane_staff")))
	fx.game.add_child(orb)
	for i in 30:
		if not is_instance_valid(orb):
			break
		await get_tree().physics_frame
	check_eq(a.taken, 10, "hits the first enemy once")
	check_eq(b.taken, 10, "goes on through the second")
	check_eq(side.taken, 8, "pops where it stops (0.75 x 10)")
	fx.free()


## An orb flies right through an enemy at x 10 towards a boss body whose
## near face is at x 60 (`barrier`: BossBody.blocks_shots; its centre well
## behind, as the Lighthouse's and the Vault's are), with an enemy beyond it
## at x 160 and one beside its path just short of it. Returns [beyond,
## side, boss hits].
func _orb_at_boss_body(barrier: bool) -> Array:
	var fx := _fx_with_game()
	add_child(fx)
	var boss := _Boss.new()
	fx.game.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	body.box_size = Vector2(88, 40)  # its shape is 0.9 x that: x 60.4 to 139.6
	body.radius = 1.0
	body.contact_damage = 0
	body.blocks_shots = barrier
	body.position = Vector2(100, 0)
	var front := _Body.new()
	front.position = Vector2(10, 0)
	var beyond := _Body.new()
	beyond.position = Vector2(160, 0)
	var side := _Body.new()  # off the orb's path, in reach of a pop at the wall
	side.position = Vector2(50, 14)
	for n in [body, front, beyond, side]:
		fx.game.add_child(n)
	await get_tree().physics_frame
	var orb := ModShot.new()
	orb.fx = fx
	orb.direction = Vector2.RIGHT
	orb.speed = 600.0
	orb.lifetime = 0.3
	orb.damage = 10
	fx._gun_features(orb, Guns.shot_features(Guns.find("scrap_arcane_staff")))
	fx.game.add_child(orb)
	for i in 30:
		if not is_instance_valid(orb):
			break
		await get_tree().physics_frame
	check_eq(front.taken, 10, "goes through the enemy in front")
	var out := [beyond.taken, side.taken, boss.hits]
	fx.game.free()
	fx.free()
	return out


func test_boss_barriers_stop_orbs() -> void:
	var walled: Array = await _orb_at_boss_body(true)
	check_eq(walled[0], 0, "a barrier stops the orb: nothing beyond it is hit")
	check_eq(walled[1], 8, "it pops just short of the barrier (0.75 x 10)")
	check_eq(walled[2], 1, "the boss hears of the hit once (its sparks)")
	var open: Array = await _orb_at_boss_body(false)
	check(open[0] >= 10, "a plain boss body is pierced like any enemy (got %d)" % open[0])
	check_eq(open[1], 8, "and the orb pops where it touches it, too")
	check_eq(open[2], 2, "so the boss takes the hit and the pop")


## A Storm orb flying through the middle of a boss the Lighthouse's size,
## with a barrier body on the same spot (its logs, all sunk).
func test_storm_reaches_a_boss_by_its_edge() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var boss := _Boss.new()
	fx.game.add_child(boss)
	var logs := BossBody.new()
	logs.boss = _Boss.new()
	logs.radius = 1.0
	logs.blocks_shots = true
	logs.position = Vector2(100, 0)
	fx.game.add_child(logs.boss)
	var body := BossBody.new()
	body.boss = boss
	body.radius = 36.0
	body.position = Vector2(100, 0)
	fx.game.add_child(logs)
	fx.game.add_child(body)
	var orb := ModShot.new()
	orb.damage = 10
	orb.storm_share = 0.3
	orb.storm_reach = 40.0
	fx.game.add_child(orb)
	orb.set_physics_process(false)
	orb.global_position = Vector2(20, 0)  # 80 from its centre, 49 from its edge
	orb._zap()
	check_eq(boss.hits, 0, "out of reach of its edge")
	orb.global_position = Vector2(35, 0)  # 65 from its centre, 34 from its edge
	orb._zap()
	check_eq(boss.hits, 1, "zaps it by its edge")
	check_eq(logs.boss.hits, 0, "never the barrier")
	fx.game.free()
	fx.free()


func test_frost_slows_bosses_but_not_through_a_barrier() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var mage := _FakeShooter.new()
	mage.class_id = "mage"
	fx.game.add_child(mage)
	fx._st[mage] = fx._new_state(mage)
	var boss := _Boss.new()
	fx.game.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	fx.game.add_child(body)
	var orb := ModShot.new()
	orb.shooter = mage
	orb.frost_mult = 0.6
	orb.frost_secs = 2.0
	orb.frost_freeze = 1.2
	fx.game.add_child(orb)
	orb.set_physics_process(false)
	body.blocks_shots = true
	fx.on_shot_hit(orb, body)
	check_eq(boss.slows, [], "nothing through a barrier")
	body.blocks_shots = false
	fx.on_shot_hit(orb, body)
	fx.on_shot_hit(orb, body)
	check_eq(boss.slows, [0.6, 0.0], "slowed, then frozen (the boss weakens both)")
	fx.game.free()
	fx.free()


## A long boss (the Crusher) hit on its end: its centre is out of the pop's
## reach, but the pop still lands.
func test_orb_pops_on_the_end_of_a_long_boss() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var boss := _Boss.new()
	fx.game.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	body.box_size = Vector2(200, 20)
	body.radius = 10.0
	body.position = Vector2(200, 0)
	fx.game.add_child(body)
	var orb := ModShot.new()
	orb.damage = 10
	orb.fx = fx
	fx._gun_features(orb, Guns.shot_features(Guns.find("scrap_arcane_staff")))
	fx.game.add_child(orb)
	orb.set_physics_process(false)
	orb.global_position = Vector2(105, 0)
	orb._land(body)
	check_eq(boss.hits, 2, "the hit and the pop")
	fx.game.free()
	fx.free()


func test_cosmetic_orbs_stop_at_barriers_too() -> void:
	var game := _Game.new()
	add_child(game)
	var boss := _Boss.new()
	game.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	body.box_size = Vector2(8, 40)
	body.blocks_shots = true
	body.position = Vector2(60, 0)
	game.add_child(body)
	await get_tree().physics_frame
	var orb := ModShot.new()
	orb.cosmetic = true
	orb.wave_art = "arcane_orb"
	orb.direction = Vector2.RIGHT
	orb.speed = 600.0
	orb.lifetime = 0.2
	orb.size = Vector2(9, 9)
	game.add_child(orb)
	var furthest := 0.0
	var frames := 0
	while is_instance_valid(orb) and frames < 30:
		furthest = maxf(furthest, orb.global_position.x)
		frames += 1
		await get_tree().physics_frame
	check(furthest < 56.0, "a team-mate's copy never passes the barrier (got to %.0f)" % furthest)
	check(frames < 10, "it vanishes there, not at the end of its range")
	check_eq(boss.hits, 0, "a copy hits nothing")
	game.free()


func test_focus_hits_the_first_enemy_harder() -> void:
	var orb := ModShot.new()
	orb.damage = 10
	orb.focus_first = 1.0
	var first := _Target.new()
	var second := _Target.new()
	add_child(first)
	add_child(second)
	orb._land(first)
	orb._land(second)
	check_eq(first.taken, 20, "first hit doubled")
	check_eq(second.taken, 10, "the rest as usual")
	orb.free()


func test_frost_slows_then_freezes() -> void:
	var fx := _fx_with_game()
	var enemy := _Target.new()
	fx.game.add_child(enemy)
	var orb := ModShot.new()
	orb.frost_mult = 0.6
	orb.frost_secs = 2.0
	orb.frost_freeze = 1.2
	fx._frost_hit(enemy, orb)
	check_eq(enemy.slows, [0.6], "slowed first")
	fx._frost_hit(enemy, orb)
	check_eq(enemy.slows, [0.6, 0.0], "frozen when hit again while slowed")
	orb.free()
	fx.game.free()
	fx.free()


## Frost I (2026-12-23): the orb's chill reaches enemies beside its path,
## each once, and leaves frozen ones alone.
func test_frost_chills_beside_the_path() -> void:
	var fx := _fx_with_game()
	var near := _Target.new()
	near.position = Vector2(0, 20)
	var far := _Target.new()
	far.position = Vector2(0, 60)
	var frozen := _Target.new()
	frozen.position = Vector2(0, -10)
	frozen.frozen = true
	for e in [near, far, frozen]:
		fx.game.add_child(e)
	var orb := ModShot.new()
	orb.fx = fx
	orb.frost_aura = 24.0
	orb.frost_mult = 0.7
	orb.frost_secs = 2.0
	fx.game.add_child(orb)
	orb.set_physics_process(false)
	orb._chill_around()
	orb._chill_around()
	check_eq(near.slows, [0.7], "chilled once, beside the path")
	check_eq(far.slows, [], "out of reach")
	check_eq(frozen.slows, [], "a frozen one is left alone (a slow would stretch its freeze)")
	fx.game.free()
	fx.free()


## Frost II: an enemy an orb kills bursts into cold, freezing its neighbours.
func test_frost_kill_bursts_into_cold() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var victim := _Mortal.new()
	victim.health = 5
	var neighbour := _Mortal.new()
	neighbour.position = Vector2(15, 0)
	var bystander := _Mortal.new()
	bystander.position = Vector2(80, 0)
	for e in [victim, neighbour, bystander]:
		fx.game.add_child(e)
	var orb := ModShot.new()
	orb.fx = fx
	orb.damage = 18
	orb.frost_mult = 0.6
	orb.frost_secs = 2.0
	orb.frost_freeze = 1.2
	orb.frost_burst = 20.0
	fx.game.add_child(orb)
	orb.set_physics_process(false)
	orb._land(neighbour)
	check_eq(bystander.slows, [], "a hit that doesn't kill doesn't burst")
	neighbour.slows.clear()
	orb._land(victim)
	check(victim.is_dead(), "the orb killed it")
	check_eq(neighbour.slows, [0.0], "its neighbour is frozen by the burst")
	check_eq(bystander.slows, [], "out of reach")
	fx.game.free()
	fx.free()


## Frost III: an enemy a Frost III Mage froze takes +50% damage, and when it
## dies (to anyone) it shatters: neighbours are frozen, then hit.
func test_frost_iii_frozen_enemies_take_more_and_shatter() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var mage := _FakeTank.new()
	mage.class_id = "mage"
	mage.class_mod_picks = {"frost": 3}
	mage.damage = 10
	fx.game.add_child(mage)
	fx._st[mage] = fx._new_state(mage)
	var frozen := _Mortal.new()
	frozen.health = 4
	var neighbour := _Mortal.new()
	neighbour.health = 100
	neighbour.position = Vector2(20, 0)
	fx.game.add_child(frozen)
	fx.game.add_child(neighbour)
	fx._freeze(frozen, 1.2, mage)
	check_near(frozen.damage_taken_multiplier, 1.5, "+50% damage while frozen")
	frozen.take_damage(4, null)
	fx.on_enemy_died(null, frozen.global_position, frozen)
	await get_tree().process_frame
	check_eq(neighbour.slows, [0.0], "the shatter freezes its neighbour")
	check_eq(neighbour.taken, 15, "then hits it for the Mage's damage, +50% as it's frozen")
	var other := _Mortal.new()
	fx.game.add_child(other)
	fx._freeze(other, 1.2, null)
	check_near(other.damage_taken_multiplier, 1.0, "nobody's freeze: no extra damage")
	fx.game.free()
	fx.free()


## Void II: each enemy an orb kills feeds it (up to 10): a harder, wider
## pop, a bigger orb, slower (to half speed at most).
func test_void_kills_feed_the_orb() -> void:
	var orb := ModShot.new()
	orb.damage = 20
	orb.burst_mult = 0.75
	orb.burst_radius = 20.0
	orb.speed = 170.0
	orb.size = Vector2(9, 9)
	orb.void_feed = 10
	orb.void_feed_pop = 0.1
	orb.void_feed_radius = 2.0
	orb.void_feed_slow = 0.08
	var tough := _Mortal.new()
	tough.health = 999
	add_child(tough)
	orb._land(tough)
	check_eq(orb.fed, 0, "a survivor feeds nothing")
	var weak: Array = []
	for i in 12:
		var m := _Mortal.new()
		m.health = 1
		add_child(m)
		weak.append(m)
		orb._land(m)
	check_eq(orb.fed, 10, "fed up to 10")
	check_eq(orb.pop_damage(), 30, "pop +100%")
	check_near(orb.pop_radius(), 40.0, "pop 20 px wider")
	check_near(orb.speed, 85.0, "slowed, to half speed at most")
	check(orb.size.x > 9.0, "grown")
	for m in weak:
		m.free()
	tough.free()
	orb.free()


## Void III: the vortex collapses at its end, hitting what's in its middle.
func test_void_vortex_collapses() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var mage := _FakeShooter.new()
	fx.game.add_child(mage)
	var caught := _Mortal.new()
	caught.position = Vector2(10, 0)
	var outside := _Mortal.new()
	outside.position = Vector2(60, 0)
	fx.game.add_child(caught)
	fx.game.add_child(outside)
	fx.add_vortex(Vector2.ZERO, 64.0, 0.05, 110.0, 28.0, 25, mage)
	var frames := 0
	while caught.taken == 0 and frames < 30:
		frames += 1
		await get_tree().physics_frame
	check_eq(caught.taken, 25, "the middle is hit as hard as the pop")
	check_eq(outside.taken, 0, "outside the collapse")
	fx.game.free()
	fx.free()


func test_searing_makes_burning_enemies_take_more_from_everything() -> void:
	var fx := _fx_with_game()
	var tank := _FakeShooter.new()
	tank.class_id = "tank"
	tank.class_mod_picks = {"searing": 1}
	fx._st[tank] = fx._new_state(tank)
	var cold := _Takes.new()
	var hot := _Takes.new()
	fx.game.add_child(cold)
	fx.game.add_child(hot)
	fx.poison(hot, 1.0, 3.0, 0.0, null, false, "burn", 0.0, 10)
	check_near(cold.damage_taken_multiplier, 1.0, "not burning: as usual")
	check_near(hot.damage_taken_multiplier, 1.25, "burning: +25% from anyone")
	check(hot.damage_taken_by.has(tank), "the extra is the Tank's")
	tank.class_mod_picks = {"searing": 2}
	fx._refresh_taken(hot)
	check_near(hot.damage_taken_multiplier, 1.5, "Searing II: +50%")
	ClassModFx.burn_of(hot).left = 0.0
	fx._refresh_taken(hot)
	check_near(hot.damage_taken_multiplier, 1.0, "fire out: back to normal")
	check_eq(ClassMod.TREES["tank"]["gun"][0]["stages"][2]["spread"], 64.0, "Searing III blows 64 px")
	fx.game.free()
	tank.free()
	fx.free()


func test_bulwark_gun_hits_once_per_swing_time() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var tank := _ArmouredShooter.new()
	tank.class_id = "tank"
	tank.class_mod_picks = {"bulwark": 1}
	tank.melee_interval = 0.5
	fx._st[tank] = fx._new_state(tank)
	var enemy := _Target.new()
	fx.game.add_child(enemy)
	var shot := ModShot.new()
	shot.shooter = tank
	fx.on_shot_hit(shot, enemy)
	fx.on_shot_hit(shot, enemy)
	check_eq(fx._st[tank].bulwark, 5, "two quick hits: one gain")
	fx._time += 0.5
	fx.on_shot_hit(shot, enemy)
	check_eq(fx._st[tank].bulwark, 10, "a swing time later: another")
	fx._on_melee_hit(enemy, tank, null)
	check_eq(fx._st[tank].bulwark, 15, "melee hits aren't held back")
	shot.free()
	fx.game.free()
	tank.free()
	fx.free()


func test_staff_swing_hides_the_held_staff() -> void:
	var mage := _Holder.new()
	add_child(mage)
	var swing := MeleeSwing.new()
	swing.weapon_type = "staff"
	swing.attacker = mage
	mage.add_child(swing)
	check(not mage.gun_sprite.visible, "held staff hidden mid-swing")
	swing.free()
	check(mage.gun_sprite.visible, "back after the swing")
	var knife := MeleeSwing.new()
	knife.weapon_type = "knife"
	knife.attacker = mage
	mage.add_child(knife)
	check(mage.gun_sprite.visible, "a knife leaves the gun alone")
	knife.free()


func test_flamethrower_sound_loops_then_fades() -> void:
	var gun := PlayerGun.new()
	add_child(gun)
	gun.show_gun("flamethrower")
	gun.play_shot()
	check(gun._sound.playing, "starts")
	gun._process(PlayerGun.LOOP_HOLD * 0.5)
	gun.play_shot()
	gun._process(PlayerGun.LOOP_HOLD * 0.9)
	check(gun._sound.playing, "keeps going while shots come")
	gun._process(PlayerGun.LOOP_HOLD + PlayerGun.LOOP_FADE + 0.05)
	gun._process(PlayerGun.LOOP_FADE + 0.05)
	check(not gun._sound.playing, "stops once they don't")
	gun.show_gun("pistol")
	check(not gun._loop, "a pistol doesn't loop")
	gun.free()


func test_arcane_staff_is_held_upright_and_fires_from_its_top() -> void:
	var gun := PlayerGun.new()
	gun.show_gun("arcane_staff")
	var down_right := Vector2.from_angle(PI / 4.0)
	gun.aim(down_right.angle())
	check_near(gun.rotation, 0.0, "doesn't turn with the aim")
	check(not gun.flip_v and not gun.flip_h, "upright, facing right")
	var height := gun.texture.get_height()
	check_near(gun.position.y + gun.offset.y + height, PlayerGun.UPRIGHT_FOOT, "stands by the feet")
	check(gun.position.x + gun.offset.x > 0.0, "in the front (right) hand")
	var muzzle := gun.muzzle(down_right)
	check(muzzle.y < PlayerGun.SHOULDER.y - 8.0, "the orb leaves the top, not the chest")
	check(muzzle.x > 0.0, "on the right")
	var tip: Vector2 = muzzle - down_right * PlayerGun.UPRIGHT_MUZZLE_OUT
	check_near((muzzle - tip).normalized().dot(down_right), 1.0, "then flies along the aim")
	gun.aim(PI * 0.9)
	check_near(gun.rotation, 0.0, "still upright facing left")
	check(gun.flip_h, "mirrored")
	check(gun.position.x + gun.offset.x + gun.texture.get_width() < 0.0, "in the left hand")
	# The crystal (muzzle less its step along the aim) mirrors across the
	# body for mirrored aims, sits over the middle aiming straight up or
	# down, and slides steadily between.
	var crystal := func(angle: float) -> Vector2:
		gun.aim(angle)
		var d := Vector2.from_angle(angle)
		return gun.muzzle(d) - d * PlayerGun.UPRIGHT_MUZZLE_OUT
	check_near(crystal.call(PI).x, -crystal.call(0.0).x, "out of the crystal, mirrored on the left")
	check_near(crystal.call(PI * 0.75).x, -crystal.call(PI * 0.25).x, "mirrored at a slant too")
	check_near(crystal.call(PI / 2.0).x, 0.0, "centred on the body aiming down")
	check_near(crystal.call(-PI / 2.0).x, 0.0, "and aiming up")
	var last: float = crystal.call(0.0).x
	for i in range(1, 9):
		var x: float = crystal.call(PI * i / 8.0).x
		check(x <= last and last - x <= 3.0, "slides across a little at a time (%d/8)" % i)
		last = x
	gun.show_gun("pistol")
	gun.aim(0.3)
	check_near(gun.rotation, 0.3, "other guns still point along the aim")
	var dir := Vector2.from_angle(0.3)
	check((gun.muzzle(dir) - (PlayerGun.SHOULDER + dir * PlayerGun.MUZZLE_DISTANCE)).length() < 0.001,
		"out of the barrel")
	gun.free()


func test_mage_and_tank_trees() -> void:
	var ids := []
	for slot in ["gun", "melee"]:
		for branch in ClassMod.TREES["mage"][slot]:
			ids.append("%s:%s" % [slot, branch["id"]])
	check_eq(ids, ["gun:storm", "gun:frost", "gun:void", "gun:focus", "melee:repel"], "Mage branches")
	check_eq(ClassMod.TREES["tank"]["gun"][0]["id"], "searing", "Tank's gun branch")
	check(not ClassMod.TREES.has("scout"), "no Scout tree")
	var tank := []
	for slot in ["gun", "melee"]:
		for branch in ClassMod.TREES["tank"][slot]:
			tank.append("%s:%s" % [slot, branch["id"]])
	check_eq(tank, ["gun:searing", "gun:afterburner", "melee:wideswing", "melee:groundpound", "melee:bulwark"],
		"Tank: Afterburner in, Juggernaut out")


func test_afterburner_stretches_heat_and_shortens_lockout() -> void:
	var player: Node = load("res://scenenodethings/player.tscn").instantiate()
	player.class_id = "tank"
	add_child(player)
	player.equip_gun("scrap_flamethrower")
	var gun := Guns.find("scrap_flamethrower")
	var heat := float(gun["overheat"])
	var lockout := float(gun["lockout"])
	check_near(player.overheat_time, heat, "no picks: the gun's own heat")
	player.class_mod_picks = {"afterburner": 1}
	check_near(player.overheat_time, heat * 1.5, "I: fires 50% longer (a pick rebuilds the stats)")
	check_near(player.overheat_lockout, lockout, "I: lockout as it was")
	player.class_mod_picks = {"afterburner": 2}
	check_near(player.overheat_lockout, lockout * 0.6, "II: recovers 40% faster")
	check_near(float(player.gun_stats(gun)["overheat"]), heat * 1.5, "the shop's preview shows it too")
	player.free()


func test_afterburner_vents_when_it_overheats() -> void:
	var fx := _fx_with_game()
	add_child(fx)
	var tank := _FakeTank.new()
	tank.class_id = "tank"
	tank.class_mod_picks = {"afterburner": 3}
	tank.gun = Guns.find("scrap_flamethrower")
	tank.damage = 2
	fx.game.add_child(tank)
	fx._st[tank] = fx._new_state(tank)
	var near := _Target.new()
	near.position = Vector2(40, 30)  # 50 px out: inside 48 + its half width
	var far := _Target.new()
	far.position = Vector2(70, 0)
	fx.game.add_child(near)
	fx.game.add_child(far)
	fx._tick_player(tank, 1.0 / 60.0)
	check_eq(near.taken, 0, "nothing while it's only warm")
	tank.overheated = true
	fx._tick_player(tank, 1.0 / 60.0)
	check_eq(near.taken, 16, "overheating vents: 8 x the gun's damage")
	check_eq(far.taken, 0, "past the ring: untouched")
	var fire: Node = ClassModFx.burn_of(near)
	check(fire != null, "it sets them burning")
	if fire:
		check_eq(int(fire.stacks), 5, "5 stacks at once")
		check_near(float(fire.per_stack), 2 * 0.25, "of the gun's own fire")
	fx._tick_player(tank, 1.0 / 60.0)
	check_eq(near.taken, 16, "once per overheat, not every frame of it")
	tank.overheated = false
	fx._tick_player(tank, 1.0 / 60.0)
	tank.overheated = true
	fx._tick_player(tank, 1.0 / 60.0)
	check_eq(near.taken, 32, "the next overheat vents again")
	tank.class_mod_picks = {"afterburner": 2}
	tank.overheated = false
	fx._tick_player(tank, 1.0 / 60.0)
	tank.overheated = true
	fx._tick_player(tank, 1.0 / 60.0)
	check_eq(near.taken, 32, "no vent before stage III")
	fx.game.free()
	fx.free()


func _fx_with_game() -> Node:
	var fx := ClassModFx.new()
	fx.game = _Game.new()
	add_child(fx.game)
	return fx


class _Game:
	extends Node2D
	var link: Node = null

	func is_wave_running() -> bool:
		return true

	func shot_bounds() -> Rect2:
		return Rect2()


class _FakeShooter:
	extends Node2D
	var class_id := ""
	var class_mod_picks := {}
	var body := Node2D.new()
	var gun := {}
	var damage := 10

	func is_dead() -> bool:
		return false

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			body.free()


class _ArmouredShooter:
	extends _FakeShooter
	var melee_interval := 0.5

	func add_boost(_key: Object, _effects: Dictionary) -> void:
		pass

	func remove_boost(_key: Object) -> void:
		pass


class _Takes:
	extends Node2D
	var damage_taken_multiplier := 1.0
	var damage_taken_by := {}

	func _ready() -> void:
		add_to_group("enemies")

	func take_damage(_amount: int, _source: Node, _knockback := Vector2.ZERO) -> void:
		pass

	func is_dead() -> bool:
		return false


## A Tank for the effects node's per-frame tick: overheats on demand.
class _FakeTank:
	extends _FakeShooter
	var overheated := false

	func _read_aim() -> Vector2:
		return Vector2.RIGHT

	func _read_direction() -> Vector2:
		return Vector2.ZERO

	func melee_busy() -> bool:
		return false


## An enemy that counts damage and slows (no physics body).
class _Target:
	extends Node2D
	var taken := 0
	var slows: Array = []
	var frozen := false

	func _ready() -> void:
		add_to_group("enemies")

	func take_damage(amount: int, _source: Node, _knockback := Vector2.ZERO) -> void:
		taken += amount

	func is_dead() -> bool:
		return false

	func is_frozen() -> bool:
		return frozen

	func apply_slow(mult: float, _secs: float) -> void:
		slows.append(mult)


## A _Target that can die, with Enemy's damage multiplier.
class _Mortal:
	extends _Target
	var health := 100
	var damage_taken_multiplier := 1.0
	var damage_taken_by := {}

	func take_damage(amount: int, _source: Node, _knockback := Vector2.ZERO) -> void:
		if health <= 0:
			return
		amount = maxi(roundi(amount * damage_taken_multiplier), 1)
		taken += amount
		health = maxi(health - amount, 0)

	func is_dead() -> bool:
		return health <= 0

	func damage_to_kill() -> int:
		return 0 if health <= 0 else ceili(health / damage_taken_multiplier)


## Stands in for a boss: counts the hits and slows its bodies pass on.
class _Boss:
	extends Node2D
	var hits := 0
	var slows: Array = []

	func on_body_hit(_body: Node, _amount: int, _source: Node, _at: Vector2, _from_equipment: bool) -> void:
		hits += 1

	func on_body_slow(_body: Node, mult: float, _seconds: float) -> void:
		slows.append(mult)

	func on_body_pull(_body: Node, _pull: Vector2) -> void:
		pass


## An enemy a shot can find (a body on the enemy layer).
class _Body:
	extends StaticBody2D
	var taken := 0

	func _ready() -> void:
		add_to_group("enemies")
		collision_layer = PhysicsLayers.ENEMIES
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 4.0
		shape.shape = circle
		add_child(shape)

	func take_damage(amount: int, _source: Node, _knockback := Vector2.ZERO) -> void:
		taken += amount

	func is_dead() -> bool:
		return false

	func half_extent() -> float:
		return 4.0


## Just a gun_sprite, as Player has.
class _Holder:
	extends Node2D
	var gun_sprite := Sprite2D.new()

	func _ready() -> void:
		add_child(gun_sprite)
