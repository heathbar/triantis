extends Node2D
## The tide: a wall (each act its own: wildfire, breaking wave, toxic ooze,
## digital corruption) that rolls along a Braid lane from left to right
## and is what moves a squad on (scripts/braid/braid_game.gd).
##
## It covers every lane, at the same progress along each (BraidLevel.progress),
## so it follows the lanes round their corners. Each physics frame braid_game.gd moves its front to
## where the segment's clock says (BraidLevel.tide_after: the host's clock in
## a squads game, so it's in the same place for everyone), never past `stop_x`
## (just short of the next checkpoint gate), and calls update(), which:
##   - our players it reaches aren't moved: they lose TIDE_DAMAGE every
##     TIDE_DAMAGE_INTERVAL for as long as they're in it or touching it
##     (only a dummy squad's stand-in, which can't be hurt, is pushed along:
##     scripts/net/dummy_squad.gd),
##   - our enemies and pickups TIDE_SWALLOW_DEPTH inside it are swallowed
##     (no kill, no drops; the pickup is lost, though pickups_swallowed lets
##     a Salvage III Scavenger have it: scripts/class_mods/class_mod_fx.gd).
##
## How it looks is the act's: its look (LOOKS, scripts/braid/tide_looks/)
## draws what it covers and its front, from the act's tide art.

## Our pickups it swallowed this frame (only sent when there were any).
signal pickups_swallowed(count: int)

const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")
const ActTheme := preload("res://scripts/act_theme.gd")

## Players count as this wide when it reaches them (their square is 26 px).
const PLAYER_HALF_WIDTH := 13.0
## A touch shorter than this does no damage.
const FIRST_TOUCH_GRACE := 0.5
## Slack (pixels) round the pieces the tide has reached, where _swallow still
## checks things properly (see _reached_zone).
const ZONE_MARGIN := 32.0

## Each act's look (by ActTheme theme); any other theme gets the plain murk.
const TideLook := preload("res://scripts/braid/tide_looks/tide_look.gd")
const LOOKS := {
	"": preload("res://scripts/braid/tide_looks/fire_look.gd"),
	"ocean": preload("res://scripts/braid/tide_looks/wave_look.gd"),
	"junkyard": preload("res://scripts/braid/tide_looks/ooze_look.gd"),
	"robot": preload("res://scripts/braid/tide_looks/glitch_look.gd"),
}

## Progress of the front (along every lane).
var front := 0.0
## It stops here.
var stop_x := INF
## The lane (scripts/braid/braid_level.gd), for its speed along the way.
var level: Node2D
## Half hearts lost to it per player this segment (for the summary).
var damage_dealt := {}
var _touch_timers := {}
var _time := 0.0
## The act's look, and the theme it's for ("?" = none yet).
var _look: TideLook
var _look_theme := "?"


func _ready() -> void:
	z_index = 50
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # for looks' tiling art


## Puts the front at `x` with the stop at `stop`.
func reset(x: float, stop: float) -> void:
	front = x
	stop_x = stop
	_touch_timers.clear()
	damage_dealt.clear()
	queue_redraw()


func reached_stop() -> bool:
	return front >= stop_x


## Seconds until it reaches the stop.
func time_left() -> float:
	return level.tide_time(front, stop_x) if level else 0.0


## Moves the front to `x` (capped at stop_x) and does what it does to
## `players` (ours) and to our enemies and pickups.
func update(x: float, delta: float, players: Array[Node]) -> void:
	_time += delta
	front = minf(x, stop_x)
	_touch_players(delta, players)
	_swallow()
	queue_redraw()


func _touch_players(delta: float, players: Array[Node]) -> void:
	for player: Node2D in players:
		if player.is_dead():
			_touch_timers.erase(player)
			continue
		var at := _progress(player.global_position)
		if at - PLAYER_HALF_WIDTH >= front:
			_touch_timers.erase(player)
			continue
		if player.get("dummy"):
			# Kept up with the front (it stands still and can't be hurt).
			var min_x := front - BraidTuning.TIDE_PUSH_DEPTH + PLAYER_HALF_WIDTH
			if at < min_x:
				var along: Vector2 = level.dir_at_point(player.global_position) if level else Vector2.RIGHT
				player.move_and_collide(along * (min_x - at))
			continue
		# Seconds to the next hit: the grace first, then every interval.
		var t: float = _touch_timers.get(player, FIRST_TOUCH_GRACE) - delta
		if t <= 0.0:
			_hurt(player, BraidTuning.TIDE_DAMAGE)
			t += BraidTuning.TIDE_DAMAGE_INTERVAL
		_touch_timers[player] = t


