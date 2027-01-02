extends Deployable

const COLOR := Color(0.35, 1.0, 0.55)
const CORE := preload("res://assets/weapons/equipment/healing_core.png")
const CROSS := preload("res://assets/weapons/equipment/healing_cross.png")
const PLAGUE_COLOR := Color(0.78, 0.86, 0.2)
const PLAGUE_CORE := preload("res://assets/weapons/equipment/plague_core.png")
const PLAGUE_CROSS := preload("res://assets/weapons/equipment/plague_cross.png")
## A little low, so the emitter and the cross above it are centred together.
const LENS_IN_CORE := Vector2(15, 9)
const LENS_AT := Vector2(0, 3)
const CROSS_LIFT := 14.0
const CROSS_BOB := 1.5
const SPARKS := 4
const SPARK_LIFE := 1.6
const SPARK_RISE := 22.0
const SPARK_SPREAD := 7.0
const POISON_EVERY := 0.25
const SPARK_COLOR := Color(0.88, 1.0, 0.9)
const TOSS_ART := preload("res://assets/weapons/equipment/bubble_grenade.png")
const FLIGHT_TIME := 0.45
const ARC_HEIGHT := 28.0
const TOSS_TURNS := 6
const HELP_ANGLE := 0.6

var _inside := {}
var _revived := {}
var _owner_name := ""
var _pulse := 0.0
var _poison_in := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO


func _ready() -> void:
	super()
	if ghost or not stats.has("throw"):
		return
	duration += FLIGHT_TIME
	_from = global_position
	_to = _throw_to()


func _throw_to() -> Vector2:
	if not is_instance_valid(owner_player):
		return _from
	var facing := Vector2.from_angle(owner_player.body.rotation)
	var best: Node2D = null
	var best_score := INF
	for player: Node2D in get_tree().get_nodes_in_group("all_players"):
		if player == owner_player or (not player.is_dead() and player.health >= player.max_health):
			continue
		var there := player.global_position - _from
		if there.length() > stats["throw"] or absf(facing.angle_to(there)) > HELP_ANGLE:
			continue
		# Anyone who's down comes before anyone who's only hurt.
		var score: float = there.length() - (stats["throw"] if player.is_dead() else 0.0)
		if score < best_score:
			best_score = score
			best = player
	if best:
		return throw_spot(_from, _from.direction_to(best.global_position),
			_from.distance_to(best.global_position))
	if not owner_player.aiming:
		return _from
	return throw_spot(_from, facing, stats["throw"], owner_player.move_bounds)


func _in_the_air() -> bool:
	return stats.has("throw") and _age < FLIGHT_TIME


func _exit_tree() -> void:
	for player in _inside:
		if is_instance_valid(player):
			player.set_healing(self, false)
	_inside.clear()


func _ghost_tick(delta: float) -> void:
	_tick(delta)


# Its own kind of poison: a second dose of the same kind keeps the first one's
# spreading and healing, so sharing Toxin's would switch those off.
func _poison(delta: float) -> void:
	_poison_in -= delta
	if _poison_in > 0.0 or ghost or not is_instance_valid(owner_player):
		return
	_poison_in = POISON_EVERY
	var fx: Node = owner_player.game.class_mod_fx if owner_player.game else null
	if fx == null:
		return
	DamageStats.push(DamageStats.EQUIPMENT)
	for enemy in enemies_within(global_position, stats["radius"]):
		if not enemy is BossBody:
			fx.poison(enemy, float(stats["poison"]), stats["poison_secs"], 0.0, owner_player, false,
				"plague", 0.0, 1, get_instance_id())
	DamageStats.pop()


func ghost_setup() -> Dictionary:
	return {"by": _reviver_name()}


func apply_ghost_setup(setup: Dictionary) -> void:
	_owner_name = str(setup.get("by", ""))


func _reviver_name() -> String:
	if ghost:
		return _owner_name
	if is_instance_valid(owner_player):
		return owner_player.display_name()
	return ""


