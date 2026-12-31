extends RefCounted
# A tower keeps up all day with enemies that come one after another; it's
# those who arrive together that get past it (asked for 2026-12-30). So Siege
# has its own schedule instead of WaveDefinition's steady stream.

const SiegeTuning := preload("res://game/siege/siege_tuning.gd")
const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")


## [{"time": seconds since the wave started, "group": WaveEnemyGroup,
##   "count": how many come together, "elites": how many of them}, ...]:
## a pack is one of these for each kind that's in it.
static func schedule(wave: WaveDefinition, players: int, scaling: PlayerScaling) -> Array[Dictionary]:
	var window := wave.duration * wave.spawn_window
	var packs: Array[Array] = []
	packs.resize(maxi(roundi(window / SiegeTuning.PACK_GAP), 1) + 1)
	var sizes := PackedInt32Array()
	sizes.resize(packs.size())

	var kinds: Array[Dictionary] = []
	for group in wave.enemy_groups:
		if group and group.enemy_scene:
			kinds.append({"group": group, "count": roundi(group.count * scaling.count_multiplier(players))})
	kinds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["count"] > b["count"])

	var elite_chance := scaling.elite_chance(wave.base_elite_chance, players)
	for kind in kinds:
		var group: WaveEnemyGroup = kind["group"]
		var least: int = SiegeTargeting.ROLES[SiegeTargeting.role_for(group.enemy_scene.resource_path)]["together"]
		var share := clampi(kind["count"] / least, 1, packs.size())
		var order := range(packs.size())
		order.shuffle()
		order.sort_custom(func(a: int, b: int) -> bool: return sizes[a] < sizes[b])
		for i in share:
			var count: int = kind["count"] / share + (1 if i < kind["count"] % share else 0)
			if count == 0:
				continue
			var elites := 0
			if group.allow_elite:
				for k in count:
					elites += 1 if randf() < elite_chance else 0
			packs[order[i]].append({"time": window * order[i] / (packs.size() - 1),
				"group": group, "count": count, "elites": elites})
			sizes[order[i]] += count

	var out: Array[Dictionary] = []
	for pack in packs:
		out.append_array(pack)
	return out