func _hurt(player: Node, amount: int) -> void:
	damage_dealt[player] = damage_dealt.get(player, 0) + amount
	var was_up: bool = not player.is_dead()
	player.take_hit(amount, player.global_position)
	if was_up and player.is_dead():
		var tracker := ChallengeTracker.find(self)
		if tracker:
			tracker.tide_down(player)


func _swallow() -> void:
	var line := front - BraidTuning.TIDE_SWALLOW_DEPTH
	var zone := _reached_zone(line)
	if not zone.has_area():
		return  # The line hasn't reached any piece yet.
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if zone.has_point(enemy.global_position) and _progress(enemy.global_position) < line \
				and not enemy.is_queued_for_deletion() \
				and not enemy.get("is_mirror") and not enemy is BossBody:
			enemy.remove_from_group("enemies")
			enemy.queue_free()
	var swallowed := 0
	for pickup: Node2D in get_tree().get_nodes_in_group("pickups"):
		if zone.has_point(pickup.global_position) and _progress(pickup.global_position) < line:
			pickup.remove_from_group("pickups")
			pickup.queue_free()
			swallowed += 1
	if swallowed > 0:
		pickups_swallowed.emit(swallowed)


func _progress(at: Vector2) -> float:
	return level.progress(at) if level else at.x


## Only things in a level piece that progress `line` has reached (in any
## lane) can be behind it: progress along a piece never drops below where it
## starts. The box round those pieces (and ZONE_MARGIN), so _swallow can
## skip everything outside it without working out its progress, the costly
## part for every enemy every frame. Empty if the line hasn't reached any
## piece; everywhere without a level (progress is just x).
func _reached_zone(line: float) -> Rect2:
	if level == null:
		return Rect2(-1e9, -1e9, 2e9, 2e9)
	var zone := Rect2()
	var any := false
	for p: Dictionary in level.pieces:
		var reached := false
		for k in level.lanes:
			if p["s0"][k] < line + ZONE_MARGIN:
				reached = true
				break
		if not reached:
			continue
		var r: Rect2 = p["rect"]
		if p["kind"] == "straight":
			# Progress along it is s0 + how far along `dir` from `origin`:
			# only the part short of the line in some lane can be behind it.
			var reach := -INF
			for k in level.lanes:
				reach = maxf(reach, line - p["s0"][k])
			r = _short_of(r, p["origin"], p["dir"], reach + ZONE_MARGIN)
		zone = zone.merge(r) if any else r
		any = true
	return zone.grow(ZONE_MARGIN) if any else Rect2()


## The part of `r` less than `reach` along `dir` (an axis) from `origin`.
static func _short_of(r: Rect2, origin: Vector2, dir: Vector2, reach: float) -> Rect2:
	if dir.x > 0.5:
		return Rect2(r.position, Vector2(clampf(origin.x + reach - r.position.x, 0.0, r.size.x), r.size.y))
	if dir.x < -0.5:
		var left := clampf(origin.x - reach, r.position.x, r.end.x)
		return Rect2(left, r.position.y, r.end.x - left, r.size.y)
	if dir.y > 0.5:
		return Rect2(r.position, Vector2(r.size.x, clampf(origin.y + reach - r.position.y, 0.0, r.size.y)))
	var top := clampf(origin.y - reach, r.position.y, r.end.y)
	return Rect2(r.position.x, top, r.size.x, r.end.y - top)


func _draw() -> void:
	if level == null:
		return
	_load_look()
	_look.begin(_time, 0.0 if reached_stop() else level.tide_speed_at(front))
	for i in level.pieces.size():
		var p: Dictionary = level.pieces[i]
		var behind := true
		var ahead := true
		for k in level.lanes:
			behind = behind and p["s0"][k] + p["len"][k] <= front
			ahead = ahead and p["s0"][k] >= front
		if ahead:
			continue
		if behind:
			_fill_rect(p["rect"])
			continue
		for k in level.lanes:
			var d: float = front - p["s0"][k]
			if d <= 0.0:
				continue
			if p["kind"] == "straight":
				_draw_straight(p, k, d, i * 16 + k)
			else:
				_draw_corner(p, k, d, i * 16 + k)
	_look.finish()


