extends "res://scripts/siege/siege_structure.gd"
## One Siege defense (scripts/siege/siege_defenses.gd lists them): placed by
## a player in the build strip (siege_builder.gd), paid for from their
## squad's build points. Does what its `item` says each physics frame
## (_tick): towers shoot, traps hurt or hold what's on them, support helps.
##
## Its health and power come from its level and the builder's engineering
## when it was placed (or last upgraded); its damage also grows with the
## wave (SiegeDefenses.wave_damage). Shots and kills are the builder's.
##
## Destroyed, it's rubble: no collision, no effect, drawn as debris, until a
## player rebuilds it (hold X: SiegeTuning.REBUILD_SHARE of what it cost) or
## sells it for nothing in build mode.

const SiegeDefenses := preload("res://scripts/siege/siege_defenses.gd")
const Projectile := preload("res://scripts/projectile.gd")
const Blast := preload("res://scripts/equipment/blast.gd")
const TargetMarker := preload("res://scripts/target_marker.gd")
const MortarShell := preload("res://scripts/mortar_shell.gd")
const TURRET_TEXTURE := preload("res://assets/weapons/equipment/turret.png")
const TURRET_BASE := preload("res://assets/weapons/equipment/turret-base.png")
const TESLA_TEXTURE := preload("res://assets/weapons/equipment/tesla_coil.png")
const GOO_TEXTURE := preload("res://assets/weapons/equipment/corrosive.png")
const WELL_TEXTURE := preload("res://assets/weapons/equipment/gravity_well_core.png")
const HEAL_TEXTURE := preload("res://assets/weapons/equipment/healing.png")
const TURRET_PIVOT := Vector2(9, 6)
const TURRET_BASE_ANCHOR := Vector2(10, 2)
const TURRET_BARREL := 14.0
const SHOT_SPEED := 420.0
const BOLT_TIME := 0.15
## Sprayers (siege_targeting.gd) turn traps off for this long.
const TRAP_JAMMED := 3.0

## Its entry in SiegeDefenses.LIST.
var item := {}
var level := 1
## The player who built it (credited with its kills), or null.
var builder: Node
## Its squad (Squads index; 0 in a local game).
var squad := 0
## BP spent on it in all, and in the current build phase (refunded in full
## if sold in the same build phase).
var spent := 0
var phase_spent := 0
## Rubble: destroyed, waiting to be rebuilt or cleared.
var rubble := false
## Engineering power when built (x0.5 .. x2).
var power := 1.0
## Show its range (it's under a build cursor).
var show_range := false

var _cooldown := 0.0
var _aim := 0.0
var _bolt := PackedVector2Array()
var _bolt_left := 0.0
var _jammed := 0.0
var _pulling := 0.0
var _pulse := 0.0
## Mortar shells in flight: [{"at": Vector2 (world), "left": seconds}].
var _shells: Array = []


## Sets it up from `defense` (a LIST entry) before it's added.
func setup(defense: Dictionary, by: Node, squad_index: int, engineering: float) -> void:
	item = defense
	kind = defense["id"]
	builder = by
	squad = squad_index
	solid = defense["solid"]
	want = defense["want"]
	size = Vector2.ONE * SiegeTuning.FOOTPRINT
	power = SiegeDefenses.engineering_power(engineering)
	_apply_level()
	hp = max_hp
	_cooldown = randf() * float(defense.get("interval", 1.0))


func _ready() -> void:
	super()
	add_to_group("siege_defenses")
	if not solid:
		remove_from_group("blast_takers")
	z_index = -2 if not solid else 0


func _apply_level() -> void:
	var frac := float(hp) / float(maxi(max_hp, 1))
	max_hp = maxi(roundi(float(item.get("hp", 0)) * pow(SiegeDefenses.LEVEL_HP, level - 1) * power), 1)
	hp = maxi(roundi(max_hp * frac), 1)


## Goes up a level (health kept as a share of the new max).
func upgrade(by: Node, engineering: float) -> void:
	level = mini(level + 1, SiegeDefenses.MAX_LEVEL)
	if by:
		builder = by
	power = maxf(power, SiegeDefenses.engineering_power(engineering))
	_apply_level()


func is_trap() -> bool:
	return item.get("kind", "") == "trap" and not solid


## Its damage / heal now: level, engineering and the wave.
func strength(base: float) -> float:
	var wave_mult := 1.0
	if game and game.has_method("wave_enemy_health"):
		wave_mult = SiegeDefenses.wave_damage(game.wave_enemy_health())
	return base * pow(SiegeDefenses.LEVEL_POWER, level - 1) * power * wave_mult


func stat(key: String) -> float:
	return float(item.get(key, 0.0))


