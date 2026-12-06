extends Boss
## The Lighthouse (boss of wave 10): a tower in the middle of the map that
## turns to face whoever has hurt it most lately, and lights them up.
##
## Facing: every player builds up threat by hurting it (fading by half every
## THREAT_HALF_LIFE seconds); it turns, at TURN_SPEED, towards the player with
## the most. Its front is shielded by a ring of mooring logs in the water
## (scripts/bosses/lighthouse_fence.gd): the logs within FRONT_ARC of where it
## faces (its whole front half) stand out of the water, the rest sink, and
## they rise and sink as it turns. Hits from behind a risen log do nothing,
## don't flash it and build no threat; risen logs stop shots and push
## players out of the ring. Its back is the weak spot (within REAR_ARC of
## straight behind: WEAK_MULT); the strips in between take normal damage.
## So whoever it's facing draws its fire, and everyone else gets the back:
## hurting it the most pulls its aim off a squad that's struggling.
##
## Turning: slightly slower than TURN_SPEED while its light is on (the
## warning line and the beam: LIT_TURN), much faster while it's off
## (DARK_TURN). The beam is the window to run round it; between beams it
## snaps back onto its target.
##
## Attacks, on a cycle (CYCLE seconds):
##   - the beam: CHARGE seconds of a thin warning line, then FIRE seconds of
##     a wide beam along its facing (it turns slower while lit, so the
##     target can outrun it). Standing in it costs BEAM_DAMAGE every second.
##   - shells: when the beam stops, SHELLS shells lobbed at the target's
##     area. Each lands SHELL_FLIGHT seconds later, marked on the ground
##     until then, and costs SHELL_DAMAGE to anyone in the blast.
## Every VENT_EVERY seconds it vents for VENT_LENGTH seconds: no turning,
## beam or shells, its logs sink, and it takes VENT_MULT damage from every
## side. That keeps
## a lone player (who can never get behind it) in the fight.
##
## Enraged: faster cycle and turning, more shells, quicker landings, and the
## beam hits harder.
##
## Stage two, "the lamp breaks loose": at STAGE_TWO_AT of its health the
## lamp cracks free. For BREAK_TIME it reels (no attacks or turning, hit
## anywhere for VENT_MULT), then the beam never goes out and stops following
## the shield: it sweeps round the whole room on its own (clockwise first,
## SWEEP_SPEED, faster enraged), flickering for REVERSE_TELL before it
## reverses every REVERSE_EVERY seconds. Its light is always on now, so the
## shield always turns at LIT_TURN, still towards the biggest threat. The
## shell volleys become a trickle: one shell at its target every
## SHELL_TRICKLE seconds. Vents carry on as before (the beam stops for them).
##
## Freeze Ray: slows its turning (at boss strength, Boss.STATUS_STRENGTH).
##
## Art: the user's assets/ocean/boss/lighthouse.png, never turned (only the
## beam and the logs show which way it faces), with its ground centre at
## ART_ANCHOR. It's drawn under the players, and its roof (ROOF) again over
## them, so players behind it go behind the roof. Its touch doesn't hurt
## (it's a building).
##
## Squads game: the host does the targeting. Each squad reports where its
## players are and the threat they built up; the host sends its facing (and
## the angle it's turning towards, so other squads' copies can carry on
## turning between updates). Phases come from the shared wave clock.

## The building and the near rocks (players are kept out of this).
const RADIUS := 36.0
const DEFAULT_HEALTH := 7200
const ENRAGE_AT := 240.0

const FRONT_ARC := deg_to_rad(90.0)
const REAR_ARC := deg_to_rad(60.0)
const ARMOR_MULT := 0.0
const WEAK_MULT := 2.0
const VENT_MULT := 1.5

## Players in front circle it outside the logs (~110 px out), so these are
## slow in degrees: lit (11.2°/s) a 100-speed player running round the ring
## gets behind the logs in ~2.4 s of the 3.7 s the light is on (the slowest
## classes, ~83 speed, in ~3.1 s); dark (70°/s) it's faster than that player
## can run round, so it catches up and the logs push them back out.
const TURN_SPEED := deg_to_rad(14.0)
## Turning speed multipliers while its light is on (warning line and beam)
## and while it's off.
const LIT_TURN := 0.8
const DARK_TURN := 5.0
const ENRAGED_TURN := 1.6
const THREAT_HALF_LIFE := 3.0

