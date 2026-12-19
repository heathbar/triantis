extends "res://tests/test_case.gd"
## The Tank's Chain Hook (scripts/equipment/chain_hook.gd, 2026-12-19), which
## replaced the Barricade.

const Equipment := preload("res://scripts/equipment.gd")
const CharacterClasses := preload("res://scripts/character_classes.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")
const ChainHook := preload("res://scripts/equipment/chain_hook.gd")
const RUNNER_SCENE := "res://scenenodethings/enemies/runner.tscn"


func test_the_tank_has_it_and_the_barricade_is_gone() -> void:
	check_eq(CharacterClasses.starting_equipment("tank"), "chain_hook", "the Tank starts with it")
	check(Equipment.find("barricade").is_empty(), "no Barricade")
	check(not Equipment.SCRIPTS.has("barricade"), "no Barricade script")
	check(not ResourceLoader.exists("res://scripts/equipment/barricade.gd"), "its script is gone")
	var s := Equipment.stats(Equipment.find("chain_hook"), 0)
	check_eq(s["duration"], 0.0, "instant: it goes when it's done")
	check_near(s["cooldown"], 8.0, "8 s cooldown")
	check(Equipment.stats(Equipment.find("chain_hook"), 100)["range"] > s["range"], "engineering: reach")


func test_yanks_the_first_enemy_to_just_short_of_its_owner() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var first := _target(world, Vector2(100, 0))
	var behind := _target(world, Vector2(130, 0))
	var hook := await _throw(world, owner)
	check_eq(first.taken, 6, "the first one on the line is bitten")
	check_eq(behind.taken, 0, "the one behind it isn't")
	var land := ChainHook.OWNER_HALF + 12.0 + ChainHook.LAND_GAP  # (12: no shape, Deployable's guess)
	check(first.shoves.size() == 1, "one hard yank")
	if first.shoves.size() == 1:
		var shove: Vector2 = first.shoves[0]
		check(shove.x < 0.0 and absf(shove.y) < 0.01, "towards its owner")
		check_near(shove.length(), (100.0 - land) * 2.0, "enough to land it (x its mass)", 1.5)
	check(first.slows.size() == 1 and first.slows[0][0] < 0.05, "stunned")
	if first.slows.size() == 1:
		check_near(first.slows[0][1], ChainHook.YANK_TIME + 0.8, "for the flight and 0.8 s")
	check(not is_instance_valid(hook), "gone once the yank's done")
	world.free()


func test_a_real_enemy_lands_in_front_of_the_tank() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var runner: Node2D = load(RUNNER_SCENE).instantiate()
	runner.max_health = 200  # (a runner's 5 wouldn't survive the bite)
	runner.position = Vector2(120, 0)
	world.add_child(runner)
	await get_tree().physics_frame
	await _throw(world, owner)
	for i in 30:
		await get_tree().physics_frame
	check(is_instance_valid(runner), "it survived the bite")
	if not is_instance_valid(runner):
		world.free()
		return
	var gap: float = runner.global_position.distance_to(owner.global_position)
	check(gap > 14.0 and gap < 50.0, "landed in swing reach, not on top of it (%.0f px away)" % gap)
	world.free()


func test_a_wall_stops_it() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var wall := StaticBody2D.new()
	wall.collision_layer = PhysicsLayers.WALLS
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 80)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(60, 0)
	world.add_child(wall)
	var beyond := _target(world, Vector2(100, 0))
	var hook := await _throw(world, owner)
	check_eq(beyond.taken, 0, "nothing caught through a wall")
	check(not is_instance_valid(hook), "it came back")
	world.free()