## Rubble (true) or standing again at full health (false).
func set_rubble(on: bool) -> void:
	rubble = on
	collision_layer = 0 if on or not solid else PhysicsLayers.BARRICADES
	if on:
		remove_from_group("siege_structures")
		add_to_group("siege_rubble")
		_shells.clear()
	else:
		add_to_group("siege_structures")
		remove_from_group("siege_rubble")
		hp = max_hp


func is_dead() -> bool:
	return rubble or (solid and hp <= 0)


# --- Behaviour ------------------------------------------------------------------

func _tick(delta: float) -> void:
	if rubble:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_jammed = maxf(_jammed - delta, 0.0)
	_bolt_left = maxf(_bolt_left - delta, 0.0)
	_pulse = maxf(_pulse - delta, 0.0)
	_tick_shells(delta)
	if game and game.has_method("is_wave_running") and not game.is_wave_running():
		return
	match kind:
		"spike_wall":
			if _cooldown == 0.0:
				_cooldown = stat("interval")
				for body in _hurtbox.get_overlapping_bodies():
					if _hittable(body):
						body.take_damage(maxi(roundi(strength(stat("damage"))), 1), _credit())
		"gun_turret":
			var target := _nearest_enemy(stat("range"))
			if target:
				_aim = global_position.direction_to(target.global_position).angle()
				if _cooldown == 0.0:
					_cooldown = stat("interval")
					_fire_shot()
		"tesla_coil":
			if _cooldown == 0.0:
				var first := _nearest_enemy(stat("range"))
				if first:
					_cooldown = stat("interval")
					_zap(first)
		"mortar":
			if _cooldown == 0.0:
				var target := _mortar_target()
				if target:
					_cooldown = stat("interval")
					_shells.append({"at": target.global_position, "left": stat("flight")})
		"spike_trap", "goo_pool":
			_tick_trap()
		"freeze_pylon":
			if _cooldown == 0.0 and _jammed == 0.0 and _nearest_enemy(stat("range")):
				_cooldown = stat("interval")
				_pulse = 0.35
				for enemy in _enemies_within(stat("range")):
					enemy.apply_slow(0.0, stat("freeze") * minf(power, 1.5))
		"gravity_well":
			if _cooldown == 0.0 and _jammed == 0.0 and _nearest_enemy(stat("range")):
				_cooldown = stat("interval")
				_pulling = stat("pull_time")
			if _pulling > 0.0:
				_pulling -= delta
				for enemy in _enemies_within(stat("range")):
					var away: Vector2 = global_position - enemy.global_position
					if away.length() > 6.0:
						enemy.apply_pull(away.normalized() * stat("pull"))
		"repair_post":
			if _cooldown == 0.0:
				_cooldown = 1.0
				for other in get_tree().get_nodes_in_group("siege_defenses"):
					if other == self or other.rubble or not other.solid or other.hp >= other.max_hp:
						continue
					if global_position.distance_to(other.global_position) <= stat("range"):
						other.mend(other.max_hp * stat("heal") * pow(SiegeDefenses.LEVEL_POWER, level - 1) * power)


func _hittable(body: Node) -> bool:
	return body is Enemy and not body.is_dead()


## The builder, if they're still about (their kills and points).
func _credit() -> Node:
	return builder if is_instance_valid(builder) else null


func _enemies_within(reach: float) -> Array:
	var found := []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not enemy.is_dead() \
				and global_position.distance_to(enemy.global_position) <= reach + enemy.half_extent():
			found.append(enemy)
	return found


func _nearest_enemy(reach: float) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Enemy or enemy.is_dead():
			continue
		var d: float = global_position.distance_to(enemy.global_position) - enemy.half_extent()
		if d <= reach and d < best_d:
			best_d = d
			best = enemy
	return best


func _fire_shot() -> void:
	var direction := Vector2.from_angle(_aim)
	var shot := Projectile.new()
	shot.direction = direction
	shot.damage = maxi(roundi(strength(stat("damage"))), 1)
	shot.speed = SHOT_SPEED
	shot.lifetime = (stat("range") + 30.0) / SHOT_SPEED
	shot.size = Vector2(4, 2)
	shot.shooter = _credit()
	shot.from_equipment = true
	shot.position = global_position + Vector2(0, -6) + direction * TURRET_BARREL
	get_parent().add_child(shot)


