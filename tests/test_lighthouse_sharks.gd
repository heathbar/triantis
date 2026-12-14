extends "res://tests/test_case.gd"
## The Lighthouse's sharks (scripts/bosses/lighthouse_sharks.gd), against a
## stand-in Lighthouse at the origin.

const Sharks := preload("res://scripts/bosses/lighthouse_sharks.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")
const DT := 1.0 / 60.0


## Just what the sharks ask of a Lighthouse.
class FakeTower extends Node2D:
	var elapsed := 0.0
	var is_authority := true
	var squads_game := false
	var venting := false
	var defeated := false
	var body := Node2D.new()
	var players: Array = []
	var _positions := {}
	var map := Rect2(-500, -450, 1000, 900)

	func _init() -> void:
		add_child(body)

	func is_venting() -> bool:
		return venting

	func is_breaking() -> bool:
		return false

	func is_defeated() -> bool:
		return defeated

	func is_enraged() -> bool:
		return false

	func map_rect() -> Rect2:
		return map

	func present_squads() -> Array:
		return [0]

	func squad_map_shared(_squad: int) -> Rect2:
		return map

	func total_players() -> int:
		return players.size()

	func living_players() -> Array:
		return players

	func to_shared_pos(p: Vector2) -> Vector2:
		return p

	func to_local_pos(p: Vector2) -> Vector2:
		return p

	func key_of(p: Node) -> int:
		return players.find(p)

	## One frame, the host's way: players' positions heard, then the sharks.
	func step(sharks: RefCounted) -> void:
		elapsed += DT
		for p: Node2D in players:
			_positions[key_of(p)] = [p.global_position, elapsed, 100.0]
		sharks.tick(DT)


class FakePlayer extends Node2D:
	var hits: Array = []

	func hurt_by(amount: int, _at: Vector2) -> void:
		hits.append(amount)


func _tower(authority := true) -> FakeTower:
	var t := FakeTower.new()
	t.is_authority = authority
	add_child(t)
	return t


func _player(t: FakeTower, at: Vector2) -> FakePlayer:
	var p := FakePlayer.new()
	p.position = at
	t.add_child(p)
	t.players.append(p)
	return p


## Sharks for `t`, then just one, at `at` heading `heading`, ready to go.
func _one_shark(t: FakeTower, at: Vector2, heading := PI) -> RefCounted:
	var sharks: RefCounted = Sharks.new()
	sharks.setup(t)
	sharks.sharks.resize(1)
	var s: RefCounted = sharks.sharks[0]
	s.pos = at
	s.shown = at
	s.heading = heading
	s.ready_at = 0.0
	s.waypoint = at + Vector2.from_angle(heading) * 200.0
	return sharks


func test_always_three() -> void:
	var t := _tower()
	_player(t, Vector2(250, 0))
	var sharks: RefCounted = Sharks.new()
	sharks.setup(t)
	check_eq(sharks.sharks.size(), Sharks.COUNT, "three")
	var ids := {}
	for s in sharks.sharks:
		ids[s.id] = true
		check_eq(s.hp, sharks.max_hp, "at full health")
	check_eq(ids.size(), Sharks.COUNT, "each its own id")


## Steps `t` until shark `s` is in mode `mode` (or `limit` seconds pass).
func _until(t: FakeTower, sharks: RefCounted, s: RefCounted, mode: int, limit := 3.0) -> bool:
	var end := t.elapsed + limit
	while s.mode != mode and t.elapsed < end:
		t.step(sharks)
	return s.mode == mode


