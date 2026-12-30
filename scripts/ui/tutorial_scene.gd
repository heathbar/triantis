extends Node2D
## The moving picture on one of the tutorial's cards
## (scripts/tutorial/lesson_card.gd): a tiny scripted scene in world pixels,
## drawn with the game's own art (player skins and guns, meadow enemies,
## walls, fences, turrets, explosions) and shown through a SubViewport scaled
## up like the game's pixel-art view.
##
## `kind` picks the scene (set it before adding the node). Nothing here
## touches the real game: no physics, no damage, no sound. Enemies, shots,
## pickups and effects are plain dictionaries moved by hand each frame, and
## scenes that tell a little story loop every LOOPS[kind] seconds.

const PlayerSprite := preload("res://scripts/player/player_sprite.gd")
const PlayerGun := preload("res://scripts/player/player_gun.gd")
const PlayerSkins := preload("res://scripts/player/player_skins.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const Equipment := preload("res://scripts/equipment.gd")
const BraidPrompt := preload("res://scripts/braid/braid_prompt.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const ResourceIcon := preload("res://scripts/ui/resource_icon.gd")
const ExplosionArt := preload("res://scripts/explosion_art.gd")
const TargetMarker := preload("res://scripts/target_marker.gd")
const Revives := preload("res://scripts/player/revives.gd")
const BraidShopBuilding := preload("res://scripts/braid/braid_shop_building.gd")

## The picture, in world pixels (the card shows it at STAGE_SCALE x).
const SIZE := Vector2i(350, 143)

const GRASS := preload("res://assets/meadow/environment/background-1.png")
const WALL := preload("res://assets/meadow/environment/wall-1a.png")
const FENCE := preload("res://assets/meadow/environment/fence-1.png")
const CROWN := preload("res://assets/ui/elite_crown.png")
const WRENCH := preload("res://assets/ui/wrench_32x32.png")
const TurretArt := preload("res://scripts/equipment/turret_art.gd")
const MountedTurretArt := preload("res://scripts/braid/mounted_turret_art.gd")
const GRUNT_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/grunt-1a.png"),
	preload("res://assets/meadow/enemies/grunt-1b.png"),
	preload("res://assets/meadow/enemies/grunt-1c.png"),
	preload("res://assets/meadow/enemies/grunt-1d.png"),
	preload("res://assets/meadow/enemies/grunt-1e.png"),
	preload("res://assets/meadow/enemies/grunt-1f.png"),
]
const RUNNER_FRAMES: Array[Texture2D] = [
	preload("res://assets/meadow/enemies/runner-1a.png"),
	preload("res://assets/meadow/enemies/runner-1b.png"),
	preload("res://assets/meadow/enemies/runner-1c.png"),
	preload("res://assets/meadow/enemies/runner-1d.png"),
	preload("res://assets/meadow/enemies/runner-1e.png"),
	preload("res://assets/meadow/enemies/runner-1f.png"),
]
const ENEMY_FRAME_TIME := 0.09
const HIT_FLASH := Color(1.0, 0.35, 0.35)
const SHOT_COLOR := Color(1.0, 0.95, 0.7)
const OTHER_SQUAD_SHOT := Color(0.75, 0.9, 1.0)
const TEXT := Color(1, 1, 1)
const OUTLINE := Color(0, 0, 0, 0.85)
## The lanes scenes: walls along the top and bottom, and a wall between two
## lanes with a fence in it (in "turret", a gun port instead).
const TOP_WALL := Rect2(0, 0, 350, 12)
const BOTTOM_WALL := Rect2(0, 131, 350, 12)
const MID_WALL := Rect2(0, 60, 350, 26)
const FENCE_X := 150.0
const FENCE_TILES := 2
const PORT_X := 175.0
const TWO_LANES := ["fences", "turret", "airstrike"]
## Inside of the top lane and the bottom lane.
const TOP_LANE := Rect2(0, 12, 350, 48)
const BOTTOM_LANE := Rect2(0, 86, 350, 45)
## Seconds before a story scene starts over.
const LOOPS := {
	"revive": 6.5,
	"equipment": 8.0,
	"airstrike": 8.5,
	"fences": 9.0,
	"turret": 9.0,
	"checkpoint": 5.5,
	"tide": 11.0,
}
## "checkpoint": the shop, and when everyone's on its mat and going in.
const SHOP := Rect2(238, 0, 112, 143)
const ON_MAT := 2.2
const GOING_IN := 3.4

var kind := "move"
## "cheer": who's in it, [class id, skin] each. Set it before adding the node.
var cast: Array = []

var _t := 0.0
var _actors := Node2D.new()
var _over := Node2D.new()
var _rng := RandomNumberGenerator.new()
## {"node", "sprite", "gun", "aim"} per player in the scene.
var _players: Array[Dictionary] = []
## Enemies, shots and drops (Dictionaries; untyped so filter() can refill them).
var _enemies: Array = []
var _shots: Array = []
var _dots: Array = []
## Little white rings where enemies died: {"pos", "age"}.
var _puffs: Array = []
## Airstrike bombs: {"pos", "age"} (age < 0: still falling, marker shown).
var _bombs: Array = []
## Floating words ("+1", "-1/2"...): {"pos", "text", "age", "color"}.
var _pops: Array = []
## "cheer": {"pos", "fall" (px/s), "sway" (phase), "color"}.
var _confetti: Array = []
var _spawn_clock := 0.0
var _spawned := 0
## Resources scene: which pass across the field it's on.
var _pass := -1
var _slash_age := 9.0
var _slash_angle := 0.0
var _collected := 0
## Equipment scene: the turret out (age, or -1), its aim, and its fire clock.
var _turret_age := -1.0
var _turret_pos := Vector2.ZERO
var _turret_aim := 0.0
var _turret_clock := 0.0
## Turret scene: the mounted gun's aim.
var _mount_aim := PI / 2.0
var _mount_flash := 0.0
## Which barrel fired last (-1 or 1): they take turns.
var _mount_side := 1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rng.seed = hash(kind)
	_actors.y_sort_enabled = true
	add_child(_actors)
	add_child(_over)
	_over.draw.connect(_draw_over)
	if kind == "checkpoint":
		var shop := BraidShopBuilding.new()
		shop.position = SHOP.position
		shop.size = SHOP.size
		add_child(shop)
		move_child(shop, 0)
		shop.z_index = 0  # (over our grass)
	_setup()


func _setup() -> void:
	for p in _players:
		p["node"].queue_free()
	_players.clear()
	_enemies.clear()
	_shots.clear()
	_dots.clear()
	_puffs.clear()
	_bombs.clear()
	_pops.clear()
	_spawn_clock = 0.0
	_spawned = 0
	_turret_age = -1.0
	match kind:
		"move":
			_add_player("soldier", 0, Vector2(175, 72))
			_spawn_enemy(Vector2(330, 30), "grunt", 3, 28.0)
			_spawn_enemy(Vector2(20, 120), "grunt", 3, 24.0)
		"shoot":
			_add_player("soldier", 1, Vector2(110, 72))
		"swing":
			_add_player("brawler", 9, Vector2(175, 72))
		"resources":
			_add_player("scavenger", 2, Vector2(-20, 72))
		"equipment":
			_add_player("engineer", 3, Vector2(100, 72))
		"revive":
			_add_player("medic", 4, Vector2(30, 76))
			_add_player("soldier", 0, Vector2(205, 80))
			_down(_players[1], true)
		"tide":
			_add_player("soldier", 0, Vector2(70, 40))
			_add_player("mage", 5, Vector2(40, 100))
		"checkpoint":
			_add_player("soldier", 0, Vector2(-20, 60))
			_add_player("medic", 4, Vector2(-44, 88))
		"fences":
			_add_player("sniper", 6, Vector2(178, 46))
			_add_player("duelist", 7, Vector2(60, 110))
		"turret":
			_add_player("engineer", 3, Vector2(100, 30))
			_add_player("duelist", 7, Vector2(60, 110))
		"cheer":
			for i in cast.size():
				_add_player(cast[i][0], cast[i][1], Vector2(175 + (i - (cast.size() - 1) / 2.0) * 52.0, 84))
		"airstrike":
			_add_player("tank", 8, Vector2(40, 36))
			for i in 6:
				_spawn_enemy(Vector2(200 + i * 28, BOTTOM_LANE.get_center().y + (i % 2) * 14 - 7),
					"grunt", 99, 10.0, BOTTOM_LANE)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	if LOOPS.has(kind) and _t >= LOOPS[kind]:
		_t = 0.0
		_setup()
	match kind:
		"move": _step_move(delta)
		"shoot": _step_shoot(delta)
		"swing": _step_swing(delta)
		"resources": _step_resources(delta)
		"equipment": _step_equipment(delta)
		"revive": _step_revive(delta)
		"tide": _step_tide(delta)
		"fences": _step_fences(delta)
		"turret": _step_turret(delta)
		"airstrike": _step_airstrike(delta)
		"checkpoint": _step_checkpoint(delta)
		"cheer": _step_cheer(delta)
	_step_shots(delta)
	_step_dots(delta)
	for list in [_puffs, _pops]:
		for i in range(list.size() - 1, -1, -1):
			list[i]["age"] += delta
			if list[i]["age"] > 0.9:
				list.remove_at(i)
	_slash_age += delta
	queue_redraw()
	_over.queue_redraw()


# --- The scenes -----------------------------------------------------------------

## Running a loop round the field, two beetles chasing.
func _step_move(delta: float) -> void:
	var p := _players[0]
	var centre := Vector2(175, 72)
	var at := centre + Vector2(115.0 * sin(_t * 0.8), 42.0 * sin(_t * 1.6))
	var vel := Vector2(115.0 * 0.8 * cos(_t * 0.8), 42.0 * 1.6 * cos(_t * 1.6))
	p["node"].position = at.round()
	_aim(p, vel.angle())
	for e in _enemies:
		e["goal"] = at if e["pos"].distance_to(at) > 20.0 else e["pos"]
	_step_enemies(delta)


## Standing ground: beetles come in from the right and get shot.
func _step_shoot(delta: float) -> void:
	var p := _players[0]
	var at := Vector2(110, 72 + 22.0 * sin(_t * 0.7))
	p["node"].position = at.round()
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 0.8
		_spawn_enemy(Vector2(SIZE.x + 12, _rng.randf_range(24, 120)), "grunt", 3, 24.0)
	for e in _enemies:
		e["goal"] = at
	_step_enemies(delta)
	_fight(p, delta)


## Letting them come: whatever gets close, from either side, gets the bat.
func _step_swing(delta: float) -> void:
	var p := _players[0]
	var at := Vector2(175 + 14.0 * sin(_t * 0.6), 72 + 10.0 * sin(_t * 0.9))
	p["node"].position = at.round()
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 1.0
		_spawned += 1
		var runner := _spawned % 3 == 0
		_spawn_enemy(Vector2(-12.0 if _spawned % 2 == 0 else SIZE.x + 12.0, _rng.randf_range(40, 104)),
			"runner" if runner else "grunt", 1, 70.0 if runner else 42.0)
	for e in _enemies:
		e["goal"] = at
	_step_enemies(delta)
	p["melee"] -= delta
	var target := _nearest(at, 110.0)
	if target.is_empty():
		return
	var angle: float = (target["pos"] - at).angle()
	if _slash_age > 0.2:
		_aim(p, lerp_angle(p["aim"], angle, minf(1.0, delta * 14.0)))
	if at.distance_to(target["pos"]) < 30.0 and p["melee"] <= 0.0:
		p["melee"] = 0.45
		_slash_age = 0.0
		_slash_angle = angle
		_aim(p, angle)
		for e in _enemies:
			var off: Vector2 = e["pos"] - at
			if off.length() < 38.0 and absf(angle_difference(off.angle(), angle)) < 1.2:
				_hurt(e, 3)
		_enemies = _enemies.filter(func(e): return e["hp"] > 0)


## Walking through a field of drops: the magnet pulls the near ones in.
func _step_resources(_delta: float) -> void:
	var p := _players[0]
	var x := -20.0 + fmod(_t, 9.0) * 45.0
	if int(_t / 9.0) != _pass:
		_pass = int(_t / 9.0)
		_dots.clear()
		_scatter_dots()
	var at := Vector2(x, 72 + 26.0 * sin(_t * 1.3))
	p["node"].position = at.round()
	_aim(p, Vector2(1, 1.3 * 26.0 / 45.0 * cos(_t * 1.3)).angle())


## Equipment: the Engineer drops a turret (LT), it fights for a while, and
## the disc in the corner fills back up while it recharges.
func _step_equipment(delta: float) -> void:
	var p := _players[0]
	var at := Vector2(100, 72 + 14.0 * sin(_t * 0.9))
	p["node"].position = at.round()
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 0.55
		_spawn_enemy(Vector2(SIZE.x + 12, _rng.randf_range(22, 122)), "grunt", 4, 26.0)
	for e in _enemies:
		e["goal"] = at
	_step_enemies(delta)
	_fight(p, delta)
	# Used at 0.6 s; out for 4 s; recharges for 6 s from the use.
	if _turret_age < 0.0 and _t >= 0.6 and _t < 1.0:
		_turret_age = 0.0
		_turret_pos = at + Vector2(26, -16)
		_pops.append({"pos": at + Vector2(0, -20), "text": "LT", "age": 0.0, "color": Equipment.COLOR})
	if _turret_age >= 0.0:
		_turret_age += delta
		if _turret_age > 4.0:
			_turret_age = -1.0
			_puffs.append({"pos": _turret_pos, "age": 0.0})
		else:
			var target := _nearest(_turret_pos, 150.0)
			if not target.is_empty():
				_turret_aim = lerp_angle(_turret_aim, (target["pos"] - _turret_pos).angle(), minf(1.0, delta * 12.0))
				_turret_clock -= delta
				if _turret_clock <= 0.0:
					_turret_clock = 0.12
					var dir := Vector2.from_angle(_turret_aim)
					_fire(_turret_pos + TurretArt.muzzle(_turret_aim), dir, 360.0)


## Reviving: the Medic runs over to the knocked-out Soldier and holds X.
func _step_revive(_delta: float) -> void:
	var medic := _players[0]
	var downed := _players[1]
	var down_at: Vector2 = downed["node"].position
	var stop := down_at + Vector2(-16, -2)
	if _t < 2.0:
		medic["node"].position = Vector2(30, 76).lerp(stop, smoothstep(0.0, 1.0, _t / 2.0)).round()
		_aim(medic, 0.0)
	elif _t >= 2.0 + Revives.HOLD and downed["sprite"].dimmed:
		_down(downed, false)
		downed["sprite"].flash(Color(0.45, 1.0, 0.55), 0.1, 0.4)
		_pops.append({"pos": down_at + Vector2(0, -22), "text": "+1 heart", "age": 0.0,
			"color": Color(0.45, 1.0, 0.55)})
	if _t > 4.2:
		var k := (_t - 4.2) * 40.0
		medic["node"].position = (stop + Vector2(k, -k * 0.3)).round()
		downed["node"].position = (Vector2(205, 80) + Vector2(k, k * 0.2)).round()
		_aim(medic, -0.3)
		_aim(downed, 0.2)


## The tide rolls in from the left; the squad keeps ahead of it, fighting.
## The Mage stops too long and gets burned.
func _step_tide(delta: float) -> void:
	var front := _tide_front()
	var lead := _players[0]
	var lagger := _players[1]
	lead["node"].position = Vector2(front + 75.0, 40 + 8.0 * sin(_t)).round()
	# The Mage keeps up, then stands and fights while the tide catches up.
	var lag_x := front + 45.0
	if _t > 4.0 and _t < 7.0:
		lag_x = front + 45.0 - (_t - 4.0) * 16.0
	elif _t >= 7.0:
		lag_x = front + 45.0 - maxf(0.0, 48.0 - (_t - 7.0) * 60.0)
	lagger["node"].position = Vector2(lag_x, 100 + 6.0 * sin(_t * 1.3)).round()
	if lag_x - front < 8.0:
		if fmod(_t, 0.5) < delta:
			lagger["sprite"].flash(Color(1, 0.2, 0.2), 0.05, 0.3)
			_pops.append({"pos": lagger["node"].position + Vector2(0, -20), "text": "-1/2",
				"age": 0.0, "color": Color(1.0, 0.45, 0.4)})
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 0.7
		_spawn_enemy(Vector2(SIZE.x + 12, _rng.randf_range(24, 120)), "grunt", 2, 26.0,
			Rect2(-50, 14, 500, 115))
	for e in _enemies:
		e["goal"] = lead["node"].position if e["pos"].y < 72 else lagger["node"].position
		# The tide swallows them.
		if e["pos"].x < front:
			e["hp"] = 0
	_enemies = _enemies.filter(func(e): return e["hp"] > 0)
	_step_enemies(delta)
	_fight(lead, delta)
	_fight(lagger, delta)


## Two lanes: our Sniper shoots through the fence, helping the other squad's
## Duelist below.
func _step_fences(delta: float) -> void:
	_step_other_squad(_players[1], delta)
	_fight(_players[0], delta, 0.45, SHOT_COLOR,
		Rect2(100, BOTTOM_LANE.position.y, 170, BOTTOM_LANE.size.y))


## The other squad's player in the lane below, fighting off a crowd.
func _step_other_squad(other: Dictionary, delta: float) -> void:
	other["node"].position = Vector2(60 + 12.0 * sin(_t * 0.8), 108 + 8.0 * sin(_t * 1.1)).round()
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 0.6
		_spawn_enemy(Vector2(SIZE.x + 12, _rng.randf_range(BOTTOM_LANE.position.y + 8, BOTTOM_LANE.end.y - 8)),
			"grunt", 3, 22.0, BOTTOM_LANE.grow(-6))
	for e in _enemies:
		e["goal"] = other["node"].position
	_step_enemies(delta)
	_fight(other, delta, 0.35, OTHER_SQUAD_SHOT)


## Our Engineer mans the gun port's turret and sweeps the lane below.
func _step_turret(delta: float) -> void:
	var gunner := _players[0]
	_step_other_squad(_players[1], delta)
	# Walks to the seat, presses X, and is on the gun from 1.5 s.
	var seat := Vector2(PORT_X, MID_WALL.position.y - 14)
	if _t < 1.0:
		gunner["node"].position = Vector2(100, 30).lerp(seat, _t).round()
		_aim(gunner, 0.4)
	else:
		gunner["node"].position = seat
		gunner["gun"].visible = _t < 1.5
	if _t >= 1.5:
		var port := Vector2(PORT_X, MID_WALL.get_center().y)
		var target := _nearest(port, 220.0, BOTTOM_LANE)
		if not target.is_empty():
			var want := clampf((target["pos"] - port).angle(), 0.05, PI - 0.05)
			_mount_aim = lerp_angle(_mount_aim, want, minf(1.0, delta * 8.0))
			_turret_clock -= delta
			if _turret_clock <= 0.0:
				_turret_clock = 0.1
				_mount_flash = 0.05
				var dir := Vector2.from_angle(_mount_aim)
				_mount_side = -_mount_side
				_fire(port + MountedTurretArt.muzzle(_mount_aim, _mount_side), dir, 380.0)
	_mount_flash -= delta


## An airstrike pad: the Tank stands on it, holds X, and bombs carpet the
## lane across the fence; then the pad recharges.
func _step_airstrike(delta: float) -> void:
	var p := _players[0]
	var pad := _pad_position()
	if _t < 1.6:
		p["node"].position = Vector2(40, 36).lerp(pad, smoothstep(0.0, 1.0, _t / 1.6)).round()
		_aim(p, 0.3)
	var strike_at := 1.6 + BraidTuning.FAVOUR_HOLD + 0.2
	if _t >= strike_at and _bombs.is_empty() and _t < strike_at + 0.1:
		var rows := [BOTTOM_LANE.position.y + 12, BOTTOM_LANE.end.y - 12]
		for i in 9:
			for j in rows.size():
				var x := 170.0 + i * 20.0 + j * 10.0
				_bombs.append({"pos": Vector2(x, rows[j] + _rng.randf_range(-3, 3)), "age": -0.5 - i * 0.12})
	for b in _bombs:
		var was_falling: bool = b["age"] < 0.0
		b["age"] += delta
		if was_falling and b["age"] >= 0.0:
			for e in _enemies:
				if e["pos"].distance_to(b["pos"]) < 22.0:
					e["hp"] = 0
	for e in _enemies:
		if e["hp"] <= 0:
			_puffs.append({"pos": e["pos"], "age": 0.0})
	_enemies = _enemies.filter(func(e): return e["hp"] > 0)
	for e in _enemies:
		e["goal"] = e["pos"] + Vector2(-10, 0)
	_step_enemies(delta)
	if _t > 6.0:
		p["node"].position = (pad + Vector2((_t - 6.0) * 30.0, 0)).round()
		_aim(p, 0.0)


## The end of a chapter: the squad steps on the mat, the shop opens, and in
## they go.
func _step_checkpoint(_delta: float) -> void:
	var door := Vector2(SHOP.position.x + 4.0, SHOP.get_center().y)
	for i in _players.size():
		var p := _players[i]
		var from := Vector2(-20 - i * 24, 60 + i * 28)
		var mat := Vector2(SHOP.position.x - 28.0, 60 + i * 24)
		var node: Node2D = p["node"]
		if _t < ON_MAT:
			node.position = from.lerp(mat, smoothstep(0.0, 1.0, _t / ON_MAT)).round()
		else:
			node.position = mat.lerp(door, smoothstep(0.0, 1.0, (_t - GOING_IN - i * 0.25) / 0.5)).round()
		node.modulate.a = 1.0 - smoothstep(0.35, 0.6, _t - GOING_IN - i * 0.25)
		_aim(p, 0.0)
	if _t >= ON_MAT and _pops.is_empty() and _t < ON_MAT + 0.1:
		_pops.append({"pos": Vector2(150, 34), "text": "SHOP OPEN", "age": 0.0,
			"color": Color(0.45, 0.95, 0.45)})


## Everyone who's just finished, hopping about under falling confetti.
func _step_cheer(delta: float) -> void:
	for i in _players.size():
		var p := _players[i]
		var hop := absf(sin(_t * 5.0 + i * 1.1)) * 12.0
		p["node"].position = Vector2(p["node"].position.x, 84.0 - roundf(hop))
		_aim(p, 0.0 if fmod(_t + i * 0.4, 1.6) < 0.8 else PI)
	_spawn_clock -= delta
	if _spawn_clock <= 0.0:
		_spawn_clock = 0.05
		_confetti.append({"pos": Vector2(_rng.randf_range(0, SIZE.x), -4.0), "fall": _rng.randf_range(22.0, 44.0),
			"sway": _rng.randf() * TAU, "color": Color.from_hsv(_rng.randf(), 0.65, 1.0)})
	for bit in _confetti:
		bit["pos"] += Vector2(sin(_t * 3.0 + bit["sway"]) * 12.0, bit["fall"]) * delta
	_confetti = _confetti.filter(func(bit): return bit["pos"].y < SIZE.y + 4)


# --- Shared pieces ----------------------------------------------------------------

func _add_player(class_id: String, skin: int, at: Vector2) -> Dictionary:
	var body := Node2D.new()
	body.position = at
	var sprite := PlayerSprite.new()
	sprite.skin = skin % PlayerSkins.count()
	sprite.armor_color = class_color(class_id)
	body.add_child(sprite)
	var gun := PlayerGun.new()
	gun.show_gun_id(CharacterClasses.CLASSES[class_id]["gun"])
	body.add_child(gun)
	_actors.add_child(body)
	var p := {"node": body, "sprite": sprite, "gun": gun, "aim": 0.0, "fire": 0.0, "melee": 0.0}
	_aim(p, 0.0)
	_players.append(p)
	return p


## The colour Global.CHARACTERS gives class `class_id`.
static func class_color(class_id: String) -> Color:
	for c in Global.CHARACTERS:
		if c["class"] == class_id:
			return c["color"]
	return Color.WHITE


func _aim(p: Dictionary, angle: float) -> void:
	p["aim"] = angle
	p["sprite"].face(angle)
	p["gun"].aim(angle)


func _down(p: Dictionary, down: bool) -> void:
	p["sprite"].dimmed = down
	p["gun"].set_dimmed(down)


func _muzzle(p: Dictionary) -> Vector2:
	return p["node"].position + p["gun"].muzzle(Vector2.from_angle(p["aim"]))


func _spawn_enemy(at: Vector2, enemy_kind: String, hp: int, speed: float, bounds := Rect2()) -> void:
	_enemies.append({"pos": at, "goal": at, "kind": enemy_kind, "hp": hp, "speed": speed,
		"flash": 0.0, "anim": _rng.randf() * 1.0, "face": -1.0, "bounds": bounds})


func _step_enemies(delta: float) -> void:
	for e in _enemies:
		var to: Vector2 = e["goal"] - e["pos"]
		if to.length() > 1.0:
			var step: Vector2 = to.normalized() * minf(to.length(), e["speed"] * delta)
			e["pos"] += step
			e["anim"] += delta
			if absf(step.x) > 0.01:
				e["face"] = signf(step.x)
		var bounds: Rect2 = e["bounds"]
		if bounds.has_area():
			e["pos"] = e["pos"].clamp(bounds.position, bounds.end)
		e["flash"] -= delta


## The nearest enemy within `reach` of `from` (in `inside`, if given), or {}.
func _nearest(from: Vector2, reach: float, inside := Rect2()) -> Dictionary:
	var best := {}
	var best_d := reach
	for e in _enemies:
		if inside.has_area() and not inside.has_point(e["pos"]):
			continue
		if e["pos"].x > SIZE.x + 4:
			continue
		var d: float = from.distance_to(e["pos"])
		if d < best_d:
			best_d = d
			best = e
	return best


## Player `p` aims at the nearest enemy (in `inside`, if given) and shoots
## every `interval` seconds.
func _fight(p: Dictionary, delta: float, interval := 0.2, color := SHOT_COLOR,
		inside := Rect2()) -> void:
	var from: Vector2 = p["node"].position
	var target := _nearest(from, 230.0, inside)
	if target.is_empty():
		_aim(p, lerp_angle(p["aim"], 0.0, minf(1.0, delta * 4.0)))
		return
	var angle: float = (target["pos"] - from).angle()
	_aim(p, lerp_angle(p["aim"], angle, minf(1.0, delta * 14.0)))
	p["fire"] -= delta
	if p["fire"] <= 0.0:
		p["fire"] = interval
		_fire(_muzzle(p), Vector2.from_angle(p["aim"]), 260.0, color)


func _fire(from: Vector2, dir: Vector2, speed: float, color := SHOT_COLOR) -> void:
	_shots.append({"pos": from, "dir": dir, "speed": speed, "color": color})


func _step_shots(delta: float) -> void:
	var view := Rect2(Vector2(-20, -20), Vector2(SIZE) + Vector2(40, 40))
	for i in range(_shots.size() - 1, -1, -1):
		var s: Dictionary = _shots[i]
		s["pos"] += s["dir"] * s["speed"] * delta
		var hit := false
		for e in _enemies:
			if e["hp"] > 0 and e["pos"].distance_to(s["pos"]) < 8.0:
				_hurt(e, 1)
				hit = true
				break
		if hit or not view.has_point(s["pos"]) or _in_solid_wall(s["pos"]):
			_shots.remove_at(i)
	_enemies = _enemies.filter(func(e): return e["hp"] > 0)


## Shots stop at walls in the lanes scenes, but fly through the fence and
## the gun port.
func _in_solid_wall(at: Vector2) -> bool:
	if kind != "tide" and not kind in TWO_LANES:
		return false
	if TOP_WALL.has_point(at) or BOTTOM_WALL.has_point(at):
		return true
	if kind == "tide" or not MID_WALL.has_point(at):
		return false
	if kind == "turret":
		return absf(at.x - PORT_X) > 14.0
	return at.x < FENCE_X or at.x > FENCE_X + FENCE.get_width() * FENCE_TILES


func _hurt(e: Dictionary, amount: int) -> void:
	e["hp"] -= amount
	if e["hp"] > 0:
		e["flash"] = 0.12
		return
	_puffs.append({"pos": e["pos"], "age": 0.0})
	_dots.append({"pos": e["pos"], "speed": 0.0, "to": -1})


func _scatter_dots() -> void:
	for i in 26:
		_dots.append({"pos": Vector2(_rng.randf_range(30, 340), _rng.randf_range(18, 126)),
			"speed": 0.0, "to": -1})


## Drops fly to the first player whose magnet reaches them, speeding up, as
## in resource_pickup.gd.
func _step_dots(delta: float) -> void:
	for i in range(_dots.size() - 1, -1, -1):
		var d: Dictionary = _dots[i]
		if d["to"] < 0:
			for j in _players.size():
				if not _players[j]["sprite"].dimmed \
						and _players[j]["node"].position.distance_to(d["pos"]) < magnet_reach(j):
					d["to"] = j
					d["speed"] = 40.0
					break
			continue
		var target: Vector2 = _players[d["to"]]["node"].position
		d["speed"] += 500.0 * delta
		var to: Vector2 = target - d["pos"]
		if to.length() < 4.0 + d["speed"] * delta:
			_dots.remove_at(i)
			_collected += 1
		else:
			d["pos"] += to.normalized() * d["speed"] * delta


func magnet_reach(_player_index: int) -> float:
	return 50.0 if kind == "resources" else 36.0


func _tide_front() -> float:
	return -30.0 + _t * 14.0


func _pad_position() -> Vector2:
	return Vector2(FENCE_X - 18.0, MID_WALL.position.y - 16.0)


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	draw_texture_rect_region(GRASS, Rect2(Vector2.ZERO, SIZE), Rect2(Vector2(300, 200), SIZE))
	if kind == "tide" or kind in TWO_LANES:
		_draw_lanes()
	if kind == "airstrike":
		_draw_pad()
	if kind == "resources":
		var at: Vector2 = _players[0]["node"].position
		draw_circle(at, magnet_reach(0), Color(0.45, 0.75, 1.0, 0.12))
		draw_arc(at, magnet_reach(0), 0.0, TAU, 48, Color(0.55, 0.8, 1.0, 0.5), 1.0)
	for d in _dots:
		ResourceIcon.draw_dot(self, d["pos"].round(), 8.0)
	if kind == "equipment" and _turret_age >= 0.0:
		_draw_turret()
	for e in _enemies:
		_draw_enemy(e)
	for b in _bombs:
		if b["age"] < 0.0:
			TargetMarker.draw(self, b["pos"], 9.0, Color(1, 1, 1, 0.8), true)
	for s in _shots:
		draw_rect(Rect2(s["pos"].round() - Vector2(1, 1), Vector2(3, 3)), s["color"])


## Over the players: the tide, the wall's front, bubbles, rings, words, and
## the little controller hints.
func _draw_over() -> void:
	var c := _over
	if kind == "tide":
		_draw_tide(c)
	if kind == "turret":
		_draw_mount(c)
	for b in _bombs:
		if b["age"] >= 0.0:
			ExplosionArt.draw(c, b["pos"], b["age"], 26.0)
	for bit in _confetti:
		c.draw_rect(Rect2(bit["pos"].round(), Vector2(2, 3)), bit["color"])
	for p in _puffs:
		var k: float = p["age"] / 0.9
		c.draw_arc(p["pos"], 4.0 + k * 10.0, 0.0, TAU, 16, Color(1, 1, 1, (1.0 - k) * 0.8), 2.0)
	if _slash_age < 0.2 and not _players.is_empty():
		var from: Vector2 = _players[0]["node"].position + PlayerGun.SHOULDER
		var a := 1.0 - _slash_age / 0.2
		c.draw_arc(from, 20.0, _slash_angle - 1.1, _slash_angle + 1.1, 14, Color(1, 1, 1, a), 3.0)
	match kind:
		"move":
			var vel := Vector2(115.0 * 0.8 * cos(_t * 0.8), 42.0 * 1.6 * cos(_t * 1.6))
			_draw_stick(c, Vector2(22, SIZE.y - 22), vel.normalized(), "L")
		"shoot":
			var p := _players[0]
			var aiming := not _nearest(p["node"].position, 230.0).is_empty()
			_draw_stick(c, Vector2(SIZE.x - 22, SIZE.y - 22),
				Vector2.from_angle(p["aim"]) if aiming else Vector2.ZERO, "R")
		"swing":
			_draw_key(c, Vector2(SIZE.x - 22, SIZE.y - 18), "RT", _slash_age < 0.3)
		"resources":
			ResourceIcon.draw_dot(c, Vector2(14, 14), 8.0)
			_text(c, Vector2(22, 17), str(_collected), ResourceIcon.COLOR, HORIZONTAL_ALIGNMENT_LEFT)
		"equipment":
			_draw_equipment_disc(c, Vector2(SIZE.x - 20, 22))
			_draw_key(c, Vector2(SIZE.x - 48, 22), "LT", _t >= 0.5 and _t < 0.9)
		"revive":
			var downed := _players[1]
			var at: Vector2 = downed["node"].position + Vector2(0, -22)
			var hold_from := 2.0
			if downed["sprite"].dimmed and _t >= 1.6:
				BraidPrompt.draw_button(c, at, false)
				if _t >= hold_from:
					BraidPrompt.draw_ring(c, downed["node"].position, Revives.RING_RADIUS,
						clampf((_t - hold_from) / Revives.HOLD, 0.0, 1.0), Revives.RING_COLOR)
		"turret":
			if _t > 0.4 and _t < 1.5:
				BraidPrompt.draw_button(c, Vector2(PORT_X, MID_WALL.position.y - 38), false)
		"airstrike":
			var pad := _pad_position()
			var hold := clampf((_t - 1.6) / BraidTuning.FAVOUR_HOLD, 0.0, 1.0)
			if _t >= 1.2 and hold < 1.0:
				BraidPrompt.draw_button(c, pad + Vector2(0, -24), false)
			if _t >= 1.6 and hold < 1.0:
				BraidPrompt.draw_ring(c, pad, 12.0 + 2.0, hold)
	for w in _pops:
		var k: float = w["age"] / 0.9
		var col: Color = w["color"]
		col.a = 1.0 - k * k
		_text(c, w["pos"] + Vector2(0, -k * 10.0), w["text"], col)


func _draw_enemy(e: Dictionary) -> void:
	var frames := RUNNER_FRAMES if e["kind"] == "runner" else GRUNT_FRAMES
	var tex: Texture2D = frames[int(e["anim"] / ENEMY_FRAME_TIME) % frames.size()]
	draw_set_transform(e["pos"].round(), 0.0, Vector2(e["face"], 1.0))
	draw_texture(tex, -(tex.get_size() / 2.0).floor(), HIT_FLASH if e["flash"] > 0.0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_lanes() -> void:
	_draw_wall(TOP_WALL)
	_draw_wall(BOTTOM_WALL)
	if kind == "tide":
		return
	draw_rect(MID_WALL, Color(0.13, 0.16, 0.1))
	_draw_wall(Rect2(MID_WALL.position, Vector2(MID_WALL.size.x, 16)))
	_draw_wall(Rect2(MID_WALL.position + Vector2(0, MID_WALL.size.y - 16), Vector2(MID_WALL.size.x, 16)))
	if kind == "turret":
		return
	# The fence: you can see and shoot through it, but not walk through it.
	var pane := Rect2(FENCE_X, MID_WALL.position.y, FENCE.get_width() * FENCE_TILES, MID_WALL.size.y)
	draw_texture_rect_region(GRASS, pane, Rect2(Vector2(300, 260), pane.size))
	for i in FENCE_TILES:
		draw_texture_rect(FENCE, Rect2(Vector2(FENCE_X + i * FENCE.get_width(), MID_WALL.position.y),
			Vector2(FENCE.get_width(), MID_WALL.size.y)), false)


func _draw_wall(rect: Rect2) -> void:
	draw_texture_rect(WALL, rect, true)


## The tide: a burning band from the left edge to its front.
func _draw_tide(c: CanvasItem) -> void:
	var front := _tide_front()
	if front <= -20.0:
		return
	c.draw_rect(Rect2(0, 0, maxf(front, 0.0), SIZE.y), Color(0.22, 0.06, 0.03, 0.92))
	for y in range(0, SIZE.y, 6):
		var flick := sin(_t * 9.0 + y * 0.7) * 3.0 + sin(_t * 5.0 + y * 1.9) * 2.0
		var tip := front + 6.0 + flick
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(front - 8.0, y - 1), Vector2(tip, y + 3), Vector2(front - 8.0, y + 7)]),
			Color(1.0, 0.45, 0.1, 0.95))
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(front - 6.0, y + 1), Vector2(tip - 4.0, y + 3), Vector2(front - 6.0, y + 5)]),
			Color(1.0, 0.85, 0.3))
	c.draw_rect(Rect2(front - 14.0, 0, 8.0, SIZE.y), Color(0.85, 0.25, 0.05, 0.85))