func _zap(first: Node2D) -> void:
	var hit := [first]
	var at := first.global_position
	_bolt = PackedVector2Array([global_position + Vector2(0, -14), at])
	for i in int(stat("chain")):
		var next: Node2D = null
		var next_d := INF
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not enemy is Enemy or enemy.is_dead() or enemy in hit:
				continue
			var d := at.distance_to(enemy.global_position)
			if d <= stat("chain_range") and d < next_d:
				next_d = d
				next = enemy
		if next == null:
			break
		hit.append(next)
		at = next.global_position
		_bolt.append(at)
	_bolt_left = BOLT_TIME
	var damage := maxi(roundi(strength(stat("damage"))), 1)
	for enemy in hit:
		enemy.take_damage(damage, _credit())


## The enemy furthest along toward the crystal (nearest it on the flow) in
## the mortar's ring of range.
func _mortar_target() -> Node2D:
	var best: Node2D = null
	var best_score := INF
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Enemy or enemy.is_dead():
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d < stat("min_range") or d > stat("range"):
			continue
		var score := float(game.flow_dist(enemy.global_position)) if game and game.has_method("flow_dist") else d
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _tick_shells(delta: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var shell: Dictionary = _shells[i]
		shell["left"] -= delta
		if shell["left"] <= 0.0:
			_shells.remove_at(i)
			_shell_lands(shell["at"])


func _shell_lands(at: Vector2) -> void:
	var damage := maxi(roundi(strength(stat("damage"))), 1)
	var radius := stat("radius")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and not enemy.is_dead() \
				and at.distance_to(enemy.global_position) - enemy.half_extent() <= radius:
			enemy.take_damage(damage, _credit(), at.direction_to(enemy.global_position) * 20.0)
	Blast.spawn(get_parent(), at, radius)


func _tick_trap() -> void:
	if _cooldown > 0.0:
		return
	_cooldown = stat("interval")
	var area := rect().grow(4.0)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Enemy or enemy.is_dead() or not area.has_point(enemy.global_position):
			continue
		if game and game.has_method("jams_traps") and game.jams_traps(enemy):
			_jammed = TRAP_JAMMED
		if _jammed > 0.0:
			continue
		enemy.take_damage(maxi(roundi(strength(stat("damage"))), 1), _credit())
		if kind == "goo_pool":
			enemy.apply_slow(stat("slow"), stat("interval") + 0.2)


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	var half := size / 2.0
	if rubble:
		var dark := Color(0.2, 0.18, 0.16)
		for p: Vector2 in [Vector2(-9, 4), Vector2(5, 6), Vector2(-2, -5), Vector2(9, -3), Vector2(-11, -8)]:
			draw_rect(Rect2(p - Vector2(4, 3), Vector2(8, 6)), dark)
			draw_rect(Rect2(p - Vector2(4, 3), Vector2(8, 1)), dark.lightened(0.2))
		return
	var base: Color = item.get("color", Color.WHITE)
	if show_range and item.has("range"):
		draw_arc(Vector2.ZERO, stat("range"), 0.0, TAU, 64, Color(base, 0.35), 1.0)
		if item.has("min_range"):
			draw_arc(Vector2.ZERO, stat("min_range"), 0.0, TAU, 48, Color(base, 0.2), 1.0)
	var c := _flash_color(base)
	var jam := _jammed > 0.0
	match kind:
		"wall", "spike_wall":
			_draw_sandbags(c, half)
			if kind == "spike_wall":
				for i in 5:
					var x := -half.x + 3.0 + i * (size.x - 6.0) / 4.0
					for s: float in [-1.0, 1.0]:
						var tip := Vector2(x, s * (half.y + 3.0))
						draw_colored_polygon(PackedVector2Array([Vector2(x - 2, s * (half.y - 2)),
							Vector2(x + 2, s * (half.y - 2)), tip]), Color(0.85, 0.85, 0.8))
		"gun_turret":
			draw_rect(Rect2(-half + Vector2(3, 6), size - Vector2(6, 8)), c.darkened(0.5))
			draw_texture(TURRET_BASE, Vector2(0, 2) - TURRET_BASE_ANCHOR)
			var flip := -1.0 if Vector2.from_angle(_aim).x < 0.0 else 1.0
			draw_set_transform(Vector2(0, -6), _aim, Vector2(1.0, flip))
			draw_texture(TURRET_TEXTURE, -TURRET_PIVOT)
			draw_set_transform(Vector2.ZERO, 0.0)
		"tesla_coil":
			draw_rect(Rect2(-half + Vector2(3, 6), size - Vector2(6, 8)), c.darkened(0.5))
			draw_texture(TESLA_TEXTURE, Vector2(-11, half.y - 34))
			if _bolt_left > 0.0 and _bolt.size() > 1:
				var local := PackedVector2Array()
				for p in _bolt:
					local.append(to_local(p))
				draw_polyline(local, Color(0.75, 0.9, 1.0), 2.0)
				draw_polyline(local, Color.WHITE, 1.0)
		"mortar":
			draw_rect(Rect2(-half + Vector2(2, 2), size - Vector2(4, 4)), c.darkened(0.45))
			draw_circle(Vector2(0, 2), 9.0, c.darkened(0.2))
			draw_circle(Vector2(0, 2), 5.0, Color(0.1, 0.1, 0.1))
			draw_rect(Rect2(-half + Vector2(2, 2), size - Vector2(4, 4)), c.lightened(0.1), false, 1.0)
		"spike_trap":
			draw_rect(Rect2(-half + Vector2(2, 2), size - Vector2(4, 4)), Color(0.25, 0.24, 0.22, 0.85))
			for gy in 3:
				for gx in 3:
					var p := Vector2(-9 + gx * 9, -9 + gy * 9)
					var spike := Color(0.55, 0.55, 0.55) if jam else Color(0.85, 0.85, 0.8)
					draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 3), p + Vector2(3, 3), p + Vector2(0, -4)]), spike)
		"goo_pool":
			draw_texture_rect(GOO_TEXTURE, Rect2(-half, size), false, Color(1, 1, 1, 0.5 if jam else 0.9))
		"freeze_pylon":
			if _pulse > 0.0:
				draw_circle(Vector2.ZERO, stat("range") * (1.0 - _pulse / 0.35), Color(0.7, 0.95, 1.0, 0.25))
			draw_rect(Rect2(-8, half.y - 8, 16, 6), Color(0.3, 0.32, 0.38))
			var ice := c if not jam else c.darkened(0.4)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -half.y), Vector2(8, -2), Vector2(4, half.y - 8),
				Vector2(-4, half.y - 8), Vector2(-8, -2)]), ice)
			draw_line(Vector2(0, -half.y), Vector2(0, half.y - 8), Color(1, 1, 1, 0.6), 1.0)
		"gravity_well":
			if _pulling > 0.0:
				draw_arc(Vector2.ZERO, stat("range") * fmod(_age * 1.5, 1.0), 0.0, TAU, 48, Color(c, 0.4), 1.0)
			draw_rect(Rect2(-10, 4, 20, 10), Color(0.25, 0.22, 0.3))
			draw_texture(WELL_TEXTURE, Vector2(-11, -18), Color(1, 1, 1, 0.5) if jam else Color.WHITE)
		"lure_totem":
			draw_rect(Rect2(-6, -half.y, 12, size.y), Color(0.45, 0.3, 0.18))
			draw_rect(Rect2(-9, -half.y, 18, 8), c)
			draw_rect(Rect2(-9, -2, 18, 6), c.darkened(0.3))
			var glow := 0.5 + 0.5 * sin(_age * 5.0)
			draw_circle(Vector2(0, -half.y + 4), 2.5, Color(1, 0.3, 0.2, 0.6 + 0.4 * glow))
		"repair_post":
			draw_rect(Rect2(-half + Vector2(4, 8), size - Vector2(8, 10)), c.darkened(0.55))
			draw_texture(HEAL_TEXTURE, Vector2(-16, -14))
		_:
			draw_rect(Rect2(-half, size), c)
	for shell: Dictionary in _shells:
		var at: Vector2 = shell["at"]
		TargetMarker.draw(self, to_local(at), stat("radius"), Color(1, 0.5, 0.3))
		var t: float = 1.0 - shell["left"] / maxf(stat("flight"), 0.01)
		var arc_at := to_local(global_position.lerp(at, t)) + Vector2(0, -sin(t * PI) * 40.0)
		draw_circle(arc_at, 3.0, Color(0.15, 0.15, 0.15))
	# Level pips.
	for i in level - 1:
		draw_circle(Vector2(-half.x + 4 + i * 5, -half.y + 2), 1.6, Color(1, 0.85, 0.3))
	if solid:
		_draw_hp_bar()


func _draw_sandbags(c: Color, half: Vector2) -> void:
	var rows := 3
	var h := size.y / rows
	for r in rows:
		var y := -half.y + r * h
		var shift := 0.0 if r % 2 == 0 else 5.0
		var x := -half.x - shift
		while x < half.x:
			var left := maxf(x, -half.x)
			var right := minf(x + 10.0, half.x)
			if right - left > 2.0:
				var bag := Rect2(left + 0.5, y + 0.5, right - left - 1.0, h - 1.0)
				draw_rect(bag, c.darkened(0.15 * (r % 2)))
				draw_rect(Rect2(bag.position, Vector2(bag.size.x, 1)), c.lightened(0.2))
				draw_rect(Rect2(bag.position + Vector2(0, bag.size.y - 1), Vector2(bag.size.x, 1)), c.darkened(0.4))
			x += 10.0
