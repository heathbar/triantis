extends RefCounted
## Each wave's enemy_health_multiplier is worked out from this table and the
## wave's own enemy mix, so a mix can be edited without bending the curve. The
## shape is a sawtooth per act: each chapter is about 5% harder than the shop
## makes you stronger, and after a boss (the Class Mod pick and two shops) the
## next act starts about 10% easier than the last chapter before it. "Stronger"
## is a modeled typical player: balanced shop spending and +20% from each Class
## Mod pick.

const TARGETS: Array[float] = [
	1.10, 1.49, 2.00, 2.70, 2.84,
	4.21, 5.38, 6.88, 8.78, 9.22,
	12.04, 14.32, 17.02, 20.23, 21.24,
	25.98, 30.04, 34.73, 40.15, 42.16,
]

static var _health_cache := {}


## A boss wave's adds are a trickle, not a wave, so its multiplier is the wave
## before's, times the step between their two targets.
static func apply(wave_set: WaveSet) -> void:
	if wave_set == null or wave_set.waves.size() != TARGETS.size():
		return
	var scaling := wave_set.get_player_scaling()
	var base_mix := mix_health_per_second(wave_set.waves[0], scaling)
	if base_mix <= 0.0:
		return
	var previous := 1.0
	for i in wave_set.waves.size():
		var wave := wave_set.waves[i]
		if wave == null:
			continue
		var mult := previous
		if wave.is_boss_wave() and i > 0:
			mult = previous * TARGETS[i] / TARGETS[i - 1]
		else:
			var mix := mix_health_per_second(wave, scaling)
			if mix > 0.0:
				mult = TARGETS[i] * base_mix / mix
		wave.enemy_health_multiplier = snappedf(mult, 0.01)
		previous = mult


static func mix_health_per_second(wave: WaveDefinition, scaling: PlayerScaling) -> float:
	var total := 0.0
	for group in wave.enemy_groups:
		if group == null or group.enemy_scene == null or group.count <= 0:
			continue
		var elite := wave.base_elite_chance if group.allow_elite else 0.0
		var info := _scene_health(group.enemy_scene)
		var one: float = info["health"] * (1.0 + elite * (scaling.elite_health_multiplier - 1.0))
		# Pieces aren't elites, but an elite splitter bursts into 2 more.
		one += (info["pieces"] + 2.0 * elite * float(info["pieces"] > 0)) * info["piece_health"]
		total += group.count * group.health_multiplier * one
	return total / maxf(wave.duration, 1.0)


static func _scene_health(scene: PackedScene) -> Dictionary:
	if _health_cache.has(scene.resource_path):
		return _health_cache[scene.resource_path]
	var info := {"health": 0.0, "pieces": 0, "piece_health": 0.0}
	var enemy := scene.instantiate()
	if "max_health" in enemy:
		info["health"] = float(enemy.max_health)
	if "split_count" in enemy and "child_scene" in enemy and enemy.child_scene:
		info["pieces"] = int(enemy.split_count)
		info["piece_health"] = _scene_health(enemy.child_scene)["health"]
	enemy.free()
	_health_cache[scene.resource_path] = info
	return info
