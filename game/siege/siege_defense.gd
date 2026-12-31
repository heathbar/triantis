extends "res://game/siege/siege_structure.gd"

const SiegeDefenses := preload("res://game/siege/siege_defenses.gd")
const ActTheme := preload("res://game/visuals/act_theme.gd")
const SiegePlate := preload("res://game/siege/siege_plate.gd")
const ART := "res://assets/siege/%s.png"
# How far up from a frame's bottom edge the middle of the plate is (BELOW in
# pixel-art/siege/defense_common.py).
const GROUND := 32.0
const TRAP_JAMMED := 3.0
const GHOST_ALPHA := 0.5
const APPEAR_TIME := 0.35
const APPEAR_COLOR := Color(0.8, 1.0, 1.0)
const HURT_TINT := Color(1.0, 0.5, 0.45)
const JAMMED_TINT := Color(0.5, 0.5, 0.55)
const TRAP_Z := -2

static var _sheets := {}

var item := {}
var level := 1
var builder: Node
var squad := 0
var plate: Node
var spent := 0
var paid := {}
var damage_done := 0.0
var phase_paid := {}  # Apart from `paid`: selling in the same build phase refunds all of it.
var rubble := false
var power := 1.0
var ghost := false

var _cooldown := 0.0
var _jammed := 0.0
var _appear := 0.0
var _under: Layer
var _over: Layer


class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func setup(defense: Dictionary, by: Node, squad_index: int, engineering: float) -> void:
	item = defense
	kind = defense["id"]
	builder = by
	squad = squad_index
	solid = defense["solid"]
	size = Vector2.ONE * SiegeTuning.FOOTPRINT
	power = SiegeDefenses.engineering_power(engineering)
	_apply_level()
	_cooldown = randf() * float(defense.get("interval", 1.0))


func _ready() -> void:
	z_index = 0 if solid else TRAP_Z
	_under = _layer(-1, _draw_under)
	_over = _layer(12, _draw_over)
	if ghost:
		collision_layer = 0
		collision_mask = 0
		modulate.a = GHOST_ALPHA
		set_physics_process(false)
		return
	super()
	add_to_group("siege_defenses")
	if not solid:
		remove_from_group("blast_takers")
	appear()


func _layer(z: int, paint: Callable) -> Layer:
	var layer := Layer.new()
	layer.paint = paint
	layer.z_index = z
	add_child(layer)
	return layer


func appear() -> void:
	_appear = APPEAR_TIME
	modulate.a = GHOST_ALPHA


func _apply_level() -> void:
	max_hp = maxi(_full_hp(), 1)
	restore()


func _full_hp() -> int:
	return roundi(float(item.get("hp", 0)) * pow(SiegeDefenses.level_hp, level - 1) * power)


# Its damage counts as whoever paid the most for it: damage earns build
# points, so one cheap upgrade mustn't take over a teammate's tower.
func add_payment(by: Node, price: int, fresh: int) -> void:
	spent += price
	paid[by] = paid.get(by, 0) + price
	phase_paid[by] = phase_paid.get(by, 0) + fresh
	if paid[by] > paid.get(builder, 0):
		builder = by


func upgrade(engineering: float) -> void:
	level = mini(level + 1, SiegeDefenses.MAX_LEVEL)
	power = maxf(power, SiegeDefenses.engineering_power(engineering))
	_apply_level()
	_relight()


func _relight() -> void:
	if plate:
		plate.queue_redraw()


func start_build_phase() -> void:
	phase_paid.clear()


func strength(base: float) -> float:
	var wave_mult := 1.0
	if game and game.has_method("wave_enemy_health"):
		wave_mult = SiegeDefenses.wave_damage(game.wave_enemy_health())
	return base * pow(SiegeDefenses.level_damage, level - 1) * power * wave_mult


# For seconds and shoves: unlike damage they don't grow with the wave.
func effect(base: float) -> float:
	return base * pow(SiegeDefenses.level_effect, level - 1) * clampf(power, 0.75, 1.5)


func stat(key: String) -> float:
	return float(item.get(key, 0.0))


func missing_share() -> float:
	if rubble:
		return 1.0
	return 1.0 - float(hp) / max_hp if solid else 0.0


func set_rubble(on: bool) -> void:
	rubble = on
	collision_layer = 0 if on or not solid else PhysicsLayers.BARRICADES
	z_index = TRAP_Z if on or not solid else 0
	_relight()
	if on:
		remove_from_group("siege_structures")
		add_to_group("siege_rubble")
	else:
		add_to_group("siege_structures")
		remove_from_group("siege_rubble")
		hp = max_hp
		appear()


func is_dead() -> bool:
	return rubble or (solid and hp <= 0)