func _draw_pad() -> void:
	var pad := _pad_position()
	var strike_done := _t >= 1.6 + BraidTuning.FAVOUR_HOLD
	var col := Color(0.4, 0.38, 0.35) if strike_done else Color(0.95, 0.75, 0.3)
	draw_circle(pad, 12.0, Color(col, 0.35))
	draw_arc(pad, 12.0, 0.0, TAU, 32, col, 1.5)
	if strike_done:
		# Recharging (shown faster than the real FAVOUR_RECHARGE).
		var k := clampf((_t - 1.6 - BraidTuning.FAVOUR_HOLD) / 5.5, 0.0, 1.0)
		draw_arc(pad, 9.0, -PI / 2.0, -PI / 2.0 + TAU * k, 32, Color(0.95, 0.75, 0.3), 1.5)


func _draw_turret() -> void:
	TurretArt.draw(self, _turret_pos.round(), _turret_aim)
	# Time left, like the real equipment's ring.
	BraidPrompt.draw_ring(self, _turret_pos + Vector2(0, 2), 14.0, 1.0 - _turret_age / 4.0,
		class_color("engineer").lightened(0.3), 1.0)


## The gun port's turret, in the wall, facing the lane below.
func _draw_mount(c: CanvasItem) -> void:
	var port := Vector2(PORT_X, MID_WALL.get_center().y)
	MountedTurretArt.draw(c, port, Vector2.DOWN, _mount_aim)
	if _mount_flash > 0.0:
		MountedTurretArt.draw_flash(c, port, _mount_aim, _mount_side)


