class_name PlayerScaling
extends Resource

@export_group("More Enemies")
@export_range(0.0, 2.0, 0.05) var enemy_count_per_player := 0.5
@export_range(0.0, 2.0, 0.05) var opening_spawn_per_player := 0.5

@export_group("Tougher Enemies")
## 0, so enemies take the same number of shots however many play: extra players
## face more enemies, not spongier ones.
@export_range(0.0, 2.0, 0.05) var health_per_player := 0.0
@export_range(0.0, 0.5, 0.01) var speed_per_player := 0.03

@export_group("Elites")
@export_range(0.0, 1.0, 0.01) var elite_chance_per_player := 0.04
@export_range(0.0, 1.0, 0.01) var max_elite_chance := 0.5
@export_range(1.0, 20.0, 0.1) var elite_health_multiplier := 3.0
@export_range(0.5, 3.0, 0.05) var elite_speed_multiplier := 1.15
@export_range(1.0, 3.0, 0.05) var elite_size_multiplier := 1.35
@export_range(1, 10, 1) var elite_reward_multiplier := 3


func extra_players(player_count: int) -> int:
	return maxi(player_count - 1, 0)


func count_multiplier(player_count: int) -> float:
	return 1.0 + enemy_count_per_player * extra_players(player_count)


func opening_multiplier(player_count: int) -> float:
	return 1.0 + opening_spawn_per_player * extra_players(player_count)


func health_multiplier(player_count: int) -> float:
	return 1.0 + health_per_player * extra_players(player_count)


func speed_multiplier(player_count: int) -> float:
	return 1.0 + speed_per_player * extra_players(player_count)


func elite_chance(base_chance: float, player_count: int) -> float:
	return clampf(base_chance + elite_chance_per_player * extra_players(player_count),
		0.0, max_elite_chance)