## The beam cycle starts this long into the wave.
const FIRST_CYCLE := 2.5
const CYCLE := 7.0
const ENRAGED_CYCLE := 4.8
const CHARGE := 1.1
const FIRE := 2.6
const BEAM_LENGTH := 520.0
const BEAM_HALF_WIDTH := 11.0
const BEAM_DAMAGE := 1
const ENRAGED_BEAM_DAMAGE := 2

const SHELLS := 3
const ENRAGED_SHELLS := 5
const SHELL_SPREAD := 64.0
const SHELL_RADIUS := 30.0
const TargetMarker := preload("res://scripts/target_marker.gd")
const MortarShell := preload("res://scripts/mortar_shell.gd")
const ExplosionArt := preload("res://scripts/explosion_art.gd")
const SHELL_FLIGHT := 1.5
const ENRAGED_SHELL_FLIGHT := 1.15
const SHELL_DAMAGE := 2
## How long a landed shell's blast stays drawn.
const SHELL_LINGER := ExplosionArt.DURATION

## Stage two (see the top).
const STAGE_TWO_AT := 0.5
const BREAK_TIME := 3.0
## The loose beam's sweep: outrunnable by any class circling outside the
## logs (~110 px out a 100-speed player goes round at ~52°/s, the slowest
## classes ~42°/s), but further out it gets harder.
const SWEEP_SPEED := deg_to_rad(18.0)
const ENRAGED_SWEEP := deg_to_rad(27.0)
## A full turn at SWEEP_SPEED (20 s) between reversals, so every sweep
## crosses the whole room (no spot it never reaches).
const REVERSE_EVERY := TAU / SWEEP_SPEED
const REVERSE_TELL := 0.8
const SHELL_TRICKLE := 2.2
const ENRAGED_SHELL_TRICKLE := 1.5

const FIRST_VENT := 20.0
const VENT_EVERY := 24.0
const VENT_LENGTH := 4.5

const Fence := preload("res://scripts/bosses/lighthouse_fence.gd")
const TEXTURE := preload("res://assets/ocean/boss/lighthouse.png")
## The art's pixel at the middle of its footing (the body's position).
const ART_ANCHOR := Vector2(64, 60)
## The part of the art drawn over players: the roof and lantern.
const ROOF := Rect2(32, 14, 64, 62)
## The lantern's glass in the art (dimmed while the light is off), and the
## middle of the glow.
const LAMP_GLASS := Rect2(61, 43, 5, 6)
const LAMP := Vector2(63.5, 45.5)
const FLASH_TINT := Color(1.0, 0.55, 0.5)
const LIGHT := Color(1.0, 0.92, 0.55)
const ActThemeArt := preload("res://scripts/act_theme.gd")
## The lighthouse's shadow on the ground: its own outline in the act's ink,
## down and right (light from the top left; the art never turns), drawn
## twice for a soft edge (as the Fruit Bowl's), at this alpha.
const SHADOW_OFFSET := Vector2(4, 5)
const SHADOW_ALPHA := 0.3

var body: BossBody
## The ring of logs (null until boss_begin).
var fence: Fence
## Drawn under the players (the art, the front row of logs) and over them
## (the roof, the back row of logs, the lamp and effects).
var _ground: Node2D
var _over: Node2D
var hp := 1
var max_hp := 1
## Facing (radians), and the facing it's turning towards.
var angle := PI / 2.0
var goal := PI / 2.0
## When stage two began (the lamp broke), or -1.
var stage_two_at := -1.0
## Stage two: the loose beam's direction (radians).
var beam_angle := 0.0
## Turning speed multiplier from slows (host's), and how long it has left.
var slow_mult := 1.0
var _slow_left := 0.0

## Host: player key -> threat; player key -> [shared position, when heard].
var _threat := {}
var _positions := {}
## Host: the player it's after (key), or -1.
var target := -1
## Host: the cycle number of the last shell volley.
var _last_volley := -1
## Our players' threat since the last report (key -> amount).
var _pending_threat := {}
## Our strongest slow since the last report: [mult, seconds].
var _pending_slow := []