func test_only_hit_in_the_air() -> void:
	var t := _tower()
	_player(t, Vector2(250, 0))
	var sharks := _one_shark(t, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	check(_until(t, sharks, s, Sharks.Mode.TELL), "winds up")
	check(s.body == null or s.body.is_dead(), "nothing to hit while it's under")
	check(_until(t, sharks, s, Sharks.Mode.LEAP), "leaps")
	t.step(sharks)
	check(s.body != null and not s.body.is_dead(), "out of the water")
	check(s.body.is_in_group("enemies"), "shots and swings look for it")
	check(s.body.position.y < s.pos.y, "up in the air, where it's drawn")
	BossBody.deal(s.body, 5, null, Vector2.ZERO, s.body.position)
	check_eq(s.hp, sharks.max_hp - 5, "hurt")
	check(t.elapsed - s.hit_at < 0.01, "flashes")
	check(_until(t, sharks, s, Sharks.Mode.DIVE), "dives")
	check(s.body.is_dead() and not s.body.is_in_group("enemies"), "nothing to hit once it's back in")
	check_eq(s.hp, sharks.max_hp - 5, "keeps its wounds")
	s.body.apply_slow(0.0, 2.0)  # (The Freeze Ray: doesn't reach the Lighthouse.)


func test_killed_one_is_replaced() -> void:
	var t := _tower()
	var p := _player(t, Vector2(250, 0))
	var sharks := _one_shark(t, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	check(_until(t, sharks, s, Sharks.Mode.LEAP), "leaps")
	t.step(sharks)
	var where: Vector2 = s.pos
	BossBody.deal(s.body, sharks.max_hp + 50, null, Vector2.ZERO, s.body.position)
	check(s.mode == Sharks.Mode.DEAD, "killed")
	check(s.pos.distance_to(where) < 0.01, "where it was")
	check(s.fell > 0.0 and s.fell < 0.2, "early in its leap")
	check_eq(sharks.sharks.size(), 2, "a fresh one")
	var fresh: RefCounted = sharks.sharks[1]
	check(fresh.mode == Sharks.Mode.SWIM and fresh.hp == sharks.max_hp, "swimming, at full health")
	check(fresh.id != s.id, "a new shark")
	check(fresh.pos.distance_to(p.position) > Sharks.DETECT_RANGE * 1.5, "away from the player")
	for i in roundi(0.3 / DT):
		t.step(sharks)
	check(p.hits.is_empty(), "the dead one doesn't bite")
	check(s.body.is_dead(), "can't be hit again")
	for i in roundi(Sharks.DEATH_TIME / DT):
		t.step(sharks)
	check_eq(sharks.sharks.size(), 1, "it sinks and is gone")
	check(sharks.sharks[0] == fresh, "the fresh one stays")


func test_other_squads_hits_reach_the_host() -> void:
	var host := _tower()
	_player(host, Vector2(250, 0))
	var sharks := _one_shark(host, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	check(_until(host, sharks, s, Sharks.Mode.LEAP), "leaps")
	var joiner := _tower(false)
	var theirs: RefCounted = Sharks.new()
	theirs.setup(joiner)
	joiner.elapsed = host.elapsed
	theirs.apply(sharks.state())
	joiner.step(theirs)
	var copy: RefCounted = theirs.sharks[0]
	check(copy.body != null and not copy.body.is_dead(), "their copy can be hit too")
	BossBody.deal(copy.body, 7, null, Vector2.ZERO, copy.body.position)
	check_eq(copy.hp, sharks.max_hp - 7, "shown hurt straight away")
	check_eq(s.hp, sharks.max_hp, "the host hasn't heard yet")
	theirs.apply(sharks.state())
	check_eq(copy.hp, sharks.max_hp - 7, "not put back up before the host hears")
	var report: Array = theirs.take_hits()
	check_eq(report, [s.id, 7], "sent with the report")
	check(theirs.take_hits().is_empty(), "once")
	sharks.receive_hits(report)
	check_eq(s.hp, sharks.max_hp - 7, "the host takes it off")
	sharks.receive_hits([s.id, sharks.max_hp])
	check(s.mode == Sharks.Mode.DEAD and sharks.sharks.size() == 2, "killed, and a fresh one")
	theirs.apply(sharks.state())
	check_eq(theirs.sharks.size(), 2, "they hear of both")
	check(theirs.sharks[0] == copy and copy.mode == Sharks.Mode.DEAD, "theirs dies too")
	for i in roundi((Sharks.DEATH_TIME + 0.1) / DT):
		host.step(sharks)
		joiner.step(theirs)
	theirs.apply(sharks.state())
	check_eq(theirs.sharks.size(), 1, "and goes when the host's does")
	check_eq(theirs.sharks[0].id, sharks.sharks[0].id, "the fresh one left")


func test_leap_never_goes_into_the_tower_or_off_the_map() -> void:
	var sea := Rect2(-500, -450, 1000, 900)
	check_near(Sharks.leap_reach(Vector2(300, 0), Vector2.LEFT, 50.0, Vector2.ZERO, sea),
		50.0 + Sharks.OVERSHOOT, "past its prey")
	check_near(Sharks.leap_reach(Vector2(100, 0), Vector2.LEFT, 50.0, Vector2.ZERO, sea),
		100.0 - Sharks.TOWER_CLEAR, "stops short of the tower")
	check_near(Sharks.leap_reach(Vector2(480, 0), Vector2.RIGHT, 5.0, Vector2.ZERO, sea),
		20.0, "stops at the edge")
	check_near(Sharks.leap_reach(Vector2(-400, 0), Vector2.LEFT, 500.0, Vector2.ZERO, Rect2(-1000, -9, 2000, 9)),
		Sharks.LEAP_MAX, "no further than LEAP_MAX")


func test_goes_for_a_player_and_bites_once() -> void:
	var t := _tower()
	var p := _player(t, Vector2(250, 0))
	var sharks := _one_shark(t, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	var seen := {}
	for i in roundi(2.3 / DT):
		t.step(sharks)
		seen[s.mode] = true
	check(seen.has(Sharks.Mode.TELL) and seen.has(Sharks.Mode.LEAP) and seen.has(Sharks.Mode.DIVE),
		"winds up, leaps and dives")
	check_eq(p.hits, [Sharks.BITE_DAMAGE], "bitten once, a full heart")
	check(s.mode == Sharks.Mode.SWIM, "then swims on")


func test_a_sidestep_after_the_aim_locks_dodges_it() -> void:
	var t := _tower()
	var p := _player(t, Vector2(250, 0))
	var sharks := _one_shark(t, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	var moved := false
	for i in roundi(2.0 / DT):
		t.step(sharks)
		if not moved and s.mode == Sharks.Mode.TELL \
				and t.elapsed - s.since >= sharks.tell_time() - Sharks.AIM_LOCK + 0.02:
			# A quick step sideways (about 0.25 s of running).
			p.position += Vector2(0, 25)
			moved = true
	check(moved, "it wound up")
	check(p.hits.is_empty(), "missed")


func test_drawn_in_while_it_vents_then_wander_off() -> void:
	var t := _tower()
	var sharks: RefCounted = Sharks.new()
	sharks.setup(t)
	var count: int = sharks.sharks.size()
	check_eq(count, Sharks.COUNT, "three sharks")
	var never_inside := true
	t.venting = true
	for i in roundi(4.5 / DT):
		t.step(sharks)
		for s in sharks.sharks:
			if s.pos.length() < Sharks.KEEP_OUT - 0.5:
				never_inside = false
	var near := 0
	for s in sharks.sharks:
		if s.pos.length() < Sharks.ORBIT_RADIUS + 40.0:
			near += 1
	check_eq(near, count, "all circling it by the end of the vent")
	t.venting = false
	for i in roundi((Sharks.LINGER - 0.5) / DT):
		t.step(sharks)
	check(sharks.is_drawn(), "they hang about a little after")
	for i in roundi(9.0 / DT):
		t.step(sharks)
		for s in sharks.sharks:
			if s.pos.length() < Sharks.KEEP_OUT - 0.5:
				never_inside = false
	check(not sharks.is_drawn(), "then they're not drawn")
	var away := 0
	for s in sharks.sharks:
		if s.pos.length() > Sharks.ORBIT_RADIUS + 60.0:
			away += 1
	check(away > 0, "and wander off")
	check(never_inside, "never inside the ring of logs")
	for s in sharks.sharks:
		check(t.map.grow(-Sharks.SEA_INSET + 0.5).has_point(s.pos), "stays in the sea")


func test_other_squads_see_the_same_leap() -> void:
	var host := _tower()
	_player(host, Vector2(250, 0))
	var sharks := _one_shark(host, Vector2(300, 0))
	var s: RefCounted = sharks.sharks[0]
	while s.mode != Sharks.Mode.LEAP and host.elapsed < 2.0:
		host.step(sharks)
	check(s.mode == Sharks.Mode.LEAP, "leaping")
	var joiner := _tower(false)
	var theirs: RefCounted = Sharks.new()
	theirs.setup(joiner)
	check(theirs.sharks.is_empty(), "a joiner waits for the host")
	joiner.elapsed = host.elapsed
	theirs.apply(sharks.state())
	check_eq(theirs.sharks.size(), 1, "one shark heard of")
	for i in 5:
		host.step(sharks)
		joiner.step(theirs)
	check(theirs.sharks[0].shown.distance_to(s.pos) < 0.01, "in the same place mid-leap")


func test_dive_for_good_when_its_beaten() -> void:
	var t := _tower()
	var sharks := _one_shark(t, Vector2(300, 0))
	t.defeated = true
	for i in roundi((Sharks.DIVE_TIME + 0.2) / DT):
		t.step(sharks)
	check(sharks.sharks[0].mode == Sharks.Mode.GONE, "gone")
