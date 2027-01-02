class_name Boss
extends Objective
## Stands in for an objective and is handed to the wave director like one, so the
## same plumbing and the same report / state messages carry the fight between
## squads. In a Squads game the host owns the boss: every squad's copy reports
## the damage its players do, and the host sends everyone its state. Its attacks
## are *hazards* (emit_hazard): the host decides them, and every copy plays them
## out and hurts only its own players. The rampage after enrage_at is there so a
## fight can't be dragged out to farm the enemy trickle.

const BossBody := preload("res://game/bosses/boss_body.gd")
const BossRampage := preload("res://game/bosses/boss_rampage.gd")

const BOSSES := {
	"lighthouse": {"id": "lighthouse", "name": "The Lighthouse",
		"epithet": "It never looks away first", "color": Color(1.0, 0.82, 0.3),
		"script": "res://game/bosses/lighthouse.gd",
		"summary": "Its front can't be hurt. Get behind it while the light is on."},
	"mole": {"id": "mole", "name": "The Great Mole",
		"epithet": "It's right beneath you", "color": Color(0.85, 0.6, 0.34),
		"script": "res://game/bosses/mole.gd",
		"summary": "Step away when the ground cracks. Hit it while it's dazed."},
	"vault": {"id": "vault", "name": "The Vault",
		"epithet": "Nothing gets in", "color": Color(0.4, 0.95, 0.75),
		"script": "res://game/bosses/vault.gd",
		"summary": "Pick its lock, then crack its keypad past the lasers. Then it gets up."},
	"crusher": {"id": "crusher", "name": "The Crusher",
		"epithet": "Never touches the brakes", "color": Color(0.8, 0.34, 0.95),
		"script": "res://game/bosses/crusher.gd",
		"summary": "Chase it down. When it hides in its garage, blow up a propane tank."},
}

const HEALTH_PER_EXTRA_PLAYER := 0.85
const EQUIPMENT_DAMAGE := 0.4
const STATUS_STRENGTH := 0.3
const KILL_POINTS := 500
const SPEED_POINTS := 10
const DEATH_TIME := 1.8
const PLAYER_HALF := 12.0
## Forgotten after this long, or it would aim at where a quiet squad used to be.
const POSITION_STALE := 1.0

var enrage_at := 240.0
var defeated_at := -1.0
var bodies: Array = []
var hazards := {}
var rampage := BossRampage.new()

var _pending := {}
## A squad we haven't heard from counts as up.
var _squad_up := {}
var _next_hazard := 1
## So a re-sent one isn't played twice.
var _seen_hazards := {}


static func exists(id: String) -> bool:
	return BOSSES.has(id)


static func boss_info(id: String) -> Dictionary:
	return BOSSES.get(id, {})


static func create_boss(id: String) -> Node2D:
	var info_for: Dictionary = BOSSES[id]
	var boss: Node2D = load(info_for["script"]).new()
	boss.info = info_for
	return boss


## The same spot as shared_centre(), for before the fight exists (the intro).
static func boss_centre(game_node: Node2D) -> Vector2:
	var bounds: Rect2 = game_node.grass_bounds
	if game_node.link == null:
		return bounds.get_center()
	var stride := bounds.size * (1.0 - Squads.MAP_OVERLAP)
	return game_node.link.shared_to_local(bounds.position + (stride + bounds.size) / 2.0)


static func paint_preview_of(id: String, canvas: CanvasItem, age: float) -> void:
	if exists(id):
		load(BOSSES[id]["script"]).paint_preview(canvas, age)


func begin() -> void:
	z_index = -5  # Under the players, over the ground.
	# After the players (default 0), so _keep_players_out sees where they moved
	# this frame.
	process_physics_priority = 10
	boss_begin()


func tick(delta: float) -> void:
	if is_defeated():
		for body in bodies:
			body.dormant = true
		# Through its death throes and on until the next round starts.
		if game.has_method("set_players_safe") and not game.players_safe:
			game.set_players_safe(true)
	boss_tick(delta)
	rampage.tick(self)
	_tick_hazards(delta)
	_keep_players_out()