func test_a_boss_pulls_its_owner_in() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var boss := _Boss.new()
	world.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	body.radius = 20.0
	body.position = Vector2(120, 0)
	world.add_child(body)
	await _throw(world, owner, 10)
	check_eq(boss.hits, 1, "the boss takes the bite")
	check(owner.dashes.size() == 1, "and its owner is pulled")
	if owner.dashes.size() == 1:
		var v: Vector2 = owner.dashes[0][0]
		check(v.x > 0.0 and absf(v.y) < 0.01, "towards it")
		check_near(v.length(), ChainHook.PULL_SPEED, "at the pull speed")
	world.free()


func test_a_barrier_turns_it_back() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var boss := _Boss.new()
	world.add_child(boss)
	var body := BossBody.new()
	body.boss = boss
	body.radius = 20.0
	body.blocks_shots = true
	body.position = Vector2(120, 0)
	world.add_child(body)
	var hook := await _throw(world, owner)
	check_eq(boss.hits, 0, "a barrier isn't bitten")
	check(owner.dashes.is_empty(), "and doesn't pull")
	check(not is_instance_valid(hook), "it came back")
	world.free()


func test_misses_come_back() -> void:
	var world := _world()
	var owner := _owner(world, PI / 2.0)  # facing down
	var off_line := _target(world, Vector2(100, 0))
	var far := _target(world, Vector2(0, 220))  # past its 160 px reach
	var hook := await _throw(world, owner)
	check_eq(off_line.taken + far.taken, 0, "nothing off its line or out of reach")
	check(not is_instance_valid(hook), "back and gone")
	world.free()


# --- Helpers ------------------------------------------------------------------------

func _world() -> Node2D:
	var world := Node2D.new()
	add_child(world)
	return world


func _owner(world: Node2D, facing: float) -> Node2D:
	var owner := _Owner.new()
	owner.body.rotation = facing
	world.add_child(owner)
	return owner


func _target(world: Node2D, at: Vector2) -> Node2D:
	var t := _Target.new()
	t.position = at
	world.add_child(t)
	return t


## Throws the hook from `owner` and waits until it's gone (or `frames` pass).
func _throw(world: Node2D, owner: Node2D, frames := 90) -> Node2D:
	await get_tree().physics_frame
	var item := Equipment.find("chain_hook")
	var hook: Node2D = Equipment.create(item, owner, Equipment.stats(item, 0))
	hook.position = owner.global_position
	world.add_child(hook)
	for i in frames:
		if not is_instance_valid(hook):
			break
		await get_tree().physics_frame
	return hook


class _Owner:
	extends Node2D
	var body := Node2D.new()
	var color := Color.WHITE
	var dashes: Array = []
	var _dash_left := 0.0

	func _ready() -> void:
		add_child(body)

	func _physics_process(delta: float) -> void:
		_dash_left = maxf(_dash_left - delta, 0.0)

	func is_dead() -> bool:
		return false

	func is_dashing() -> bool:
		return _dash_left > 0.0

	func start_dash(v: Vector2, seconds: float) -> void:
		dashes.append([v, seconds])
		_dash_left = seconds


## An enemy the hook can catch: on the enemy layer, counts what it gets.
class _Target:
	extends StaticBody2D
	var taken := 0
	var shoves: Array = []
	var slows: Array = []
	var mass := 2.0

	func _ready() -> void:
		add_to_group("enemies")
		collision_layer = PhysicsLayers.ENEMIES
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 6.0
		shape.shape = circle
		add_child(shape)

	func take_damage(amount: int, _source: Node = null, _knockback := Vector2.ZERO) -> void:
		taken += amount

	func is_dead() -> bool:
		return false

	func apply_knockback(knockback: Vector2) -> void:
		shoves.append(knockback)

	func apply_slow(mult: float, seconds: float) -> void:
		slows.append([mult, seconds])


class _Boss:
	extends Node2D
	var hits := 0

	func on_body_hit(_body: Node, _amount: int, _source: Node, _at: Vector2, _from_equipment: bool) -> void:
		hits += 1

	func on_body_slow(_body: Node, _mult: float, _seconds: float) -> void:
		pass

	func on_body_pull(_body: Node, _pull: Vector2) -> void:
		pass
