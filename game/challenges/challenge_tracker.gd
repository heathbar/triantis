class_name ChallengeTracker
extends Node
## Only our own players earn: each computer in a Squads game tracks its own. Test
## runs (Boss Test, strip tests, dummy squads, NPC players, the sandbox class)
## don't count, by the same rule as the high scores.

const ChallengeService := preload("res://game/challenges/challenge_service.gd")
const ChallengeList := preload("res://game/challenges/challenge_list.gd")
const BossBody := preload("res://game/bosses/boss_body.gd")
const Rarity := preload("res://game/weapons/rarity.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Guns := preload("res://game/weapons/guns.gd")
const KitGoals := preload("res://game/kits/kit_goals.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")

const KEBAB_KILLS := 4
const MOWER_KILLS := 4
const DANGER_CLOSE_KILLS := 8
const HOOVER_PICKUPS := 25
const HOOVER_WINDOW := 1.0
const TRICK_SHOT_BOUNCES := 3
const TURRET_KILLS := 25
const SHIELD_SHOVES := 25
const CROWD_SURFER_HITS := 12
const LULLABY_ASLEEP := 5
const DONT_LET_GO_KILLS := 100
const FLASHOVER_KILLS := 8
const FLASHOVER_WINDOW := 4.0
const RIPOSTE_BLOCKS := 10
const DEFUSED_BOMBERS := 5
const CHAIN_BOMBERS := 3
const REGICIDE_ELITES := 3
const REGICIDE_WINDOW := 5.0
const SPLIT_WINDOW := 2.0
const UNTOUCHABLE_FROM_WAVE := 10
const SHARK_KILLS := 3
const LIFEGUARD_REVIVES := 3
const OBJECTOR_TEAM_KILLS := 10
## A boss takes its damage in reports, a moment after the hits.
const FINISHER_WINDOW := 1.5
const MAX_ATTRIBUTE := 100
const RETAIL_THERAPY_SPEND := 1000
## A gun fires at most once a physics frame, so this is every frame for a second.
const BULLET_HOSE_SHOTS := 60
const BULLET_HOSE_WINDOW := 1.0
const AIR_TRAFFIC_DRONES := 8
## Long enough for the airstrike's warning, the bombs landing and the messages
## both ways.
const AIR_MAIL_WINDOW := 4.0
const POLL_INTERVAL := 0.25

var game: Node
var kit_goals := KitGoals.new()
var active := false
var _clock := 0.0
var _poll := 0.0
var _st := {}
var _chains := {}
var _splits := {}
var _boss: Node
var _boss_done := false
var _boss_hit := {}
var _run_over := false
var _untouchable_round := false
var _earned := {}
var _run_earned := {}


static func find(node: Node) -> ChallengeTracker:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(&"challenge_tracker") as ChallengeTracker


func _ready() -> void:
	add_to_group(&"challenge_tracker")


func setup(game_node: Node) -> void:
	game = game_node
	for player: Node in game.all_players:
		_st[player] = _new_state(player)
		player.health_changed.connect(_on_health_changed.bind(player))
		player.shot_fired.connect(_on_shot_fired.bind(player))
	kit_goals.setup(self)
	Global.challenges.earned.connect(_on_earned)
	Global.unlocks.granted.connect(_on_unlocked)
	active = _counts()


func _exit_tree() -> void:
	Global.challenges.flush()


func _counts() -> bool:
	return game != null and game.has_method("_records_high_scores") and game._records_high_scores()


func _new_state(player: Node) -> Dictionary:
	return {
		"health": player.health,
		"hurt": false, "kills_at": player.kills, "deaths_at": player.deaths,
		"turret_kills": 0, "shoved": {}, "ripostes": 0, "revives": 0,
		"melee_bombers": 0, "streak": 0, "sharks": 0,
		"pulls": {}, "swings": {}, "strikes": {}, "vents": [],
		"pickups": [], "elites": [],
		# shop_spent counts from the round's start because its shop visit comes
		# after it.
		"kills_counted": player.kills, "shop_spent": 0, "minigun_shots": [], "airstrikes": [],
	}


func _tracked(player: Node) -> bool:
	return active and is_instance_valid(player) and _st.has(player) and player.bot == null \
		and not player.dummy and player.class_id != "custom"


func counts_for(player: Node) -> bool:
	return _tracked(player)


func _award(player: Node, id: String) -> void:
	if _tracked(player):
		Global.challenges.unlock(ChallengeService.who_for_player(player), id)


func _add(player: Node, id: String, amount: int) -> void:
	if _tracked(player):
		Global.challenges.add_progress(ChallengeService.who_for_player(player), id, amount)


func award(player: Node, id: String) -> void:
	_award(player, id)


func _on_earned(who: Dictionary, id: String) -> void:
	_list_earned(who, ChallengeList.find(id))


func _on_unlocked(who: Dictionary, class_id: String, step: String) -> void:
	_list_earned(who, Unlocks.notice(class_id, step))


func _list_earned(who: Dictionary, entry: Dictionary) -> void:
	for player: Node in _st:
		if is_instance_valid(player) and ChallengeService.who_for_player(player)["key"] == who.get("key"):
			for list: Dictionary in [_earned, _run_earned]:
				if not list.has(player):
					list[player] = []
				list[player].append(entry)


## The summary before each shop asks, so one earned in that shop is on the next.
func take_earned() -> Dictionary:
	var taken := _earned
	_earned = {}
	return taken


func earned_this_run(player: Node) -> Array:
	return (_run_earned.get(player, []) as Array).duplicate()


func round_started(untouchable: bool) -> void:
	active = _counts()
	HitContext.clear()
	DamageStats.clear()
	_untouchable_round = untouchable
	_chains.clear()
	_splits.clear()
	var shop_spent := {}
	for player: Node in _st:
		shop_spent[player] = _st[player]["shop_spent"]
	kit_goals.round_started(shop_spent)
	for player: Node in _st:
		var s: Dictionary = _st[player]
		s["hurt"] = false
		s["health"] = player.health
		s["kills_at"] = player.kills
		s["deaths_at"] = player.deaths
		s["turret_kills"] = 0
		s["shoved"] = {}
		s["ripostes"] = 0
		s["revives"] = 0
		s["streak"] = 0
		s["pulls"] = {}
		s["swings"] = {}
		s["strikes"] = {}
		s["vents"] = []
		s["pickups"] = []
		s["elites"] = []
		s["shop_spent"] = 0
		s["minigun_shots"] = []


## Before anyone's healed or revived for the next round.
func round_ended() -> void:
	kit_goals.round_ended()
	if not active:
		return
	var players: Array = _st.keys().filter(func(p: Node) -> bool: return is_instance_valid(p))
	var up: Array = players.filter(func(p: Node) -> bool: return not p.is_dead())
	var team_kills := 0
	for player: Node in players:
		team_kills += player.kills - int(_st[player]["kills_at"])
	for player: Node in up:
		var s: Dictionary = _st[player]
		var downed: bool = player.deaths > int(s["deaths_at"])
		if _untouchable_round and not s["hurt"] and not downed:
			_award(player, "untouchable")
		var mine: int = player.kills - int(s["kills_at"])
		if players.size() >= 2 and not downed and mine == 0 and team_kills >= OBJECTOR_TEAM_KILLS:
			_award(player, "conscientious_objector")
	if players.size() >= 2 and up.size() == 1:
		_award(up[0], "last_one_standing")
	Global.challenges.flush()


func game_won(beat_the_game: bool) -> void:
	if beat_the_game:
		for player: Node in _st:
			_award(player, ChallengeList.diploma_id(player.class_id))
			_award(player, "youre_welcome")
		if Global.current_mode() == Global.MODE_BRAID:
			kit_goals.campaign_won(game.score_multiplier())
	Global.challenges.flush()


func watch_boss(boss: Node) -> void:
	_boss = boss
	_boss_done = false
	_boss_hit = {}
	_run_over = false
	kit_goals.boss_started()
	for player: Node in _st:
		_st[player]["sharks"] = 0


func _physics_process(delta: float) -> void:
	if not active:
		return
	_clock += delta
	for player: Node in _st:
		if not is_instance_valid(player):
			continue
		if player.is_dead() or not player.aiming:
			_st[player]["streak"] = 0
	if is_instance_valid(_boss) and not _boss_done and _boss.is_defeated():
		_boss_done = true
		_on_boss_defeated(_boss)
	for id: int in _splits.keys():
		if _clock - float(_splits[id]["at"]) > SPLIT_WINDOW:
			_splits.erase(id)
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_INTERVAL
		_check_lasting()


func _check_lasting() -> void:
	var asleep := -1
	var drones := {}
	for deployable in get_tree().get_nodes_in_group(&"deployables"):
		if deployable.get("kind") == "drone" and not deployable.ghost \
				and not deployable.is_queued_for_deletion():
			drones[deployable.owner_player] = int(drones.get(deployable.owner_player, 0)) + 1
	for player: Node in _st:
		if not is_instance_valid(player):
			continue
		var kills: int = player.kills - int(_st[player]["kills_counted"])
		if kills > 0:
			_st[player]["kills_counted"] = player.kills
			_add(player, "pest_control", kills)
		if not _tracked(player) or player.is_dead():
			continue
		if int(drones.get(player, 0)) >= AIR_TRAFFIC_DRONES:
			_award(player, "air_traffic_control")
		if player.boosted_attribute("knockback") >= MAX_ATTRIBUTE:
			_award(player, "repulsive")
		if player.boosted_attribute("speed") >= MAX_ATTRIBUTE:
			_award(player, "zoomies")
		if player.boosted_attribute("armor") <= -MAX_ATTRIBUTE:
			_award(player, "wet_tissue")
		if int(player.gun.get("tier", 0)) >= Rarity.TIERS.size() - 1 \
				or int(player.melee.get("tier", 0)) >= Rarity.TIERS.size() - 1:
			_award(player, "shiny")
		if player.class_id == "medic" and player.class_mod_picks.has("anesthesia"):
			if asleep < 0:
				asleep = _count_enemies(func(e: Node) -> bool: return e.is_asleep())
			if asleep >= LULLABY_ASLEEP:
				_award(player, "lullaby")


func _count_enemies(test: Callable) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Enemy and not e.is_mirror and not e.is_dead() and test.call(e):
			n += 1
	return n


func _on_health_changed(health: int, player: Node) -> void:
	var s: Dictionary = _st[player]
	if health < int(s["health"]):
		s["hurt"] = true
		kit_goals.hurt(player)
	s["health"] = health


## Called while the killing hit is still being dealt, so HitContext still knows
## what it was.
func enemy_killed(killer: Node, enemy: Node) -> void:
	if not active:
		return
	_split_piece_died(enemy)
	if not (killer is Player) or not _tracked(killer):
		return
	var s: Dictionary = _st[killer]
	var kind := HitContext.kind()
	var dealer := HitContext.by()
	var melee: bool = Enemy.melee_striker == killer and kind != &"blast"
	var type := _type_of(enemy)
	_vent_kill(killer, s, enemy)
	kit_goals.enemy_killed(killer, enemy, melee)

	if kind == &"shot" and dealer != null and not dealer.from_equipment:
		var pull: int = dealer.trigger_pull if dealer.trigger_pull >= 0 else -dealer.get_instance_id()
		if count_up(s["pulls"], pull) >= KEBAB_KILLS:
			_award(killer, "shish_kebab")
		if killer.class_id == "sniper" and int(dealer.bounces) >= TRICK_SHOT_BOUNCES:
			_award(killer, "trick_shot")
	elif kind == &"swing" and dealer != null:
		if count_up(s["swings"], dealer.get_instance_id()) >= MOWER_KILLS:
			_award(killer, "lawnmower")
	elif kind == &"air_strike" and dealer != null and killer.class_id == "soldier":
		if count_up(s["strikes"], dealer.get_instance_id()) >= DANGER_CLOSE_KILLS:
			_award(killer, "danger_close")
	if kind == &"shot" and dealer != null and dealer.from_equipment \
			and Equipment.is_turret(dealer.source_kind) and killer.class_id == "engineer":
		s["turret_kills"] += 1
		if s["turret_kills"] >= TURRET_KILLS:
			_award(killer, "middle_management")

	if killer.class_id == "gunner" and killer.aiming:
		s["streak"] += 1
		if s["streak"] >= DONT_LET_GO_KILLS:
			_award(killer, "dont_let_go")

	match type:
		"bomber":
			if melee:
				s["melee_bombers"] += 1
				if s["melee_bombers"] >= DEFUSED_BOMBERS:
					_award(killer, "defused")
			if kind == &"blast":
				var root := HitContext.root_id()
				_chains[root] = int(_chains.get(root, 0)) + 1
				if _chains[root] >= CHAIN_BOMBERS:
					_award(killer, "chain_reaction")
		"shooter":
			if enemy.has_method("is_dodging") and enemy.is_dodging():
				_award(killer, "too_slow")
		"charger":
			if melee and enemy.has_method("is_charging") and enemy.is_charging():
				_award(killer, "matador")
		"splitter":
			var pieces := int(enemy.get("split_count")) + (2 if enemy.is_elite else 0)
			if pieces > 0:
				_splits[enemy.get_instance_id()] = {"killer": killer, "at": _clock, "left": pieces}

	if enemy.is_elite:
		var times: Array = s["elites"]
		times.append(_clock)
		while not times.is_empty() and _clock - float(times[0]) > REGICIDE_WINDOW:
			times.pop_front()
		if times.size() >= REGICIDE_ELITES:
			_award(killer, "regicide")


# In a lane shared by several games only the host's enemies are real, so the
# others count kit kills by the hits that should have killed.
func mirror_killed(killer: Node, enemy: Node) -> void:
	if killer is Player and _tracked(killer):
		kit_goals.enemy_killed(killer, enemy,
			Enemy.melee_striker == killer and HitContext.kind() != &"blast")


## Anyone's kill counts for the pieces; a piece that leaves another way (the
## tide) spoils it.
func _split_piece_died(enemy: Node) -> void:
	if not enemy.has_meta(&"split_from"):
		return
	var id := int(enemy.get_meta(&"split_from"))
	if not _splits.has(id):
		return
	var split: Dictionary = _splits[id]
	split["left"] = int(split["left"]) - 1
	if int(split["left"]) <= 0:
		_splits.erase(id)
		if _clock - float(split["at"]) <= SPLIT_WINDOW:
			_award(split["killer"], "splitsville")


## Only the last few keys matter (one shot, one swing at a time), so the table is
## kept small.
static func count_up(table: Dictionary, key: int) -> int:
	if not table.has(key) and table.size() >= 16:
		table.clear()
	table[key] = int(table.get(key, 0)) + 1
	return table[key]


static func _type_of(enemy: Node) -> String:
	var script: Script = enemy.get_script()
	return script.resource_path.get_file().get_basename() if script else ""


func orb_finished(player: Node, hits: int) -> void:
	if is_instance_valid(player) and _tracked(player) and player.class_id == "mage" \
			and hits >= CROWD_SURFER_HITS:
		_award(player, "crowd_surfer")


## Called before the vent's hit lands, so its own kills count.
func vented(player: Node, enemies: Array) -> void:
	if not _tracked(player) or player.class_id != "tank" or enemies.is_empty():
		return
	var ids := {}
	for e: Node in enemies:
		ids[e.get_instance_id()] = true
	var vents: Array = _st[player]["vents"]
	vents.append({"at": _clock, "ids": ids, "kills": 0})
	while vents.size() > 4:
		vents.pop_front()


func _vent_kill(killer: Node, s: Dictionary, enemy: Node) -> void:
	var id := enemy.get_instance_id()
	for v: Dictionary in s["vents"]:
		if _clock - float(v["at"]) > FLASHOVER_WINDOW or not v["ids"].has(id):
			continue
		v["ids"].erase(id)
		v["kills"] = int(v["kills"]) + 1
		if int(v["kills"]) >= FLASHOVER_KILLS:
			_award(killer, "flashover")
		return


func pickup(collector: Node) -> void:
	if not _tracked(collector) or collector.class_id != "scavenger":
		return
	var times: Array = _st[collector]["pickups"]
	times.append(_clock)
	while not times.is_empty() and _clock - float(times[0]) > HOOVER_WINDOW:
		times.pop_front()
	if times.size() >= HOOVER_PICKUPS:
		_award(collector, "hoover")


func shield_shove(player: Node, enemy: Node) -> void:
	if not _tracked(player) or player.class_id != "brawler":
		return
	var shoved: Dictionary = _st[player]["shoved"]
	shoved[enemy.get_instance_id()] = true
	if shoved.size() >= SHIELD_SHOVES:
		_award(player, "bouncer")


func riposte_block(player: Node) -> void:
	if not _tracked(player) or player.class_id != "duelist":
		return
	_st[player]["ripostes"] += 1
	if _st[player]["ripostes"] >= RIPOSTE_BLOCKS:
		_award(player, "en_garde")


func boss_hit(player: Node, melee: bool) -> void:
	if _st.has(player):
		_boss_hit = {"player": player, "melee": melee, "at": _clock}


func shark_killed(player: Node) -> void:
	if not _tracked(player):
		return
	_st[player]["sharks"] += 1
	if _st[player]["sharks"] >= SHARK_KILLS:
		_award(player, "fin_ished")


func run_over(_player: Node) -> void:
	_run_over = true


func revived(player: Node, reviver: Node) -> void:
	_add(player, "nine_lives", 1)
	if reviver != null and reviver != player:
		_count_revive(reviver)


func revived_remote(reviver: Node, squad: int) -> void:
	_count_revive(reviver)
	if Squads.is_active() and Squads.team_of(squad) != Squads.my_team():
		_award(reviver, "good_samaritan")


func _count_revive(reviver: Node) -> void:
	if not _tracked(reviver):
		return
	_award(reviver, "back_on_your_feet")
	_st[reviver]["revives"] += 1
	if _st[reviver]["revives"] >= LIFEGUARD_REVIVES:
		_award(reviver, "lifeguard")


func spent(player: Node, amount: int) -> void:
	if amount <= 0 or not _tracked(player):
		return
	_add(player, "brand_loyalty", amount)
	_st[player]["shop_spent"] += amount
	if _st[player]["shop_spent"] >= RETAIL_THERAPY_SPEND:
		_award(player, "retail_therapy")


## Once per pellet, so it's counted once per trigger pull.
func _on_shot_fired(shot: Node, player: Node) -> void:
	kit_goals.shot_fired(shot, player)
	if not active or not Guns.is_minigun(player.gun):
		return
	var s: Dictionary = _st[player]
	if int(s.get("last_pull", -1)) == shot.trigger_pull:
		return
	s["last_pull"] = shot.trigger_pull
	var times: Array = s["minigun_shots"]
	times.append(_clock)
	while _clock - float(times[0]) > BULLET_HOSE_WINDOW + 0.001:
		times.pop_front()
	if times.size() >= BULLET_HOSE_SHOTS:
		_award(player, "bullet_hose")


func airstrike_called(player: Node, rect: Rect2) -> void:
	if _st.has(player):
		_st[player]["airstrikes"].append([rect, _clock])


func remote_kill(player: Node, at: Vector2) -> void:
	if not _tracked(player):
		return
	var strikes: Array = _st[player]["airstrikes"]
	while not strikes.is_empty() and _clock - float(strikes[0][1]) > AIR_MAIL_WINDOW:
		strikes.pop_front()
	for strike: Array in strikes:
		if (strike[0] as Rect2).grow(8.0).has_point(at):
			_award(player, "air_mail")
			return


func tide_down(player: Node) -> void:
	_award(player, "left_behind")


func healed(healer: Node, amount: int) -> void:
	_add(healer, "band_aid_budget", amount)


func gift_bought(player: Node) -> void:
	_award(player, "secret_santa")


func _on_boss_defeated(boss: Node) -> void:
	var id := str(boss.info.get("id", ""))
	kit_goals.boss_defeated(id)
	var up: Array = _st.keys().filter(func(p: Node) -> bool:
		return is_instance_valid(p) and not p.is_dead())
	for player: Node in up:
		if player.health == 1:
			_award(player, "close_shave")
	var enrage := float(boss.enrage_at)
	if enrage > 0.0:
		for player: Node in up:
			if float(boss.defeated_at) >= enrage:
				_award(player, "clutch")
			if float(boss.defeated_at) <= enrage / 2.0:
				_award(player, "express_delivery")
	var finisher: Node = _boss_hit.get("player")
	var finished: bool = is_instance_valid(finisher) and _clock - float(_boss_hit.get("at", -INF)) <= FINISHER_WINDOW
	match id:
		"mole":
			if finished and _boss_hit.get("melee", false):
				_award(finisher, "whack_a_mole")
		"crusher":
			if not _run_over:
				for player: Node in _st:
					_award(player, "road_rules")