## Players walk through enemies, but standing inside a boss would dodge its rings
## and beam.
func _keep_players_out() -> void:
	for body in bodies:
		if not is_instance_valid(body) or body.dormant:
			continue
		var centre: Vector2 = body.global_position
		var reach: Vector2 = Vector2.ONE * (body.radius + PLAYER_HALF)
		if body.oval != Vector2.ZERO:
			reach = body.oval + Vector2.ONE * PLAYER_HALF
		for player in living_players():
			if player.has_method("is_tossed") and player.is_tossed():
				continue  # In the air (the Vault throws players about): left to land.
			# Measured with the oval squashed round (reach 1).
			var away: Vector2 = (player.global_position - centre) / reach
			if away.length_squared() >= 1.0:
				continue
			if away.is_zero_approx():
				# Dead centre: no way out is nearer, so the way they're facing.
				away = Vector2.from_angle(player.body.rotation) if "body" in player else Vector2.RIGHT
			player.global_position = centre + away.normalized() * reach
			# The map edge wins over the boss: it's never far enough in to
			# trap anyone between the two.
			if player is Player:
				player.stay_in_bounds()


func outcome() -> int:
	if is_defeated() and elapsed >= defeated_at + DEATH_TIME:
		return Outcome.SUCCESS
	return Outcome.RUNNING


func uses_wave_clock() -> bool:
	return false


func display_time(wave_elapsed: float) -> float:
	return wave_elapsed


func clock_counts_up() -> bool:
	return true


func periodic_report() -> Dictionary:
	var data := boss_report()
	var dmg := {}
	for part in _pending.keys():
		var whole := floori(_pending[part])
		if whole > 0:
			dmg[part] = whole
			_pending[part] -= whole
	if not dmg.is_empty():
		data["dmg"] = dmg
	data["up"] = not living_players().is_empty()
	if is_enraged():
		data["rage"] = BossRampage.report(self)
	return data


func host_receive(squad: int, data: Dictionary) -> void:
	if data.has("up"):
		_squad_up[squad] = bool(data["up"])
	if data.has("dmg") and not is_defeated():
		var dmg: Dictionary = data["dmg"]
		for part in dmg:
			apply_damage(int(part), int(dmg[part]), squad)
	if data.get("rage") is Dictionary:
		rampage.receive(self, squad, data["rage"])
	boss_receive(squad, data)


func host_state() -> Dictionary:
	var state := boss_state()
	state["dead"] = defeated_at
	var list := []
	for id in hazards:
		var h: Dictionary = hazards[id].duplicate()
		h["pos"] = to_shared_pos(h["pos"])
		list.append(h)
	state["hz"] = list
	return state


func apply_state(state: Dictionary) -> void:
	defeated_at = float(state.get("dead", defeated_at))
	for h in state.get("hz", []):
		if h is Dictionary and not _seen_hazards.has(int(h["id"])):
			var mine: Dictionary = h.duplicate()
			mine["pos"] = to_local_pos(h["pos"])
			_add_hazard(mine)
	apply_boss_state(state)


func markers() -> Array:
	var list := []
	for body in bodies:
		if not body.dormant:
			list.append([body.global_position, info.get("color", Color.WHITE)])
	return list


func boss_begin() -> void:
	pass


func boss_tick(_delta: float) -> void:
	pass


func hit_multiplier(_body: Node, _at: Vector2) -> float:
	return 1.0


func apply_damage(_part: int, _amount: int, _squad: int) -> void:
	pass


func boss_report() -> Dictionary:
	return {}


func boss_receive(_squad: int, _data: Dictionary) -> void:
	pass


func boss_state() -> Dictionary:
	return {}


func apply_boss_state(_state: Dictionary) -> void:
	pass


func hazard_tick(_h: Dictionary, _delta: float) -> void:
	pass


func draw_hazard(_h: Dictionary) -> void:
	pass


func bar_segments() -> Array:
	return []


func bar_note() -> String:
	return "ENRAGED" if is_enraged() else ""


func record_hit(_body: Node, _damage: float, _player: Node) -> void:
	pass


func is_defeated() -> bool:
	return defeated_at >= 0.0


func is_enraged() -> bool:
	return elapsed >= enrage_at and not is_defeated()


func defeat() -> void:
	if not is_defeated():
		defeated_at = elapsed


func clear_time() -> float:
	return defeated_at if is_defeated() else elapsed