func _tick(delta: float) -> void:
	if _appear > 0.0:
		_appear = maxf(_appear - delta, 0.0)
		modulate.a = lerpf(1.0, GHOST_ALPHA, _appear / APPEAR_TIME)
	_under.queue_redraw()
	_over.queue_redraw()
	if rubble:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_jammed = maxf(_jammed - delta, 0.0)
	_animate(delta)
	if game and game.is_wave_running():
		_act(delta)


func _animate(_delta: float) -> void:
	pass


func _act(_delta: float) -> void:
	pass


func _ready_again() -> bool:
	return _cooldown == 0.0 and _jammed == 0.0


func _credit() -> Node:
	return builder if is_instance_valid(builder) else null


func _damage(base := stat("damage")) -> int:
	return maxi(roundi(strength(base)), 1)


func deals_damage() -> bool:
	return item.has("damage") or item.has("burns")


func _hurt(enemy: Enemy, amount: int, push := Vector2.ZERO) -> void:
	DamageStats.push(DamageStats.EQUIPMENT, self)
	enemy.take_damage(amount, _credit(), push)
	DamageStats.pop()


func _dose(enemy: Enemy, dot: Dictionary, dot_kind: String) -> void:
	DamageStats.push(DamageStats.EQUIPMENT, self)
	game.class_mod_fx.poison(enemy, strength(dot["dps"]), dot["secs"], 0.0, _credit(), false, dot_kind, 0.0,
		dot["stacks"])
	DamageStats.pop()


func _touching() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for body in _hurtbox.get_overlapping_bodies():
		if body is Enemy and not body.is_dead():
			out.append(body)
	return out


func _standing_on() -> Array[Enemy]:
	var area := rect().grow(4.0)
	var out: Array[Enemy] = []
	for enemy: Enemy in game.crowd.within(global_position, area.size.x):
		if area.has_point(enemy.global_position):
			out.append(enemy)
	return out


func _jammed_by(enemies: Array[Enemy]) -> bool:
	for enemy in enemies:
		if game.jams_traps(enemy):
			_jammed = TRAP_JAMMED
	return _jammed > 0.0


# At their pace a slow shot or a shell only ever lands behind them. (Capped,
# or a shove would send the shot far off.)
func _ahead(enemy: Enemy, seconds: float) -> Vector2:
	var at := enemy.global_position + enemy.velocity.limit_length(enemy.speed) * seconds
	return at if game.map.is_floor_at(at) else enemy.global_position


# Light enemies would otherwise fly right out of the lane.
func _shove(enemy: Enemy, push: Vector2) -> void:
	enemy.apply_knockback(push * minf(enemy.mass, 1.0))


# --- Drawing ---------------------------------------------------------------------------

func _frame() -> int:
	return 0


func _art_name() -> String:
	return item.get("art", kind)


static func sheet(art: String) -> Texture2D:
	if not _sheets.has(art):
		_sheets[art] = load(ART % art.replace("_", "-"))
	return _sheets[art]


# A sheet's frames are side by side, with their shadows in a row below.
static func draw_art(canvas: CanvasItem, art: String, frames: int, frame: int, at: Vector2, tint := Color.WHITE,
		shadow := false) -> void:
	var texture := sheet(art)
	var cell := texture.get_size() / Vector2(frames, 2)
	canvas.draw_texture_rect_region(texture, Rect2(at - Vector2(cell.x / 2.0, cell.y - GROUND), cell),
		Rect2(Vector2(frame * cell.x, cell.y if shadow else 0.0), cell), tint)


func _frames() -> int:
	return int(item.get("frames", 1))


func _tint() -> Color:
	if _flash > 0.0:
		return HURT_TINT
	return JAMMED_TINT if _jammed > 0.0 else Color.WHITE


func _draw() -> void:
	if rubble:
		draw_art(self, "rubble", 1, 0, Vector2.ZERO)
		return
	draw_art(self, _art_name(), _frames(), _frame(), Vector2.ZERO, _tint())
	if _appear > 0.0:
		var half := size / 2.0
		var y := lerpf(-half.y - 10.0, half.y, _appear / APPEAR_TIME)
		draw_rect(Rect2(-half.x, y, size.x, half.y - y), Color(APPEAR_COLOR, 0.25 * _appear / APPEAR_TIME))
		draw_rect(Rect2(-half.x - 1.0, y, size.x + 2.0, 1.0), APPEAR_COLOR)


func _draw_under(canvas: CanvasItem) -> void:
	var ink := ActTheme.shadow_ink()
	if rubble:
		draw_art(canvas, "rubble", 1, 0, Vector2.ZERO, ink, true)
		return
	draw_art(canvas, _art_name(), _frames(), _frame(), Vector2.ZERO, ink, true)
	if not ghost:
		SiegePlate.draw_level_light(canvas, level)


func _draw_over(canvas: CanvasItem) -> void:
	if solid and not ghost and not rubble:
		_draw_hp_bar(canvas)
