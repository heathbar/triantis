class_name WaveDefinition
extends Resource

@export var display_name := ""
@export_range(5.0, 600.0, 1.0, "suffix:s") var duration := 30.0
@export var enemy_groups: Array[WaveEnemyGroup] = []

@export_group("Spawning")
@export_range(0, 100, 1) var opening_spawn := 3
@export_range(0.05, 1.0, 0.05) var spawn_window := 0.8

@export_group("Enemy Scaling")
## Replaced at run start from difficulty_curve.gd in the standard run: tune that
## table, not this number.
@export_range(0.1, 20.0, 0.05) var enemy_health_multiplier := 1.0
@export_range(0.1, 5.0, 0.05) var enemy_speed_multiplier := 1.0
@export_range(0.0, 1.0, 0.01) var base_elite_chance := 0.0

@export_group("Boss")
@export var boss_id := ""
@export_range(0, 100000, 10) var boss_health := 0

@export_group("Rewards")
@export_range(0, 1000, 1) var completion_bonus := 0
@export_range(0, 10, 1) var bonus_hearts := 0


## Players spend them on the boss, not on farming enemies for drops.
const BOSS_REWARD_MULTIPLIER := 3


func is_boss_wave() -> bool:
	return not boss_id.is_empty()


func reward() -> int:
	return completion_bonus * (BOSS_REWARD_MULTIPLIER if is_boss_wave() else 1)


func enemy_count(player_count: int, scaling: PlayerScaling) -> int:
	var total := 0
	for group in enemy_groups:
		if group and group.enemy_scene:
			total += _scaled_count(group, player_count, scaling)
	return total


func build_spawn_schedule(player_count: int, scaling: PlayerScaling) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for group in enemy_groups:
		if group and group.enemy_scene:
			var left := _scaled_count(group, player_count, scaling)
			var pack := maxi(group.cluster, 1)
			while left > 0:
				pool.append({"group": group, "count": mini(pack, left)})
				left -= pack
	pool.shuffle()

	var elite_chance := scaling.elite_chance(base_elite_chance, player_count)
	var opening := mini(roundi(opening_spawn * scaling.opening_multiplier(player_count)), pool.size())
	var rest := pool.size() - opening
	var window := duration * spawn_window
	var schedule: Array[Dictionary] = []
	for i in pool.size():
		var time := 0.0
		if i >= opening:
			time = window * float(i - opening + 1) / float(rest)
		var group: WaveEnemyGroup = pool[i]["group"]
		var elite := group.allow_elite and randf() < elite_chance
		schedule.append({"time": time, "group": group, "elite": elite, "count": pool[i]["count"]})
	return schedule


func _scaled_count(group: WaveEnemyGroup, player_count: int, scaling: PlayerScaling) -> int:
	return roundi(group.count * scaling.count_multiplier(player_count))
