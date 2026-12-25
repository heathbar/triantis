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
	check_eq(first.taken, 12, "the first one on the line is bitten")
	check_eq(behind.taken, 0, "the one behind it isn't")
	# (The fake owner has no hurtbox: player.tscn's size. The target's a 6 px circle.)
	var land := ChainHook.OWNER_HURT_HALF.x + 6.0 + ChainHook.LAND_GAP
	check(first.shoves.size() == 1, "one hard yank")
	if first.shoves.size() == 1:
		var shove: Vector2 = first.shoves[0]
		check(shove.x < 0.0 and absf(shove.y) < 0.01, "towards its owner")
		var step := Enemy.KNOCKBACK_DECAY / Engine.physics_ticks_per_second
		var carry := step / (1.0 - exp(-step))  # (how far past N a shove of N goes)
		check_near(shove.length() * carry, (100.0 - land) * 2.0, "enough to land it (x its mass)", 1.5)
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
	check(gap > 34.0 and gap < 70.0, "landed in front of it, not on top of it (%.0f px away)" % gap)
	# Edge to edge: LAND_GAP short of the hurtbox, not past it (the shove
	# doesn't overshoot).
	var runner_half: float = ChainHook.reach_along(runner.get_node("CollisionShape2D"), Vector2.LEFT, Vector2.ZERO)
	var edge_gap: float = gap - runner_half - ChainHook.OWNER_HURT_HALF.x
	check(edge_gap > ChainHook.LAND_GAP - 2.0 and edge_gap < ChainHook.LAND_GAP + 2.0,
		"%.0f px clear of the hurtbox (%.1f)" % [ChainHook.LAND_GAP, edge_gap])
	world.free()


func test_a_block_catches_it_and_pulls_its_owner_up() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	_wall(world, Vector2(60, 0))  # (its face is at x 56)
	var beyond := _target(world, Vector2(100, 0))
	var hook := await _throw(world, owner, 7)  # (it bites on the 5th frame)
	check_eq(beyond.taken, 0, "nothing caught through a block")
	check(owner.dashes.size() == 1, "its owner is pulled")
	if owner.dashes.size() == 1:
		var v: Vector2 = owner.dashes[0][0]
		check(v.x > 0.0 and absf(v.y) < 0.01, "towards the block")
		check_near(v.length(), ChainHook.PULL_SPEED, "at the pull speed")
		# Up to the block: its face, less the owner's half (no body: player.tscn's).
		var go := 56.0 - ChainHook.PULL_GAP - ChainHook.OWNER_BODY_HALF.x
		check_near(float(owner.dashes[0][1]) * ChainHook.PULL_SPEED, go, "up to its face", 1.5)
	check(is_instance_valid(hook) and hook.phase == ChainHook.Phase.PULL, "the hook holds on meanwhile")
	if is_instance_valid(hook):
		check_near(hook.global_position.x, 56.0, "bitten into the block's face", 1.0)
	for i in 40:
		if not is_instance_valid(hook):
			break
		await get_tree().physics_frame
	check(not is_instance_valid(hook), "gone once its owner's there")
	world.free()


func test_a_block_right_in_front_doesnt_pull() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	_wall(world, Vector2(18, 0))  # (its face is at x 14: already against it)
	var hook := await _throw(world, owner)
	check(owner.dashes.is_empty(), "no pull")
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


func test_auto_aims_at_the_closest_enemy_near_its_aim() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)  # aiming right
	var near := _target(world, Vector2(60, 25))  # ~23 degrees off: the closest
	var other := _target(world, Vector2(110, -40))  # ~20 degrees off, further
	var wide := _target(world, Vector2(30, 40))  # ~53 degrees off: closer, but too wide
	await _throw(world, owner)
	check_eq(near.taken, 12, "thrown at the closest enemy within 30 degrees")
	check_eq(other.taken + wide.taken, 0, "not the further one, nor one outside the arc")
	if near.shoves.size() == 1:
		var shove: Vector2 = near.shoves[0]
		check(shove.normalized().dot(-Vector2(60, 25).normalized()) > 0.99, "yanked back along the chain")
	world.free()


func test_no_auto_aim_through_a_block() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	_wall(world, Vector2(40, 58))  # (y 18 to 98: across the way to the target, not the straight throw)
	var hidden := _target(world, Vector2(60, 30))  # ~27 degrees off, behind it
	var hook := await _throw(world, owner)
	check_eq(hidden.taken, 0, "not thrown at an enemy behind a block")
	check(owner.dashes.is_empty(), "thrown straight, so no block bitten either")
	check(not is_instance_valid(hook), "it came back")
	world.free()


func test_a_close_enemy_is_shoved_out_to_the_gap() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var close := _target(world, Vector2(30, 0))  # well inside the landing gap
	await _throw(world, owner)
	check_eq(close.taken, 12, "bitten")
	check(close.shoves.size() == 1 and close.shoves[0].x > 0.0, "shoved away from its owner, out to the gap")
	world.free()


func test_pierces_what_it_kills_and_yanks_the_next() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var weak := _target(world, Vector2(50, 0))
	weak.health = 5  # (dies to the bite)
	var weak2 := _target(world, Vector2(54, 4))  # (right behind it)
	weak2.health = 5
	var tough := _target(world, Vector2(120, 0))
	var behind := _target(world, Vector2(140, 0))
	await _throw(world, owner)
	check_eq(weak.taken, 12, "the first is bitten")
	check_eq(weak2.taken, 12, "so is one right behind it")
	check(weak.shoves.is_empty() and weak2.shoves.is_empty(), "the killed ones aren't yanked")
	check_eq(tough.taken, 12, "it flies on to the next")
	check_eq(tough.shoves.size(), 1, "which survives, so it's yanked")
	check_eq(behind.taken, 0, "and it stops there")
	world.free()


func test_pierces_to_the_end_of_its_reach() -> void:
	var world := _world()
	var owner := _owner(world, 0.0)
	var weak := _target(world, Vector2(60, 0))
	weak.health = 5
	var hook := await _throw(world, owner, 8)  # (~83 px out: past it, still flying)
	check_eq(weak.taken, 12, "bitten and killed")
	check(is_instance_valid(hook) and hook.phase == ChainHook.Phase.OUT, "still flying out past it")
	for i in 30:
		if not is_instance_valid(hook) or hook.phase != ChainHook.Phase.OUT:
			break
		await get_tree().physics_frame
	if is_instance_valid(hook):
		check_eq(hook.phase, ChainHook.Phase.BACK, "back from the end of its reach")
		check(hook.global_position.x > 150.0, "having gone the full length (%.0f px)" % hook.global_position.x)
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


## A block (Braid wall): 8 px wide, 80 tall, centred on `at`.
func _wall(world: Node2D, at: Vector2) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.collision_layer = PhysicsLayers.WALLS
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 80)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = at
	world.add_child(wall)
	return wall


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
		shape.name = "CollisionShape2D"  # (as the enemy scenes name it)
		var circle := CircleShape2D.new()
		circle.radius = 6.0
		shape.shape = circle
		add_child(shape)

	var health := 1000

	func take_damage(amount: int, _source: Node = null, _knockback := Vector2.ZERO) -> void:
		taken += amount
		health -= amount

	func is_dead() -> bool:
		return health <= 0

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
