extends RefCounted
## A wave that loses some of its enemy types gets more of the types it keeps, so
## it stays about as tough.

const ENEMIES := [
	{"id": "grunt", "name": "Grunt", "scene": "res://game/enemies/enemy.tscn"},
	{"id": "runner", "name": "Runner", "scene": "res://game/enemies/runner.tscn"},
	{"id": "swarmling", "name": "Swarmling", "scene": "res://game/enemies/swarmling.tscn"},
	{"id": "brute", "name": "Brute", "scene": "res://game/enemies/brute.tscn"},
	{"id": "charger", "name": "Charger", "scene": "res://game/enemies/charger.tscn"},
	{"id": "bomber", "name": "Bomber", "scene": "res://game/enemies/bomber.tscn"},
	{"id": "splitter", "name": "Splitter", "scene": "res://game/enemies/splitter.tscn"},
	{"id": "shooter", "name": "Shooter", "scene": "res://game/enemies/shooter.tscn"},
	{"id": "sprayer", "name": "Sprayer", "scene": "res://game/enemies/sprayer.tscn"},
	{"id": "grenadier", "name": "Grenadier", "scene": "res://game/enemies/grenadier.tscn"},
]

const THREAT := {
	"grunt": 10.0, "runner": 6.0, "swarmling": 2.0, "brute": 80.0,
	"charger": 25.0, "bomber": 12.0, "splitter": 35.0, "shooter": 18.0,
	"sprayer": 20.0, "grenadier": 22.0,
}

## Lots of swarmlings standing in for brutes would be too many bodies.
const MAX_COUNT_FACTOR := 1.5

const MIN_WAVES := 1
const MAX_OBJECTIVE_EVERY := 10
const DEFAULT_OBJECTIVE_EVERY := 4
const CAMPAIGN_THEME := "campaign"
const DEFAULT_THEME := CAMPAIGN_THEME
const ActTheme := preload("res://game/visuals/act_theme.gd")


static func theme_choices() -> Array:
	return [{"id": CAMPAIGN_THEME, "name": "Campaign"}] + ActTheme.THEMES



static func default_settings(max_waves: int) -> Dictionary:
	return {
		"waves": max_waves,
		"enemies": ENEMIES.map(func(e: Dictionary) -> String: return e["id"]),
		"objectives": Objective.TYPES.map(func(t: Dictionary) -> String: return t["id"]),
		"objective_every": DEFAULT_OBJECTIVE_EVERY,
		"theme": DEFAULT_THEME,
	}


## Settings can come from the network.
static func sanitize(settings: Dictionary, max_waves: int) -> Dictionary:
	var known_enemies := ENEMIES.map(func(e: Dictionary) -> String: return e["id"])
	var known_objectives := Objective.TYPES.map(func(t: Dictionary) -> String: return t["id"])
	var enemies: Array[String] = []
	for id in settings.get("enemies", known_enemies):
		if str(id) in known_enemies and not str(id) in enemies:
			enemies.append(str(id))
	if enemies.is_empty():
		enemies.assign(known_enemies)
	var objectives: Array[String] = []
	for id in settings.get("objectives", known_objectives):
		if str(id) in known_objectives and not str(id) in objectives:
			objectives.append(str(id))
	var theme := str(settings.get("theme", DEFAULT_THEME))
	if not theme_choices().any(func(t: Dictionary) -> bool: return t["id"] == theme):
		theme = DEFAULT_THEME
	return {
		"theme": theme,
		"waves": clampi(int(settings.get("waves", max_waves)), MIN_WAVES, max_waves),
		"enemies": enemies,
		"objectives": objectives,
		"objective_every": clampi(int(settings.get("objective_every", DEFAULT_OBJECTIVE_EVERY)),
			0, MAX_OBJECTIVE_EVERY),
	}


static func build(base: WaveSet, settings: Dictionary) -> WaveSet:
	settings = sanitize(settings, base.wave_count())
	var allowed: Array[String] = settings["enemies"]
	var templates := _group_templates(base)

	var run := WaveSet.new()
	run.display_name = "Custom"
	run.player_scaling = base.get_player_scaling()
	for i in settings["waves"]:
		run.waves.append(_custom_wave(base.waves[i], allowed, templates))
	return run


static func group_type(group: WaveEnemyGroup) -> String:
	if group == null or group.enemy_scene == null:
		return ""
	for e in ENEMIES:
		if e["scene"] == group.enemy_scene.resource_path:
			return e["id"]
	return ""


## So a stand-in group gets the usual cluster size and elite rule for its type.
static func _group_templates(base: WaveSet) -> Dictionary:
	var templates := {}
	for wave in base.waves:
		for group in wave.enemy_groups:
			var id := group_type(group)
			if not id.is_empty() and not templates.has(id):
				templates[id] = group
	return templates


static func _custom_wave(source: WaveDefinition, allowed: Array[String],
		templates: Dictionary) -> WaveDefinition:
	var wave: WaveDefinition = source.duplicate()
	var budget := 0.0
	var total := 0
	var kept: Array[WaveEnemyGroup] = []
	for group in source.enemy_groups:
		var id := group_type(group)
		if id.is_empty():
			continue
		budget += group.count * THREAT[id]
		total += group.count
		if id in allowed:
			kept.append(group.duplicate())

	if kept.is_empty():
		for id in allowed:
			var group: WaveEnemyGroup = templates[id].duplicate() if templates.has(id) \
				else WaveEnemyGroup.new()
			if not templates.has(id):
				group.enemy_scene = load(_scene_for(id))
			group.health_multiplier = 1.0
			group.speed_multiplier = 1.0
			group.count = maxi(1, roundi(budget / allowed.size() / THREAT[id]))
			kept.append(group)
		_scale_counts(kept, 1.0, total)
	else:
		var kept_threat := 0.0
		for group in kept:
			kept_threat += group.count * THREAT[group_type(group)]
		if kept_threat < budget:
			_scale_counts(kept, budget / kept_threat, total)

	wave.enemy_groups = kept
	return wave


static func _scale_counts(groups: Array[WaveEnemyGroup], factor: float, usual_total: int) -> void:
	var count := 0
	for group in groups:
		count += group.count
	if count == 0:
		return
	var cap := maxf(usual_total * MAX_COUNT_FACTOR, groups.size())
	factor = minf(factor, cap / float(count))
	for group in groups:
		group.count = maxi(1, roundi(group.count * factor))


static func _scene_for(id: String) -> String:
	for e in ENEMIES:
		if e["id"] == id:
			return e["scene"]
	return ENEMIES[0]["scene"]
