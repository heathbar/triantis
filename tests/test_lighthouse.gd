extends "res://tests/test_case.gd"

const Lighthouse := preload("res://game/bosses/lighthouse.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const Fence := preload("res://game/bosses/lighthouse_fence.gd")
const ModShot := preload("res://game/class_mods/mod_shot.gd")


func _tower() -> Node:
	var lh: Node = Lighthouse.new()
	lh.body = BossBody.new()
	lh.body.boss = lh
	lh.angle = 0.0
	lh.goal = 0.0
	return lh


func _free(lh: Node) -> void:
	lh.body.free()
	lh.free()


func test_whole_front_half_is_shielded() -> void:
	var lh := _tower()
	for deg in [0.0, 45.0, -80.0, 89.0, -89.0]:
		check_eq(lh.side_multiplier(Vector2.from_angle(deg_to_rad(deg)) * 100.0), 0.0,
			"%d deg off its facing does nothing" % deg)
	check_eq(lh.side_multiplier(Vector2.from_angle(deg_to_rad(100.0)) * 100.0), 1.0, "side strip: normal")
	check_eq(lh.side_multiplier(Vector2(-100, 0)), Lighthouse.WEAK_MULT, "straight behind: weak spot")
	_free(lh)


func test_blocked_hit_does_nothing() -> void:
	var lh := _tower()
	lh.body.flash = BossBody.HIT_FLASH
	lh.on_body_hit(lh.body, 50, null, Vector2(60, 5), false)
	check_eq(lh.body.flash, 0.0, "no hit flash")
	check(lh._pending.is_empty(), "no damage queued")
	check(lh._pending_threat.is_empty(), "no threat")
	check_eq(lh._sparks.size(), 1, "a spark where it hit")
	_free(lh)


func test_turns_slower_lit_than_dark() -> void:
	check(Lighthouse.LIT_TURN < 1.0, "lit: slower than base")
	check(Lighthouse.DARK_TURN > 2.0, "dark: much faster")
	var lh := _tower()
	lh.elapsed = Lighthouse.FIRST_CYCLE + 0.1
	check(lh.is_lit(), "warning line counts as lit")
	lh.elapsed = Lighthouse.FIRST_CYCLE + Lighthouse.CHARGE + 0.1
	check(lh.is_lit(), "beam counts as lit")
	lh.elapsed = Lighthouse.FIRST_CYCLE + Lighthouse.CHARGE + Lighthouse.FIRE + 0.1
	check(not lh.is_lit(), "off after the beam")
	_free(lh)


func test_one_beam_before_the_mirror_breaks() -> void:
	var lh := _tower()
	check_eq(lh.beam_dirs().size(), 1, "stage one: one beam")
	_free(lh)


func test_lamp_breaks_loose_at_half_health() -> void:
	var lh := _tower()
	lh.max_hp = 1000
	lh.hp = 1000
	lh.elapsed = 30.0
	lh.angle = 1.0
	lh.apply_damage(0, 499, 0)
	check(lh.stage_two_at < 0.0, "above half: still stage one")
	lh.apply_damage(0, 1, 0)
	check_eq(lh.stage_two_at, 30.0, "half health: the lamp breaks")
	check_eq(lh.beam_angle, 1.0, "the loose beam starts where it faced")
	check(lh.is_breaking() and not lh.is_firing(), "reeling: no beam")
	check_eq(lh.side_multiplier(Vector2.from_angle(1.0) * 100.0), 0.0, "shield still up")
	check_eq(lh.hit_multiplier(lh.body, Vector2.from_angle(1.0) * 100.0), Lighthouse.VENT_MULT,
		"while reeling the front can be hit")
	# Clear of vents.
	lh.elapsed = 30.0 + Lighthouse.BREAK_TIME + 0.2
	check(lh.in_stage_two() and lh.is_firing() and lh.is_lit(), "the beams come on")
	check(not lh.is_charging(), "no stage-one warning line in stage two")
	_free(lh)


func test_broken_mirror_rounds() -> void:
	var lh := _tower()
	lh.stage_two_at = 50.0  # Clear of vents (44 - 48.5, 68 - 72.5).
	lh.beam_angle = 2.0
	var start := 50.0 + Lighthouse.BREAK_TIME - Lighthouse.SPLIT_TELL
	lh.elapsed = start - 0.05
	check(not lh.is_split_warning(), "reeling: no warning yet")
	lh.elapsed = start + 0.05
	check(lh.is_breaking() and lh.is_split_warning(), "warning lines over the end of the break")
	check(not lh.is_firing(), "not burning yet")
	check(Lighthouse.SPLIT_TELL < 0.8 * 0.7, "warning ~35% shorter than before")
	var dirs: Array[Vector2] = lh.beam_dirs()
	check_eq(dirs.size(), Lighthouse.SPLIT_BEAMS, "the broken mirror: three beams")
	for i in dirs.size():
		check_near(absf(angle_difference(dirs[i].angle(), 2.0 + i * TAU / 3.0)), 0.0, "beam %d evenly round" % i)
	lh.elapsed = start + Lighthouse.SPLIT_TELL + 0.05
	check(lh.is_firing() and not lh.is_split_warning(), "then the beams")
	check_near(lh.beam_dir().angle(), 2.0, "where the lines were")
	lh.elapsed = start + Lighthouse.SPLIT_TELL + Lighthouse.SPLIT_ON - 0.05
	check(lh.is_firing(), "on for SPLIT_ON")
	check_near(lh.beam_dir().angle(), 2.0, "without moving")
	lh.elapsed = start + Lighthouse.SPLIT_TELL + Lighthouse.SPLIT_ON + 0.05
	check(not lh.is_firing() and not lh.is_split_warning(), "then dark")
	lh.elapsed = start + Lighthouse.SPLIT_ROUND + 0.05
	check(lh.is_split_warning(), "the next round's warning")
	var turn := absf(angle_difference(2.0, lh.beam_dir().angle()))
	check(turn >= Lighthouse.SPLIT_TURN_MIN - 0.001 and turn <= Lighthouse.SPLIT_TURN_MAX + 0.001,
		"turned to somewhere new")
	var left := 0
	for n in range(1, 41):
		var t := Lighthouse.split_turn(n)
		check(absf(t) >= Lighthouse.SPLIT_TURN_MIN - 0.001 and absf(t) <= Lighthouse.SPLIT_TURN_MAX + 0.001,
			"turn %d in range" % n)
		check_eq(t, Lighthouse.split_turn(n), "turn %d the same again" % n)
		if t < 0.0:
			left += 1
	check(left > 8 and left < 32, "both ways")
	lh.elapsed = start + 7 * Lighthouse.SPLIT_ROUND + 0.1
	var stepped: float = lh.beam_dir().angle()
	lh._split_cache_round = -1
	check_near(lh.beam_dir().angle(), stepped, "same angle from scratch")
	lh.elapsed = 68.0 + 0.1
	check(not lh.is_split_warning() and not lh.is_firing(), "nothing while it vents")
	_free(lh)


func test_stage_two_reaches_other_squads() -> void:
	var host := _tower()
	host.max_hp = 100
	host.hp = 40
	host.stage_two_at = 12.0
	host.beam_angle = -0.5
	var joiner := _tower()
	joiner.apply_boss_state(host.boss_state())
	check_eq(joiner.stage_two_at, 12.0, "stage two start shared")
	check_eq(joiner.beam_angle, -0.5, "beam angle shared")
	_free(host)
	_free(joiner)


func test_logs_rise_in_front_and_sink_behind() -> void:
	var f := Fence.new()
	f.tick(1.0, 0.0, Lighthouse.FRONT_ARC, true)
	check(f.shields(0.0), "logs up straight ahead")
	check(f.shields(deg_to_rad(85.0)) and f.shields(deg_to_rad(-85.0)), "logs up to either side")
	check(not f.shields(deg_to_rad(110.0)) and not f.shields(PI), "logs down behind")
	var front := f.nearest(deg_to_rad(90.0))
	var back := f.nearest(deg_to_rad(-90.0))
	f.tick(Fence.RISE_TIME * 0.5, deg_to_rad(15.0), Lighthouse.FRONT_ARC, true)
	check(f.heights[f.nearest(deg_to_rad(105.0))] > 0.0, "the next log starts rising")
	check(f.heights[back] < 1.0, "the far end's log starts sinking")
	check_eq(f.heights[front], 1.0, "the rest stay up")
	f.tick(1.0, 0.0, Lighthouse.FRONT_ARC, false)
	check(not f.shields(0.0), "all down while venting")


func test_loose_lamp_turns_the_whole_ring() -> void:
	var boss: Node2D = _StageTwo.new()
	add_child(boss)
	boss.body = BossBody.new()
	boss.body.boss = boss
	boss.add_child(boss.body)
	var f := Fence.new()
	boss.fence = f
	f.setup(boss, Vector2.ZERO)
	boss._ground = Node2D.new()
	boss._over = Node2D.new()
	boss.add_child(boss._ground)
	boss.add_child(boss._over)
	boss.angle = 0.0
	boss.goal = PI / 2.0  # A target off to one side, which it should ignore.
	boss.stage_two_at = 50.0
	boss.beam_angle = 0.0
	boss.elapsed = 50.0 + Lighthouse.BREAK_TIME + 0.01
	f.tick(1.0, 0.0, Lighthouse.FRONT_ARC, true)
	var up := range(Fence.LOGS).filter(f.is_up)
	var seconds := 5.0
	for target in [PI / 2.0, -PI / 2.0]:
		var from: float = boss.angle
		boss.goal = target
		for i in roundi(seconds * 60.0):
			boss.elapsed += 1.0 / 60.0
			boss.boss_tick(1.0 / 60.0)
		check_near(angle_difference(from, boss.angle), Lighthouse.REVOLVE_SPEED * seconds,
			"the same way at the same speed, whoever it was after")
		check_eq(range(Fence.LOGS).filter(f.is_up), up, "the same logs stay up")
		check(f.shields(boss.angle) and not f.shields(boss.angle + PI), "and still cover its front only")
	check_near(f.at(0).angle(), boss.angle, "the logs went round with it")
	check(f._shapes[0].position.is_equal_approx(f.at(0)), "and so did what they block")
	check(f.log_hit(Vector2.ZERO, f.at(0) * 1.1) == 0, "shots hit them where they are now")
	boss.free()


## On its own, without the match around it.
class _StageTwo:
	extends "res://game/bosses/lighthouse.gd"

	func _ready() -> void:
		is_authority = false
		set_physics_process(false)
		set_process(false)

	func living_players() -> Array:
		return []


func test_rising_logs_push_players_out() -> void:
	var f := Fence.new()
	var inside_front := Node2D.new()
	var inside_back := Node2D.new()
	var against := Node2D.new()
	for n in [inside_front, inside_back, against]:
		add_child(n)
	inside_front.position = Vector2(60, 0)
	inside_back.position = Vector2(-60, 0)
	against.position = Vector2(Fence.RADIUS + Fence.REACH, 0)
	f.tick(1.0, 0.0, Lighthouse.FRONT_ARC, true)
	var clear := Fence.RADIUS + Fence.REACH + Fence.PLAYER_REACH
	f.push([inside_front, inside_back, against], Vector2.ZERO, 1.0 / 60.0)
	check(inside_front.position.x > 60.0 and inside_front.position.x < clear, "shoved, not teleported")
	for i in 30:
		f.push([inside_front, inside_back, against], Vector2.ZERO, 1.0 / 60.0)
	check_near(inside_front.position.x, clear, "pushed out past the logs")
	check_near(inside_front.position.y, 0.0, "straight out")
	check_near(against.position.x, clear, "can't lean into a log from outside")
	check_eq(inside_back.position, Vector2(-60, 0), "nothing behind it moves")



## A stand-in boss, so the fence's body is in a world.
func test_risen_logs_stop_piercing_orbs() -> void:
	var boss := _CountHits.new()
	add_child(boss)
	var f := Fence.new()
	f.setup(boss, Vector2.ZERO)
	check(f.body.blocks_shots, "the logs are a barrier")
	f.tick(1.0, 0.0, Lighthouse.FRONT_ARC, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orb := ModShot.new()
	orb.direction = Vector2.LEFT
	orb.speed = 170.0
	orb.lifetime = 2.0
	orb.size = Vector2(9, 9)
	orb.damage = 18
	orb.pierce_left = 99
	orb.position = Vector2(140, 0)
	boss.add_child(orb)
	var nearest := 999.0
	var frames := 0
	while is_instance_valid(orb) and frames < 120:
		nearest = minf(nearest, orb.global_position.x)
		frames += 1
		await get_tree().physics_frame
	check(not is_instance_valid(orb), "it's gone well before its range runs out")
	check(nearest > Fence.RADIUS, "it stopped on the outside of the log (got to x %.0f)" % nearest)
	check_eq(boss.hits, 1, "the log took the hit")
	boss.free()


class _CountHits:
	extends Node2D
	var hits := 0

	func on_body_hit(_body: Node, _amount: int, _source: Node, _at: Vector2, _from_equipment: bool) -> void:
		hits += 1


func test_dark_lock_rate_follows_the_target() -> void:
	var hug := Lighthouse.RADIUS + Lighthouse.PLAYER_HALF
	check_near(Lighthouse.lock_rate_for(100.0), Lighthouse.LOCK_PACE * 100.0 / hug,
		"set by how fast they can go round its rocks")
	check(Lighthouse.lock_rate_for(100.0) < 100.0 / hug, "can be outrun round its rocks")
	check(Lighthouse.lock_rate_for(130.0) > Lighthouse.lock_rate_for(100.0), "faster players: faster lock")
	check(Lighthouse.lock_rate_for(100.0) > Lighthouse.TURN_SPEED * Lighthouse.DARK_TURN,
		"faster than the old dark turn")


func test_dark_hunt_keeps_its_way_round() -> void:
	var lh := _tower()
	lh.goal = PI - 0.1
	lh.angle = lh.hunt(0.05)
	check(lh.angle > 0.0, "turns the short way")
	lh.goal = -PI + 0.3
	var before: float = lh.angle
	lh.angle = lh.hunt(0.05)
	check(lh.angle > before, "keeps chasing the same way round")
	lh.angle = 0.0
	lh.goal = -0.4
	lh.angle = lh.hunt(0.05)
	check(lh.angle < 0.0, "within LOCK_CATCH it turns straight at them")
	lh.goal = lh.angle + 0.01
	check_eq(lh.hunt(0.05), lh.goal, "and locks on")
	_free(lh)


func _dark_chase(r: float, speed: float, seconds := 3.3) -> float:
	var lh := _tower()
	var player := PI - 0.05
	var closest := PI
	var dt := 1.0 / 60.0
	var rate := maxf(Lighthouse.TURN_SPEED * Lighthouse.DARK_TURN, Lighthouse.lock_rate_for(100.0))
	for i in roundi(seconds / dt):
		player = wrapf(player + speed / r * dt, -PI, PI)
		lh.goal = player
		lh.angle = lh.hunt(rate * dt)
		closest = minf(closest, absf(angle_difference(lh.angle, player)))
	_free(lh)
	return closest


func test_dark_lock_escaped_by_running_close() -> void:
	var hug := Lighthouse.RADIUS + Lighthouse.PLAYER_HALF
	var dark := Lighthouse.CYCLE - Lighthouse.CHARGE - Lighthouse.FIRE
	check(_dark_chase(hug, 0.0, 2.0) < 0.01, "standing still behind it: caught in 2 s")
	check(_dark_chase(hug, 0.0, 1.0) < Lighthouse.FRONT_ARC, "in front of it within 1 s")
	check(_dark_chase(110.0, 100.0, 2.0) < Lighthouse.FRONT_ARC, "running round outside the logs: caught")
	check(_dark_chase(hug, 100.0, dark) > Lighthouse.FRONT_ARC + deg_to_rad(45.0),
		"flat out round its rocks: well behind its shield all the dark")
	check(_dark_chase(hug, 80.0, dark) > Lighthouse.FRONT_ARC, "80% speed: still behind it")
	check(_dark_chase(hug + 20.0, 100.0, dark) > Lighthouse.FRONT_ARC, "a little further out: only just")
	check(_dark_chase(hug + 30.0, 100.0, dark) < Lighthouse.FRONT_ARC, "further out: caught")


func test_wave_waits_for_it_to_sink() -> void:
	var lh := _tower()
	lh.elapsed = 30.0
	lh.defeat()
	lh.elapsed = 30.0 + Lighthouse.SINK_TIME - 0.1
	check_eq(lh.outcome(), Lighthouse.Outcome.RUNNING, "still sinking")
	lh.elapsed = 30.0 + Lighthouse.SINK_TIME
	check_eq(lh.outcome(), Lighthouse.Outcome.SUCCESS, "gone: the wave's won")
	check_eq(Lighthouse.sink_depth(0.0), 0.0, "not down at all to start")
	check_eq(Lighthouse.sink_depth(Lighthouse.SINK_SHAKE), 0.0, "shudders in place first")
	check_eq(Lighthouse.sink_depth(Lighthouse.SINK_SHAKE + Lighthouse.SINK_FALL), Lighthouse.SINK_DEPTH,
		"all the way down")
	for col in Lighthouse._art_columns():
		if col.x >= 0:
			check(Lighthouse._waterline(col) + 1 - Lighthouse.SINK_DEPTH <= col.x, "column under at the end")
	_free(lh)