## The HUD's equipment disc: the wrench when ready, else a dark disc filling
## with white clockwise as it recharges (equipment_icon.gd).
func _draw_equipment_disc(c: CanvasItem, at: Vector2) -> void:
	var radius := 11.0
	var used := 0.6
	var cooldown := 6.0
	var left := 0.0
	if _t >= used and _t < used + cooldown:
		left = 1.0 - (_t - used) / cooldown
	if left <= 0.0:
		c.draw_circle(at, radius, Color(0, 0, 0, 0.5))
		c.draw_texture_rect(WRENCH, Rect2(at - Vector2(8, 8), Vector2(16, 16)), false)
		c.draw_arc(at, radius - 0.5, 0.0, TAU, 32, Equipment.COLOR, 1.0)
		return
	c.draw_circle(at, radius, Color(0.06, 0.06, 0.06, 0.9))
	var elapsed := 1.0 - left
	c.draw_arc(at, radius / 2.0, -PI / 2.0, -PI / 2.0 + TAU * elapsed, 32,
		Color(1, 1, 1, 0.95), radius)
	c.draw_arc(at, radius - 0.5, 0.0, TAU, 32, Color(0.45, 0.45, 0.45), 1.0)


## A thumbstick: the ring, and the cap pushed along `dir`.
func _draw_stick(c: CanvasItem, at: Vector2, dir: Vector2, letter: String) -> void:
	c.draw_circle(at, 13.0, Color(0, 0, 0, 0.55))
	c.draw_arc(at, 13.0, 0.0, TAU, 32, Color(1, 1, 1, 0.75), 1.0)
	var cap := (at + dir * 6.0).round()
	c.draw_circle(cap, 7.0, Color(0.88, 0.88, 0.88))
	c.draw_arc(cap, 7.0, 0.0, TAU, 24, Color(0.1, 0.1, 0.1), 1.0)
	_text(c, cap + Vector2(0, 4), letter, Color(0.1, 0.1, 0.1), HORIZONTAL_ALIGNMENT_CENTER, false)


## A trigger, lit while it's pulled.
func _draw_key(c: CanvasItem, at: Vector2, label: String, pressed: bool) -> void:
	var rect := Rect2(at - Vector2(11, 7), Vector2(22, 14))
	c.draw_rect(rect, Color(1, 1, 1) if pressed else Color(0, 0, 0, 0.55))
	c.draw_rect(rect, Color(1, 1, 1, 0.75), false, 1.0)
	_text(c, at + Vector2(0, 4), label, Color(0.1, 0.1, 0.1) if pressed else TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, false)


## Pixel text (the 8 px font the world uses), centred on `at`'s x by default,
## `at` being the baseline.
func _text(c: CanvasItem, at: Vector2, text: String, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER, outline := true) -> void:
	var font := UiFonts.SMALL
	var width := 120.0
	var pos := at.round()
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		pos.x -= width / 2.0
	if outline:
		c.draw_string_outline(font, pos, text, align, width, UiFonts.WORLD_SMALL, 3,
			Color(OUTLINE, OUTLINE.a * color.a))
	c.draw_string(font, pos, text, align, width, UiFonts.WORLD_SMALL, color)
