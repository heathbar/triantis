extends RefCounted
## STIPEND stands in for the waves skipped between bosses, and shop prices are
## those of the standard run's shop before the same boss.

## About what a standard run has earned by the first boss.
const START_RESOURCES := 300
## About what a standard run earns between bosses.
const STIPEND := 450


static func build(base: WaveSet) -> WaveSet:
	var run := WaveSet.new()
	run.display_name = "Boss Rush"
	run.player_scaling = base.get_player_scaling()
	var price_waves: Array[int] = []
	for i in base.waves.size():
		if base.waves[i].is_boss_wave():
			run.waves.append(base.waves[i])
			price_waves.append(i)
	run.price_waves = price_waves
	return run