## Lane `k` of straight piece `p`, `d` of it covered: up to a rolling front.
## Covered right through, it's filled to the piece's end, not to the front:
## in a vertical slice each lane has its own progress, so one lane can be
## far past this piece while another isn't (and point_in carries on straight
## past the end, so the fill would run on through the corner after it).
func _draw_straight(p: Dictionary, k: int, d: float, key: int) -> void:
	var band := BraidTuning.BAND_HEIGHT
	var s0: float = p["s0"][k]
	var length: float = p["len"][k]
	if d >= length:
		_look.fill(PackedVector2Array([level.point_in(p, k, s0, 0.0),
			level.point_in(p, k, s0 + length, 0.0), level.point_in(p, k, s0 + length, band),
			level.point_in(p, k, s0, band)]))
		return
	var edge := PackedVector2Array()
	var steps := _look.edge_steps()
	for i in steps + 1:
		var v := band * i / steps
		var y: float = (k * band + v) if p["dir"] == Vector2.RIGHT else v
		var bulge := _look.bulge(y)
		# (Never behind the piece's start: the polygon would fold over.)
		edge.append(level.point_in(p, k, maxf(s0 + d + bulge - 4.0, s0 + 1.0), v))
	var poly := PackedVector2Array([level.point_in(p, k, s0, 0.0)])
	poly.append_array(edge)
	poly.append(level.point_in(p, k, s0, band))
	_look.fill(poly)
	_look.front(edge, p["dir"], key)


## Lane `k` of corner `p`, `d` of it covered: its arm in, the turning square,
## its arm out, each up to the front.
func _draw_corner(p: Dictionary, k: int, d: float, key: int) -> void:
	var band := BraidTuning.BAND_HEIGHT
	var lo: float = p["c_lo"][k]
	var cell: float = level.CORNER_CELL
	# The arm in: a along [lo, lo + band], b along [0, lo].
	if lo > 0.0:
		var b := minf(d, lo)
		_fill_ab(p, lo, lo + band, 0.0, b)
		if d < lo:
			_front_line(level._ab(p, lo, b), level._ab(p, lo + band, b), p["d_in"], key)
			return
	# The turning square, swept round its inside corner.
	var t := clampf((d - lo) / cell, 0.0, 1.0) * PI / 2.0
	if t > 0.02:
		var hit := Vector2(band, band * tan(t)) if t <= PI / 4.0 else Vector2(band / tan(t), band)
		var poly := PackedVector2Array([level._ab(p, lo, lo), level._ab(p, lo + band, lo)])
		if t > PI / 4.0:
			poly.append(level._ab(p, lo + band, lo + band))
		poly.append(level._ab(p, lo + hit.x, lo + hit.y))
		_look.fill(poly)
		if d < lo + cell:
			# Swept round the turn: heading along its tangent (d_in at the
			# start of the turn, d_out at the end).
			var fwd: Vector2 = p["d_out"] * sin(t) + p["d_in"] * cos(t)
			_front_line(level._ab(p, lo, lo), level._ab(p, lo + hit.x, lo + hit.y), fwd, key + 4)
			return
	# The arm out: b along [lo, lo + band], a from lo back to 0.
	if lo > 0.0:
		var a := maxf(lo - (d - lo - cell), 0.0)
		_fill_ab(p, a, lo, lo, lo + band)
		if a > 0.0:
			_front_line(level._ab(p, a, lo), level._ab(p, a, lo + band), p["d_out"], key + 8)


func _fill_ab(p: Dictionary, a0: float, a1: float, b0: float, b1: float) -> void:
	if a1 - a0 > 0.0 and b1 - b0 > 0.0:
		_fill_rect(level._ab_rect(p, a0, a1, b0, b1))


func _fill_rect(r: Rect2) -> void:
	_look.fill(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y)]))


## A straight front from `from` to `to`, moving `forward` (`key`: which one).
func _front_line(from: Vector2, to: Vector2, forward: Vector2, key: int) -> void:
	_look.front(PackedVector2Array([from, to]), forward, key)


## Picks the act's look (once per act); the plain murk if its art is missing.
func _load_look() -> void:
	if _look and _look_theme == ActTheme.current:
		return
	_look_theme = ActTheme.current
	var script: GDScript = LOOKS.get(_look_theme, TideLook)
	_look = script.new(self)
	if not _look.load_art():
		_look = TideLook.new(self)
