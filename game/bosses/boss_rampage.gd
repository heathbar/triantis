extends RefCounted
## Enraging is there to stop a fight being dragged out (farming the enemy
## trickle), so a team that hasn't nearly killed the boss by then should be wiped
## within about RAMP + 10 seconds. From full strength its hits can't be blocked,
## and the aimed shells keep growing until no class can run clear of one in the
## warning time.

const KIND := "rampage"
const TargetMarker := preload("res://game/visuals/target_marker.gd")
const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const MortarShell := preload("res://game/visuals/mortar_shell.gd")

const RAMP := 25.0
## Only the aimed shells' size uses strength past 1.
const K_MAX := 2.0
const SALVO_START := 1.0
const SALVO_FULL := 0.35
const WARN_START := 1.0
const WARN_FULL := 0.55
## At K_MAX (106 px with a 0.55 s warning) a player would need about 200 px/s to
## get out.
const AIM_RADIUS := 22.0
const AIM_GROWTH := 42.0
const LEAD_START := 0.3
const LEAD_FULL := 1.0
## So stopping or doubling back doesn't dodge the leading one.
const PIN_FROM := 0.5
const AIM_SPREAD := 10.0
const RANDOM_START := 1
const RANDOM_FULL := 4
const RANDOM_RADIUS := 22.0
## So they land in a ripple.
const RANDOM_STAGGER := 0.4
const DAMAGE_START := 2
const DAMAGE_FULL := 4
const COLOR := Color(1.0, 0.12, 0.18)

var _next := 0.0
var _seen := {}


static func strength(boss: Boss) -> float:
	if not boss.is_enraged():
		return 0.0
	return clampf((boss.elapsed - boss.enrage_at) / RAMP, 0.0, K_MAX)


## Only the host fires.
func tick(boss: Boss) -> void:
	if not boss.is_enraged():
		return
	boss.queue_redraw()  # Shells animate.
	if not boss.is_authority:
		return
	_track_ours(boss)
	if boss.elapsed < _next:
		return
	var k := strength(boss)
	var k1 := minf(k, 1.0)
	_next = boss.elapsed + lerpf(SALVO_START, SALVO_FULL, k1)
	var warn := lerpf(WARN_START, WARN_FULL, k1)
	var halves := roundi(lerpf(DAMAGE_START, DAMAGE_FULL, k1))
	var sure := k >= 1.0
	var radius := AIM_RADIUS + AIM_GROWTH * k
	var lead := lerpf(LEAD_START, LEAD_FULL, k1) * warn
	for key in _seen:
		var at := boss.to_local_pos(_seen[key][0])
		var vel: Vector2 = _seen[key][2]
		var jitter := Vector2.from_angle(randf() * TAU) * randf() * AIM_SPREAD
		_shell(boss, at + vel * lead + jitter, radius, warn, halves, sure)
		if k >= PIN_FROM:
			_shell(boss, at, radius, warn, halves, sure)
	var squads := boss.present_squads()
	for i in roundi(lerpf(RANDOM_START, RANDOM_FULL, k1)):
		var area := boss.squad_map_shared(squads.pick_random()).grow(-RANDOM_RADIUS)
		var p := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		_shell(boss, boss.to_local_pos(p), RANDOM_RADIUS, warn + randf() * RANDOM_STAGGER, halves, sure)


func _shell(boss: Boss, at: Vector2, radius: float, warn: float, halves: int, sure: bool) -> void:
	boss.emit_hazard(KIND, at, boss.elapsed + warn + ExplosionArt.DURATION,
		{"boom": boss.elapsed + warn, "r": radius, "dmg": halves, "sure": sure})


func _track_ours(boss: Boss) -> void:
	for player in boss.living_players():
		var vel: Vector2 = player.velocity if "velocity" in player else Vector2.ZERO
		_seen[boss.key_of(player)] = [boss.to_shared_pos(player.global_position), boss.elapsed, vel]
	for key in _seen.keys():
		if boss.elapsed - float(_seen[key][1]) > Boss.POSITION_STALE:
			_seen.erase(key)


static func report(boss: Boss) -> Dictionary:
	var spots := {}
	for player in boss.living_players():
		spots[player.player_index] = boss.to_shared_pos(player.global_position)
	return spots


func receive(boss: Boss, squad: int, spots: Dictionary) -> void:
	for slot in spots:
		var key := Boss.player_key(squad, int(slot))
		var at: Vector2 = spots[slot]
		var vel := Vector2.ZERO
		if _seen.has(key):
			var dt := boss.elapsed - float(_seen[key][1])
			if dt > 0.05:
				vel = (_seen[key][2] as Vector2).lerp((at - (_seen[key][0] as Vector2)) / dt, 0.6)
			else:
				vel = _seen[key][2]
		_seen[key] = [at, boss.elapsed, vel]


static func hazard_tick(boss: Boss, h: Dictionary) -> bool:
	if h["kind"] != KIND:
		return false
	if h.get("hit", false) or boss.elapsed < float(h["boom"]):
		return true
	h["hit"] = true
	if boss.is_defeated():
		return true
	ExplosionArt.play_small_sound()
	var at: Vector2 = h["pos"]
	var reach := float(h["r"]) + Boss.PLAYER_HALF * 0.5
	var halves := int(h["dmg"])
	for player in boss.living_players():
		if player.global_position.distance_squared_to(at) > reach * reach:
			continue
		if h.get("sure", false) and player.has_method("hurt_unblockable"):
			player.hurt_unblockable(halves, player.global_position)
		else:
			player.hurt_by(halves, player.global_position)
	return true


static func draw(boss: Boss, h: Dictionary) -> bool:
	if h["kind"] != KIND:
		return false
	var at: Vector2 = h["pos"]
	var r := float(h["r"])
	var boom := float(h["boom"])
	if boss.elapsed < boom:
		var k := clampf((boss.elapsed - float(h["born"])) / maxf(boom - float(h["born"]), 0.01), 0.0, 1.0)
		boss.draw_circle(at, r, Color(COLOR, 0.12))
		boss.draw_circle(at, r * k, Color(COLOR, 0.3))
		TargetMarker.draw(boss, at, r, COLOR.lightened(0.4))
		MortarShell.draw(boss, at, boom - boss.elapsed, boom - float(h["born"]))
	elif not boss.is_defeated():
		ExplosionArt.draw(boss, at, boss.elapsed - boom, r)
	return true
