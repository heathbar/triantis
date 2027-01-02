extends RefCounted
## Shells are boss hazards, so in a squads game the host decides them and every
## squad's copy plays them out on its own players.

const KIND := "mortar"
const FIRST_AT := 4.0
const INTERVAL := 2.0
const ENRAGED_INTERVAL := 1.3
const BASE_COUNT := 2
const MAX_COUNT := 10
## Different ones each salvo, so everyone gets one every few salvos.
const MAX_AIMED := 2
const AIM_SPREAD := 16.0
## Staggered so a salvo lands in a ripple, not all at once.
const WARNING := 1.2
const STAGGER := 0.9
const BLAST := ExplosionArt.DURATION
const RADIUS := 22.0
const TargetMarker := preload("res://game/visuals/target_marker.gd")
const ExplosionArt := preload("res://game/visuals/explosion_art.gd")
const MortarShell := preload("res://game/visuals/mortar_shell.gd")
const DAMAGE := 2
const COLOR := Color(1.0, 0.45, 0.2)

var _next := FIRST_AT


func tick(boss: Boss) -> void:
	boss.queue_redraw()  # Shells animate, and the last one must be wiped.
	if not boss.is_authority or boss.is_defeated() or boss.elapsed < _next:
		return
	_next = boss.elapsed + (ENRAGED_INTERVAL if boss.is_enraged() else INTERVAL)
	var area: Rect2 = boss.map_rect().grow(-RADIUS)
	var aimed := _targets(boss)
	aimed.shuffle()
	var count := mini(BASE_COUNT + boss.total_players(), MAX_COUNT)
	for i in count:
		var at: Vector2
		if i < mini(aimed.size(), MAX_AIMED):
			at = aimed[i] + Vector2.from_angle(randf() * TAU) * randf() * AIM_SPREAD
		else:
			at = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
		at = at.clamp(area.position, area.end)
		var boom := boss.elapsed + WARNING + randf() * STAGGER
		boss.emit_hazard(KIND, at, boom + BLAST, {"boom": boom})


func _targets(boss: Boss) -> Array:
	var list := []
	var known: Variant = boss.get("_positions")
	if known is Dictionary and not (known as Dictionary).is_empty():
		for key in known:
			list.append(boss.to_local_pos(known[key][0]))
		return list
	for player in boss.living_players():
		list.append(player.global_position)
	return list


static func hazard_tick(boss: Boss, h: Dictionary) -> bool:
	if h["kind"] != KIND:
		return false
	if not h.get("hit", false) and boss.elapsed >= float(h["boom"]):
		h["hit"] = true
		var at: Vector2 = h["pos"]
		if ExplosionArt.is_small(RADIUS):
			ExplosionArt.play_small_sound()
		var reach := RADIUS + Boss.PLAYER_HALF * 0.5
		boss.hurt_players(func(p: Vector2) -> bool: return p.distance_squared_to(at) <= reach * reach,
			DAMAGE)
	return true


static func draw(boss: Boss, h: Dictionary) -> bool:
	if h["kind"] != KIND:
		return false
	var at: Vector2 = h["pos"]
	var boom := float(h["boom"])
	if boss.elapsed < boom:
		var k := clampf((boss.elapsed - float(h["born"])) / maxf(boom - float(h["born"]), 0.01), 0.0, 1.0)
		boss.draw_circle(at, RADIUS * k, Color(COLOR, 0.3))
		TargetMarker.draw(boss, at, RADIUS)
		MortarShell.draw(boss, at, boom - boss.elapsed, boom - float(h["born"]))
	else:
		ExplosionArt.draw(boss, at, boss.elapsed - boom, RADIUS)
	return true