func boss_begin() -> void:
	enrage_at = ENRAGE_AT
	max_hp = scaled_health(base_health(DEFAULT_HEALTH))
	hp = max_hp
	body = add_body(0, shared_centre(), RADIUS, Callable())
	body.contact_damage = 0
	fence = Fence.new()
	fence.setup(self, body.position)
	_ground = _layer(-6, _draw_ground)
	_over = _layer(1, _draw_over)
	# Face the nearest player to start with.
	var players := living_players()
	if not players.is_empty():
		angle = body.global_position.angle_to_point(players[0].global_position)
		goal = angle


## A canvas at absolute z `z` drawn by `painter`.
func _layer(z: int, painter: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.z_as_relative = false
	layer.z_index = z
	layer.draw.connect(painter)
	add_child(layer)
	return layer


# --- Phases (from the wave clock, the same in every squad's copy) ---------------

func is_venting() -> bool:
	return elapsed >= FIRST_VENT and fmod(elapsed - FIRST_VENT, VENT_EVERY) < VENT_LENGTH


func _cycle_length() -> float:
	return ENRAGED_CYCLE if is_enraged() else CYCLE


## Seconds into the current beam cycle, or -1 before the first.
func _cycle_time() -> float:
	if elapsed < FIRST_CYCLE:
		return -1.0
	return fmod(elapsed - FIRST_CYCLE, _cycle_length())


func _cycle_number() -> int:
	return floori((elapsed - FIRST_CYCLE) / _cycle_length())


func is_charging() -> bool:
	if stage_two_at >= 0.0:
		return false
	var t := _cycle_time()
	return t >= 0.0 and t < CHARGE and not is_venting() and not is_defeated()


func is_firing() -> bool:
	if stage_two_at >= 0.0:
		return in_stage_two() and not is_venting() and not is_defeated()
	var t := _cycle_time()
	return t >= CHARGE and t < CHARGE + FIRE and not is_venting() and not is_defeated()


## The lamp has just broken: it's reeling (stage two starts after).
func is_breaking() -> bool:
	return stage_two_at >= 0.0 and elapsed < stage_two_at + BREAK_TIME and not is_defeated()


## The lamp is loose and sweeping (after the break).
func in_stage_two() -> bool:
	return stage_two_at >= 0.0 and elapsed >= stage_two_at + BREAK_TIME


## Seconds into stage two's sweep (0 before it).
func _sweep_time() -> float:
	return maxf(elapsed - stage_two_at - BREAK_TIME, 0.0) if stage_two_at >= 0.0 else 0.0


## Stage two: +1 sweeping clockwise (the way it starts), -1 back.
func sweep_direction() -> float:
	return 1.0 if floori(_sweep_time() / REVERSE_EVERY) % 2 == 0 else -1.0


## Stage two: it's about to reverse (the beam flickers).
func is_reversing_soon() -> bool:
	return in_stage_two() and fmod(_sweep_time(), REVERSE_EVERY) >= REVERSE_EVERY - REVERSE_TELL


## Where the beam points: the facing, or the loose lamp's own angle.
func beam_dir() -> Vector2:
	return Vector2.from_angle(beam_angle) if stage_two_at >= 0.0 else facing()


## Its light is on: the warning line or the beam.
func is_lit() -> bool:
	return is_charging() or is_firing()


func facing() -> Vector2:
	return Vector2.from_angle(angle)


# --- Every frame --------------------------------------------------------------------

func boss_tick(delta: float) -> void:
	_slow_left = maxf(_slow_left - delta, 0.0)
	if _slow_left <= 0.0:
		slow_mult = 1.0
	if is_authority:
		_host_think(delta)
	if not is_venting() and not is_defeated() and not is_breaking():
		var speed := TURN_SPEED * slow_mult * (ENRAGED_TURN if is_enraged() else 1.0)
		speed *= LIT_TURN if is_lit() else DARK_TURN
		angle = rotate_toward(angle, goal, speed * delta)
	if is_firing() and in_stage_two():
		var sweep := ENRAGED_SWEEP if is_enraged() else SWEEP_SPEED
		beam_angle = wrapf(beam_angle + sweep_direction() * sweep * delta, -PI, PI)
	if is_firing():
		var damage := ENRAGED_BEAM_DAMAGE if is_enraged() else BEAM_DAMAGE
		hurt_players(_in_beam, damage)
	if fence:
		fence.tick(delta, angle, FRONT_ARC, not (is_venting() or is_breaking() or is_defeated()))
		if is_defeated():
			if not fence.body.dormant:
				fence.body.dormant = true
		else:
			fence.push(living_players(), body.global_position, delta)
		_ground.queue_redraw()
		_over.queue_redraw()


func _in_beam(pos: Vector2) -> bool:
	var to := pos - body.global_position
	var dir := beam_dir()
	var along := to.dot(dir)
	return along > 0.0 and along < BEAM_LENGTH \
		and absf(to.cross(dir)) < BEAM_HALF_WIDTH + PLAYER_HALF


## Host: who to face, and when to lob shells.
func _host_think(delta: float) -> void:
	var fade := pow(0.5, delta / THREAT_HALF_LIFE)
	for key in _threat.keys():
		_threat[key] *= fade
		if _threat[key] < 0.5:
			_threat.erase(key)
	# Our own players, straight from the scene.
	for player in living_players():
		_positions[key_of(player)] = [to_shared_pos(player.global_position), elapsed]
	for key in _positions.keys():
		if elapsed - float(_positions[key][1]) > POSITION_STALE:
			_positions.erase(key)

	target = _pick_target()
	if target >= 0:
		goal = body.global_position.angle_to_point(to_local_pos(_positions[target][0]))

	if is_venting() or is_defeated() or is_breaking():
		return
	if in_stage_two():
		var every := ENRAGED_SHELL_TRICKLE if is_enraged() else SHELL_TRICKLE
		var n := floori(_sweep_time() / every)
		if n != _last_volley:
			_last_volley = n
			_lob_shells(1)
		return
	var t := _cycle_time()
	if t >= CHARGE + FIRE and _cycle_number() != _last_volley:
		_last_volley = _cycle_number()
		_lob_shells()


## The player with the most threat, or (nobody has any) the nearest.
func _pick_target() -> int:
	var best := -1
	var best_threat := 0.0
	for key in _threat:
		if _positions.has(key) and _threat[key] > best_threat:
			best_threat = _threat[key]
			best = key
	if best >= 0:
		return best
	var centre := to_shared_pos(body.global_position)
	var best_dist := INF
	for key in _positions:
		var d := centre.distance_squared_to(_positions[key][0])
		if d < best_dist:
			best_dist = d
			best = key
	return best


func _lob_shells(count := -1) -> void:
	var at := body.global_position + facing() * 180.0
	if target >= 0 and _positions.has(target):
		at = to_local_pos(_positions[target][0])
	var flight := ENRAGED_SHELL_FLIGHT if is_enraged() else SHELL_FLIGHT
	if count < 0:
		count = ENRAGED_SHELLS if is_enraged() else SHELLS
	for i in count:
		var spot := at
		if i > 0:
			spot += Vector2.from_angle(randf() * TAU) * randf_range(0.35, 1.0) * SHELL_SPREAD
		var land := elapsed + flight + i * 0.12
		emit_hazard("shell", spot, land + SHELL_LINGER, {"land": land})


# --- Hits ---------------------------------------------------------------------------

## Hits whose position is this close to its centre say nothing about which
## side they came from (chain zaps, caltrops): the source's position is used.
const SIDELESS := 6.0
## How long a blocked hit's sparks show.
const SPARK_TIME := 0.18
## Recent blocked hits (local, for the sparks): [world position, when].
var _sparks: Array = []


func on_body_hit(b: Node, amount: int, source: Node, at: Vector2, from_equipment: bool) -> void:
	if fence and b == fence.body:
		# A log: never does anything (sparks if it really hit one).
		if fence.log_hit(b.global_position, at) >= 0:
			_spark(at)
		return
	if at.distance_to(b.global_position) < SIDELESS and is_instance_valid(source) \
			and source is Node2D and (source as Node2D).global_position.distance_to(b.global_position) >= SIDELESS:
		at = (source as Node2D).global_position
	if hit_multiplier(b, at) <= 0.0:
		# The shield: no damage, no flash, no threat; a spark on the logs.
		b.flash = 0.0
		_spark(b.global_position + b.global_position.direction_to(at) * Fence.RADIUS)
		return
	super(b, amount, source, at, from_equipment)


func _spark(at: Vector2) -> void:
	_sparks.append([at, elapsed])
	if _sparks.size() > 12:
		_sparks.pop_front()


func hit_multiplier(_body: Node, at: Vector2) -> float:
	if is_venting() or is_breaking():
		return VENT_MULT
	return side_multiplier(at)


## What a hit from `at` is worth given where it faces (not counting vents):
## nothing from behind a risen log (or, with no logs, within FRONT_ARC).
func side_multiplier(at: Vector2) -> float:
	var from := body.global_position.angle_to_point(at)
	var off := absf(wrapf(from - angle, -PI, PI))
	var shielded := fence.shields(from) if fence else off <= FRONT_ARC
	if shielded:
		return ARMOR_MULT
	if off >= PI - REAR_ARC:
		return WEAK_MULT
	return 1.0


func record_hit(_body: Node, damage: float, player: Node) -> void:
	var key := key_of(player)
	_pending_threat[key] = _pending_threat.get(key, 0.0) + damage


func on_body_slow(_body: Node, mult: float, seconds: float) -> void:
	var m := boss_slow(mult)
	if _pending_slow.is_empty() or m < float(_pending_slow[0]):
		_pending_slow = [m, seconds]


func boss_report() -> Dictionary:
	var data := {}
	if not _pending_threat.is_empty():
		data["threat"] = _pending_threat
		_pending_threat = {}
	if not _pending_slow.is_empty():
		data["slow"] = _pending_slow
		_pending_slow = []
	if squads_game:
		var pos := {}
		for player in living_players():
			pos[key_of(player)] = to_shared_pos(player.global_position)
		data["pos"] = pos
	return data


func apply_damage(_part: int, amount: int, _squad: int) -> void:
	hp = maxi(hp - amount, 0)
	if hp == 0:
		defeat()
	elif stage_two_at < 0.0 and hp <= max_hp * STAGE_TWO_AT:
		_break_lamp()


## Host: the lamp breaks loose (stage two). The beam starts where it faced.
func _break_lamp() -> void:
	stage_two_at = elapsed
	beam_angle = angle
	_last_volley = -1


func boss_receive(_squad: int, data: Dictionary) -> void:
	for key in data.get("threat", {}):
		_threat[int(key)] = _threat.get(int(key), 0.0) + float(data["threat"][key])
	for key in data.get("pos", {}):
		_positions[int(key)] = [data["pos"][key], elapsed]
	var slow: Array = data.get("slow", [])
	if slow.size() == 2 and float(slow[0]) <= slow_mult:
		slow_mult = float(slow[0])
		_slow_left = maxf(_slow_left, float(slow[1]))


func boss_state() -> Dictionary:
	var state := {"hp": hp, "max": max_hp, "angle": angle, "goal": goal, "slow": slow_mult}
	if stage_two_at >= 0.0:
		state["s2"] = stage_two_at
		state["beam"] = beam_angle
	return state


func apply_boss_state(state: Dictionary) -> void:
	hp = int(state.get("hp", hp))
	max_hp = int(state.get("max", max_hp))
	angle = float(state.get("angle", angle))
	goal = float(state.get("goal", goal))
	slow_mult = float(state.get("slow", 1.0))
	if state.has("s2"):
		stage_two_at = float(state["s2"])
		beam_angle = float(state.get("beam", beam_angle))
	_slow_left = 0.3 if slow_mult < 1.0 else 0.0


# --- Hazards ------------------------------------------------------------------------

func hazard_tick(h: Dictionary, _delta: float) -> void:
	if h["kind"] == "shell" and not h.get("landed", false) and elapsed >= float(h["land"]):
		h["landed"] = true
		var at: Vector2 = h["pos"]
		if ExplosionArt.is_small(SHELL_RADIUS):
			ExplosionArt.play_small_sound()
		hurt_players(func(p: Vector2) -> bool:
			return p.distance_to(at) <= SHELL_RADIUS + PLAYER_HALF, SHELL_DAMAGE)


func draw_hazard(h: Dictionary) -> void:
	if h["kind"] != "shell":
		return
	var at: Vector2 = h["pos"]
	var land := float(h["land"])
	if elapsed < land:
		var k := clampf((elapsed - float(h["born"])) / maxf(land - float(h["born"]), 0.01), 0.0, 1.0)
		draw_circle(at, SHELL_RADIUS, Color(1.0, 0.3, 0.15, 0.12))
		draw_circle(at, SHELL_RADIUS * k, Color(1.0, 0.35, 0.15, 0.3))
		TargetMarker.draw(self, at, SHELL_RADIUS)
		# The shell itself, dropping in.
		MortarShell.draw(self, at, land - elapsed, land - float(h["born"]))
	else:
		ExplosionArt.draw(self, at, elapsed - land, SHELL_RADIUS)


func _draw() -> void:
	super._draw()
	if body == null or is_defeated():
		return
	var from := body.global_position
	var dir := beam_dir()
	var side := dir.orthogonal()
	if is_charging():
		var flicker := 0.35 + 0.35 * sin(elapsed * 40.0)
		draw_line(from + dir * RADIUS, from + dir * BEAM_LENGTH, Color(1.0, 0.3, 0.2, flicker), 1.0)
	elif is_firing():
		var w := BEAM_HALF_WIDTH * (1.0 + 0.08 * sin(elapsed * 30.0))
		var a := 1.0
		if is_reversing_soon():
			# About to swing back: the loose lamp sputters.
			a = 0.35 + 0.65 * absf(sin(elapsed * 22.0))
		var pts := PackedVector2Array([
			from + dir * RADIUS * 0.6 + side * w * 0.6, from + dir * BEAM_LENGTH + side * w * 1.6,
			from + dir * BEAM_LENGTH - side * w * 1.6, from + dir * RADIUS * 0.6 - side * w * 0.6])
		draw_colored_polygon(pts, Color(LIGHT, 0.35 * a))
		draw_line(from + dir * RADIUS * 0.6, from + dir * BEAM_LENGTH, Color(1, 1, 0.9, 0.85 * a), w * 0.6)


# --- HUD ----------------------------------------------------------------------------

func bar_segments() -> Array:
	return [{"label": info["name"], "frac": float(hp) / maxf(max_hp, 1.0),
		"color": info["color"], "dim": false}]


func bar_note() -> String:
	if is_defeated():
		return ""
	if is_breaking():
		return "THE LAMP BROKE LOOSE! Hit it anywhere!"
	if is_venting():
		return "VENTING: hit it anywhere!"
	return super.bar_note()


# --- Drawing ------------------------------------------------------------------------

## Top-left of the art (the layers sit at the origin, like the boss).
func _art_corner() -> Vector2:
	return (body.global_position - ART_ANCHOR).round()


## How far through dying it is, 0..1 (0 alive).
func _death_k() -> float:
	return clampf((elapsed - defeated_at) / DEATH_TIME, 0.0, 1.0) if is_defeated() else 0.0


func _tint() -> Color:
	var tint := FLASH_TINT if body.flash > 0.0 else Color.WHITE
	tint.a = 1.0 - _death_k()
	return tint


## Under the players: the whole lighthouse, then the front row of logs.
func _draw_ground() -> void:
	if body == null:
		return
	var corner := _art_corner()
	paint_shadow(_ground, corner, 1.0 - _death_k())
	_ground.draw_texture(TEXTURE, corner, _tint())
	fence.draw(_ground, body.global_position, false)


## Over the players: the back row of logs, the roof again, the lamp, steam,
## the lamp breaking, sparks off the logs, and its death.
func _draw_over() -> void:
	if body == null:
		return
	var c := _over
	var corner := _art_corner()
	fence.draw(c, body.global_position, true)
	c.draw_texture_rect_region(TEXTURE, Rect2(corner + ROOF.position, ROOF.size), ROOF, _tint())
	if is_defeated():
		c.draw_set_transform(corner + LAMP)
		paint_death(c, RADIUS, elapsed - defeated_at, info["color"])
		c.draw_set_transform(Vector2.ZERO)
		return
	paint_lamp(c, corner, elapsed, is_lit(), stage_two_at >= 0.0)
	if is_venting() or is_breaking():
		_paint_steam(c, corner + LAMP + Vector2(0, 8), elapsed)
	if is_breaking():
		_paint_break(c, corner + LAMP, elapsed - stage_two_at)
	_paint_sparks(c)


## The lighthouse's shadow, for its art drawn with its top-left at `corner`
## (`fade`: 1 = full strength, less while it dies). Only in a photo-real act
## (ActTheme.PHOTO_THEMES), whose art has no shadow of its own.
static func paint_shadow(c: CanvasItem, corner: Vector2, fade := 1.0) -> void:
	if not ActThemeArt.photo_real():
		return
	var shade := Color(ActThemeArt.shadow_ink(), SHADOW_ALPHA * fade)
	c.draw_texture(TEXTURE, corner + SHADOW_OFFSET * 0.6, shade)
	c.draw_texture(TEXTURE, corner + SHADOW_OFFSET * 1.2, Color(shade, shade.a * 0.6))


## The lantern: glowing while lit, dimmed while not; cracked once the lamp
## has broken loose.
static func paint_lamp(c: CanvasItem, corner: Vector2, age: float, lit: bool, loose: bool) -> void:
	var at := corner + LAMP
	if lit:
		var pulse := 1.0 + 0.15 * sin(age * 9.0)
		c.draw_circle(at, 9.0 * pulse, Color(LIGHT, 0.18))
		c.draw_circle(at, 4.5 * pulse, Color(1.0, 1.0, 0.85, 0.35))
	else:
		c.draw_rect(Rect2(corner + LAMP_GLASS.position, LAMP_GLASS.size), ActThemeArt.grade(Color(0.08, 0.08, 0.16, 0.6)))
	if loose:
		var crack := ActThemeArt.grade(Color(0.95, 0.97, 1.0, 0.8))
		c.draw_line(at + Vector2(-2, -3), at + Vector2(0, 0), crack, 1.0)
		c.draw_line(at + Vector2(0, 0), at + Vector2(2, 2), crack, 1.0)
		c.draw_line(at + Vector2(0, 0), at + Vector2(-2, 2), crack, 1.0)


## Steam puffing out all round the roof.
static func _paint_steam(c: CanvasItem, at: Vector2, age: float) -> void:
	for i in 8:
		var a := i * TAU / 8.0 + age * 0.6
		var k := fmod(age * 1.5 + i * 0.37, 1.0)
		c.draw_circle(at + Vector2.from_angle(a) * 34.0 * (1.0 + 0.6 * k), 6.0 + 6.0 * k,
			ActThemeArt.grade(Color(0.9, 0.9, 0.95, 0.45 * (1.0 - k))))


## The lamp breaking: a white flash, then glass flying out and settling.
func _paint_break(c: CanvasItem, at: Vector2, t: float) -> void:
	if t < 0.25:
		c.draw_circle(at, 12.0 * (1.0 + t * 3.0), Color(1, 1, 0.9, 0.6 * (1.0 - t / 0.25)))
	var k := clampf(t / 0.9, 0.0, 1.0)
	var fade := 1.0 - clampf((t - 1.2) / (BREAK_TIME - 1.2), 0.0, 1.0)
	for i in 10:
		var dir := Vector2.from_angle(i * TAU / 10.0 + 0.4 * sin(i * 7.0))
		var p := at + dir * 40.0 * (0.1 + (1.0 - pow(1.0 - k, 2.0)))
		c.draw_line(p, p + dir.orthogonal() * 3.0, ActThemeArt.grade(Color(0.8, 0.95, 1.0, 0.9 * fade)), 1.0)


## Little white-gold sparks where the logs turned hits away.
func _paint_sparks(c: CanvasItem) -> void:
	while not _sparks.is_empty() and elapsed - float(_sparks[0][1]) > SPARK_TIME:
		_sparks.pop_front()
	for s in _sparks:
		var k := (elapsed - float(s[1])) / SPARK_TIME
		var at: Vector2 = s[0]
		var out := body.global_position.direction_to(at)
		var col := Color(1.0, 0.95, 0.7, 1.0 - k)
		for i in 3:
			var d := out.rotated((i - 1) * 0.6)
			c.draw_line(at + d * 2.0 * k, at + d * (3.0 + 5.0 * k), col, 1.0)


## The intro: the lighthouse lit, its front row of logs up.
static func paint_preview(c: CanvasItem, age: float) -> void:
	var corner := -ART_ANCHOR
	paint_shadow(c, corner)
	c.draw_texture(TEXTURE, corner)
	var front: Array[int] = []
	for i in Fence.LOGS:
		if Fence.offset(i).y > -0.5:
			front.append(i)
	front.sort_custom(func(a: int, b: int) -> bool: return Fence.offset(a).y < Fence.offset(b).y)
	for i in front:
		Fence.draw_log(c, Fence.offset(i).round(), 1.0)
	paint_lamp(c, corner, age, true, false)