func _tick(delta: float) -> void:
	_pulse += delta
	if stats.has("throw"):
		if not ghost:
			global_position = _from.lerp(_to, minf(_age / FLIGHT_TIME, 1.0))
		z_index = 15 if _in_the_air() else 0
		if _in_the_air():
			queue_redraw()
			return
	if stats.has("poison"):
		_poison(delta)
	var radius: float = stats["radius"]
	for player: Node2D in get_tree().get_nodes_in_group("all_players"):
		var inside := global_position.distance_to(player.global_position) <= radius
		if inside and player.is_dead():
			_stop_healing(player)
			if not _revived.has(player) and player.game and player.game.can_revive(player):
				_revived[player] = true
				player.game.revive_player(player, _reviver_name(),
					null if ghost else credit())
			continue
		if not inside or player.is_dead() or player.health >= player.max_health:
			_stop_healing(player)
			continue
		_inside[player] = _inside.get(player, 0.0) + delta
		player.set_healing(self, true)
		if _inside[player] >= stats["heal_time"]:
			_inside[player] = 0.0
			player.heal(1, null if ghost else credit())
			if player.health >= player.max_health:
				_stop_healing(player)
	queue_redraw()


func _stop_healing(player: Node) -> void:
	if _inside.has(player):
		_inside.erase(player)
		player.set_healing(self, false)


func _color() -> Color:
	return PLAGUE_COLOR if stats.has("poison") else COLOR


func _draw_flight() -> void:
	var t := minf(_age / FLIGHT_TIME, 1.0)
	draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(0, -ARC_HEIGHT * 4.0 * t * (1.0 - t)).round(),
		int(t * TOSS_TURNS) * PI / 2.0)
	draw_centered(TOSS_ART)
	draw_set_transform(Vector2.ZERO, 0.0)


func _draw() -> void:
	if _in_the_air():
		_draw_flight()
		return
	var radius: float = stats.get("radius", 0.0)
	var fill := _color()
	fill.a = 0.13 + 0.04 * sin(_pulse * 3.0)
	draw_circle(Vector2.ZERO, radius, fill)
	var edge := _color()
	edge.a = 0.7
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, edge, 1.0)
	_draw_emitter()
	draw_time_ring(radius - 3.0, Color(1, 1, 1, 0.6), 1.0)


## Whole pixels, so the art stays crisp.
func _draw_emitter() -> void:
	draw_texture(PLAGUE_CORE if stats.has("poison") else CORE, LENS_AT - LENS_IN_CORE)
	var bob := roundf(sin(_pulse * 2.2) * CROSS_BOB)
	var cross_at := LENS_AT + Vector2(0, -CROSS_LIFT + bob)
	var beam := Color(_color(), 0.4 + 0.08 * sin(_pulse * 3.0))
	var clear := Color(_color(), 0.0)
	draw_polygon(PackedVector2Array([LENS_AT + Vector2(-3, -1), LENS_AT + Vector2(3, -1),
			cross_at + Vector2(2, 0), cross_at + Vector2(-2, 0)]),
		PackedColorArray([beam, beam, clear, clear]))
	for i in SPARKS:
		var t := fmod(_pulse / SPARK_LIFE + float(i) / SPARKS, 1.0)
		var lap := floorf(_pulse / SPARK_LIFE + float(i) / SPARKS)
		var side := sin(lap * 2.39 + i * 1.7) * SPARK_SPREAD
		var at := (LENS_AT + Vector2(side, -t * SPARK_RISE)).round()
		var c := Color(SPARK_COLOR, minf(sin(t * PI) * 1.4, 1.0))
		draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), c)
		draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 3)), c)
	draw_centered(PLAGUE_CROSS if stats.has("poison") else CROSS, cross_at, Color(1, 1, 1, 0.9 + 0.1 * sin(_pulse * 3.0)))