func kill_points() -> int:
	return KILL_POINTS + SPEED_POINTS * maxi(floori(enrage_at - clear_time()), 0)


func total_players() -> int:
	if not squads_game:
		return game.all_players.size()
	var total := 0
	for id in Squads.roster:
		total += int(Squads.roster[id].get("joined", 0))
	return maxi(total, game.all_players.size())


func scaled_health(base: int) -> int:
	return maxi(roundi(base * (1.0 + HEALTH_PER_EXTRA_PLAYER * maxi(total_players() - 1, 0))), 1)


func base_health(fallback: int) -> int:
	return wave.boss_health if wave.boss_health > 0 else fallback


func squad_up(squad: int) -> bool:
	return _squad_up.get(squad, true)


func add_body(part: int, at: Vector2, radius: float, painter: Callable,
		box := Vector2.ZERO, oval := Vector2.ZERO) -> BossBody:
	var body := BossBody.new()
	body.boss = self
	body.part = part
	body.radius = radius
	body.box_size = box
	body.oval = oval
	body.painter = painter
	body.position = at  # Before add_child, so it never appears at the origin.
	add_child(body)
	bodies.append(body)
	return body


func on_body_hit(body: Node, amount: int, source: Node, at: Vector2, from_equipment: bool) -> void:
	if is_defeated():
		return
	var dmg := float(amount) * hit_multiplier(body, at)
	if from_equipment:
		dmg *= EQUIPMENT_DAMAGE
	_pending[body.part] = _pending.get(body.part, 0.0) + dmg
	if is_instance_valid(source) and source in game.all_players:
		record_hit(body, dmg, source)
		if game.challenges:
			game.challenges.boss_hit(source, Enemy.melee_striker == source)
	DamageStats.credit(source, dmg)


func on_body_slow(_body: Node, _mult: float, _seconds: float) -> void:
	pass


func on_body_pull(_body: Node, _pull: Vector2) -> void:
	pass


static func boss_slow(mult: float) -> float:
	return lerpf(1.0, mult, STATUS_STRENGTH)


static func player_key(squad: int, slot: int) -> int:
	return squad * 16 + slot


func key_of(player: Node) -> int:
	return player_key(my_squad, player.player_index)


## Armor and the hit cooldown still apply.
func hurt_players(test: Callable, halves: int) -> void:
	for player in living_players():
		if test.call(player.global_position):
			player.hurt_by(halves, player.global_position)


func emit_hazard(kind: String, at: Vector2, end: float, data := {}) -> void:
	var h := data.duplicate()
	h["id"] = _next_hazard
	_next_hazard += 1
	h["kind"] = kind
	h["pos"] = at
	h["born"] = elapsed
	h["end"] = end
	_add_hazard(h)


func _add_hazard(h: Dictionary) -> void:
	var id := int(h["id"])
	if _seen_hazards.has(id) or float(h["end"]) <= elapsed:
		return
	_seen_hazards[id] = true
	hazards[id] = h


func _tick_hazards(delta: float) -> void:
	for id in hazards.keys():
		var h: Dictionary = hazards[id]
		if elapsed >= float(h["end"]):
			hazards.erase(id)
			continue
		if not BossRampage.hazard_tick(self, h):
			hazard_tick(h, delta)


func _draw() -> void:
	for id in hazards:
		if not BossRampage.draw(self, hazards[id]):
			draw_hazard(hazards[id])


func _layer(z: int, painter: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.z_as_relative = false
	layer.z_index = z
	layer.draw.connect(painter)
	add_child(layer)
	return layer


func draw_label(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := 120.0
	var pos := at + Vector2(-width / 2.0, size * 0.35)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 2, Color.BLACK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


static func paint_death(c: CanvasItem, radius: float, t: float, color: Color) -> void:
	var k := clampf(t / DEATH_TIME, 0.0, 1.0)
	for i in 10:
		var a := i * TAU / 10.0 + i * 0.7
		var p := Vector2.from_angle(a) * radius * (0.3 + 2.2 * k)
		c.draw_circle(p, radius * 0.35 * (1.0 - k) + 1.0, Color(color, 1.0 - k))
	c.draw_circle(Vector2.ZERO, radius * (0.6 + k), Color(1, 1, 0.85, 0.8 * (1.0 - k)))
