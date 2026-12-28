class_name ChallengeTracker
extends Node
## Watches a game for challenges our players earn (the list:
## scripts/challenges/challenge_list.gd; earning and keeping them:
## Global.challenges, scripts/challenges/challenge_service.gd).
##
## GameBase adds one once its players are in (setup). The games tell it when
## rounds (arena waves, Campaign chapters and boss fights) start and end
## (round_started, round_ended), when the run is won (game_won) and which
## boss is fighting (watch_boss). GameBase passes on our enemies' deaths
## (enemy_killed), revives and pickups. Everything else reports from where
## it happens, finding the tracker with find(): swings (MeleeSwing), Riot
## Shield shoves, Riposte blocks, hits on a boss, sharks, the Crusher running
## players over, heals, Gift purchases, and the bosses' one-off awards
## (award: Safecracker, Spare Tire, Friendly Fire), shop spending, airstrikes
## called from pads and the kills they bring back, and the tide knocking
## players out.
##
## How an enemy died comes from HitContext (scripts/challenges/hit_context.gd):
## the shot, swing, blast or equipment dealing the killing hit.
##
## The summary after each round lists what our players earned since the last
## one (take_earned), and the end-of-run screen the whole run's
## (earned_this_run).
##
## Only our own players earn (each computer in a Squads game tracks its own),
## and not in test runs: whatever doesn't go in the high scores
## (GameBase._records_high_scores: Boss Test, strip tests, dummy squads,
## NPC players) earns nothing here either, and neither does the sandbox
## class.

const ChallengeService := preload("res://scripts/challenges/challenge_service.gd")
const ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
const BossBody := preload("res://scripts/bosses/boss_body.gd")
const Rarity := preload("res://scripts/rarity.gd")

## The numbers in the challenge texts (ChallengeList).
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
## Flashover: enemies one Afterburner vent caught, killed by its Tank
## within the window.
const FLASHOVER_KILLS := 8
const FLASHOVER_WINDOW := 4.0
const RIPOSTE_BLOCKS := 10
const DEFUSED_BOMBERS := 5
const CHAIN_BOMBERS := 3
const REGICIDE_ELITES := 3
const REGICIDE_WINDOW := 5.0
const SPLIT_WINDOW := 2.0
## Arena waves from this one (1-based) count for Untouchable.
const UNTOUCHABLE_FROM_WAVE := 10
const SHARK_KILLS := 3
const LIFEGUARD_REVIVES := 3
## Conscientious Objector: the rest of the team must kill at least this many.
const OBJECTOR_TEAM_KILLS := 10
## A boss "finished" by one of our hits: that hit came this soon before it
## fell (a boss takes its damage in reports, a moment after the hits).
const FINISHER_WINDOW := 1.5
## Speed / armor / knockback: the extremes Zoomies, Wet Tissue and
## Repulsive ask for.
const MAX_ATTRIBUTE := 100
const RETAIL_THERAPY_SPEND := 1000
## Bullet Hose: Minigun shots within the window. (A gun fires at most once a
## physics frame, so this is every frame for a second.)
const BULLET_HOSE_SHOTS := 60
const BULLET_HOSE_WINDOW := 1.0
const AIR_TRAFFIC_DRONES := 8
## Air Mail: a kill another squad's game credits us with, inside the box of
## an airstrike one of ours called this recently (its warning, the bombs
## landing and the messages both ways).
const AIR_MAIL_WINDOW := 4.0
## Seconds between checks of things that last (attributes, sleeping
## enemies, cloaks, weapons).
const POLL_INTERVAL := 0.25

## The game (GameBase).
var game: Node
## Whether this game counts (see the top). Worked out when it starts and
## at every round.
var active := false
## Seconds of play (stops while the game is paused).
var _clock := 0.0
var _poll := 0.0
## Our player -> their state for this run (see _new_state).
var _st := {}
## A chain of bombers (HitContext root id) -> bombers its blasts set off.
var _chains := {}
## A splitter killed by one of ours (its instance id) -> {"killer", "at",
## "left": pieces still alive}.
var _splits := {}
## The boss being fought (watch_boss), whether its defeat was dealt with, the
## last hit one of ours landed on it {"player", "melee", "at"}, and whether
## the Crusher ran any of ours over.
var _boss: Node
var _boss_done := false
var _boss_hit := {}
var _run_over := false
## This round counts for Untouchable.
var _untouchable_round := false
## Our player -> the challenges (ChallengeList entries) they've earned since
## the last take_earned(), in order.
var _earned := {}
## The same since the run started.
var _run_earned := {}


## The game's tracker, from any node in it (null if there's none).
static func find(node: Node) -> ChallengeTracker:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(&"challenge_tracker") as ChallengeTracker


func _ready() -> void:
	add_to_group(&"challenge_tracker")


## Starts watching `game_node`'s players (call once they're spawned).
func setup(game_node: Node) -> void:
	game = game_node
	for player: Node in game.all_players:
		_st[player] = _new_state(player)
		player.health_changed.connect(_on_health_changed.bind(player))
		player.shot_fired.connect(_on_shot_fired.bind(player))
	Global.challenges.earned.connect(_on_earned)
	active = _counts()


func _exit_tree() -> void:
	Global.challenges.flush()


func _counts() -> bool:
	return game != null and game.has_method("_records_high_scores") and game._records_high_scores()


func _new_state(player: Node) -> Dictionary:
	return {
		"health": player.health,
		# This round.
		"hurt": false, "kills_at": player.kills, "deaths_at": player.deaths,
		"turret_kills": 0, "shoved": {}, "ripostes": 0, "revives": 0,
		# This run.
		"melee_bombers": 0, "streak": 0, "sharks": 0,
		# Short-lived: trigger pull / swing / strike -> kills so far; recent
		# Afterburner vents {"at", "ids" (caught, not yet killed), "kills"}.
		"pulls": {}, "swings": {}, "strikes": {}, "vents": [],
		# _clock times of recent pickups and elite kills.
		"pickups": [], "elites": [],
		# Kills already added to Pest Control; spent since the round started
		# (this round's shop visit comes after it); _clock times of recent
		# Minigun shots; airstrikes called [rect, _clock].
		"kills_counted": player.kills, "shop_spent": 0, "minigun_shots": [], "airstrikes": [],
	}


## Whether `player` can earn here: one of ours, a person, not the sandbox class.
func _tracked(player: Node) -> bool:
	return active and is_instance_valid(player) and _st.has(player) and player.bot == null \
		and not player.dummy and player.class_id != "custom"


func _award(player: Node, id: String) -> void:
	if _tracked(player):
		Global.challenges.unlock(ChallengeService.who_for_player(player), id)


func _add(player: Node, id: String, amount: int) -> void:
	if _tracked(player):
		Global.challenges.add_progress(ChallengeService.who_for_player(player), id, amount)


## A challenge `player` (one of ours) just earned, decided where it happened
## (the Vault's keypad, the Crusher's wheels...).
func award(player: Node, id: String) -> void:
	_award(player, id)


func _on_earned(who: Dictionary, id: String) -> void:
	for player: Node in _st:
		if is_instance_valid(player) and ChallengeService.who_for_player(player)["key"] == who.get("key"):
			for list: Dictionary in [_earned, _run_earned]:
				if not list.has(player):
					list[player] = []
				list[player].append(ChallengeList.find(id))


## Our player -> [the challenges (ChallengeList entries) they've earned] since
## this was last asked: the summary before each shop does. So one earned in
## that shop is on the next.
func take_earned() -> Dictionary:
	var taken := _earned
	_earned = {}
	return taken


## The challenges (ChallengeList entries) `player` has earned this run, in
## order (a copy).
func earned_this_run(player: Node) -> Array:
	return (_run_earned.get(player, []) as Array).duplicate()


# --- Rounds and the run -----------------------------------------------------------

## A round (an arena wave, a Campaign chapter or boss fight) starts.
## `untouchable`: getting through it unhurt earns Untouchable.
func round_started(untouchable: bool) -> void:
	active = _counts()
	HitContext.clear()
	DamageStats.clear()
	_untouchable_round = untouchable
	_chains.clear()
	_splits.clear()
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


## The round just ended with our squad through it (before anyone's healed or
## revived for the next).
func round_ended() -> void:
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


## The run was won. `beat_the_game`: the whole Campaign, or a full Standard
## arena run (the diplomas; You're Welcome).
func game_won(beat_the_game: bool) -> void:
	if beat_the_game:
		for player: Node in _st:
			_award(player, ChallengeList.diploma_id(player.class_id))
			_award(player, "youre_welcome")
	Global.challenges.flush()


## `boss` (scripts/bosses/boss.gd) is the fight this round.
func watch_boss(boss: Node) -> void:
	_boss = boss
	_boss_done = false
	_boss_hit = {}
	_run_over = false
	for player: Node in _st:
		_st[player]["sharks"] = 0


# --- Every frame ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not active:
		return
	_clock += delta
	for player: Node in _st:
		if not is_instance_valid(player):
			continue
		# Don't Let Go: the streak ends the moment the trigger's let go.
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


## Things that hold for a while: attributes, weapons, sleeping or searching
## enemies.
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
	s["health"] = health


# --- Kills ------------------------------------------------------------------------

## One of our enemies died, finished off by our `killer` (null for nobody:
## a bomber's own fuse, the tide). Called while the killing hit is still
## being dealt (HitContext).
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

	# One shot (a trigger pull: every pellet of it) / one swing.
	if kind == &"shot" and dealer != null and not dealer.from_equipment:
		var pull: int = dealer.trigger_pull if dealer.trigger_pull >= 0 else -dealer.get_instance_id()
		if _count_up(s["pulls"], pull) >= KEBAB_KILLS:
			_award(killer, "shish_kebab")
		if killer.class_id == "sniper" and int(dealer.bounces) >= TRICK_SHOT_BOUNCES:
			_award(killer, "trick_shot")
	elif kind == &"swing" and dealer != null:
		if _count_up(s["swings"], dealer.get_instance_id()) >= MOWER_KILLS:
			_award(killer, "lawnmower")
	elif kind == &"air_strike" and dealer != null and killer.class_id == "soldier":
		if _count_up(s["strikes"], dealer.get_instance_id()) >= DANGER_CLOSE_KILLS:
			_award(killer, "danger_close")
	if kind == &"shot" and dealer != null and dealer.from_equipment \
			and dealer.source_kind == "turret" and killer.class_id == "engineer":
		s["turret_kills"] += 1
		if s["turret_kills"] >= TURRET_KILLS:
			_award(killer, "middle_management")

	# Don't Let Go: a kill while the trigger's still held from the last.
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


## A splitter's piece died: if its splitter's killer is still in time and
## this was the last piece, Splitsville. (Anyone's kill counts for the
## pieces; a piece that leaves another way, the tide, spoils it.)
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


## Adds one to `table[key]` and returns it. Keeps the table small (only the
## last few keys matter: one shot, one swing at a time).
static func _count_up(table: Dictionary, key: int) -> int:
	if not table.has(key) and table.size() >= 16:
		table.clear()
	table[key] = int(table.get(key, 0)) + 1
	return table[key]


## An enemy's type from its script ("bomber", "charger"...).
static func _type_of(enemy: Node) -> String:
	var script: Script = enemy.get_script()
	return script.resource_path.get_file().get_basename() if script else ""


# --- Things reported from where they happen ---------------------------------------

## One of `player`'s Arcane Orbs popped, having hit `hits` enemies on its
## way (ModShot). Crowd Surfer: a Mage's orb through a crowd.
func orb_finished(player: Node, hits: int) -> void:
	if is_instance_valid(player) and _tracked(player) and player.class_id == "mage" \
			and hits >= CROWD_SURFER_HITS:
		_award(player, "crowd_surfer")


## `player`'s Afterburner vented (class_mod_fx.gd), catching `enemies`
## (before its hit lands). Flashover counts their deaths (_vent_kill).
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


## Flashover: `killer` killed `enemy`, which one of their vents caught
## within FLASHOVER_WINDOW s (by anything: the vent, the fire it set, a
## swing...).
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


## `collector` (one of ours) picked up a resource.
func pickup(collector: Node) -> void:
	if not _tracked(collector) or collector.class_id != "scavenger":
		return
	var times: Array = _st[collector]["pickups"]
	times.append(_clock)
	while not times.is_empty() and _clock - float(times[0]) > HOOVER_WINDOW:
		times.pop_front()
	if times.size() >= HOOVER_PICKUPS:
		_award(collector, "hoover")


## `player`'s Riot Shield shoved and bashed `enemy`.
func shield_shove(player: Node, enemy: Node) -> void:
	if not _tracked(player) or player.class_id != "brawler":
		return
	var shoved: Dictionary = _st[player]["shoved"]
	shoved[enemy.get_instance_id()] = true
	if shoved.size() >= SHIELD_SHOVES:
		_award(player, "bouncer")


## `player` blocked a hit with Riposte.
func riposte_block(player: Node) -> void:
	if not _tracked(player) or player.class_id != "duelist":
		return
	_st[player]["ripostes"] += 1
	if _st[player]["ripostes"] >= RIPOSTE_BLOCKS:
		_award(player, "en_garde")


## One of our players hit the boss (Boss.on_body_hit); `melee` if it was a
## melee hit.
func boss_hit(player: Node, melee: bool) -> void:
	if _st.has(player):
		_boss_hit = {"player": player, "melee": melee, "at": _clock}


## `player` finished off one of the Lighthouse's sharks (only ever hittable
## mid-leap).
func shark_killed(player: Node) -> void:
	if not _tracked(player):
		return
	_st[player]["sharks"] += 1
	if _st[player]["sharks"] >= SHARK_KILLS:
		_award(player, "fin_ished")


## The Crusher ran over one of our players.
func run_over(_player: Node) -> void:
	_run_over = true


## Our `player` was revived, by `reviver` if that was one of ours (null:
## someone else, another squad's player or their Healing Bubble).
func revived(player: Node, reviver: Node) -> void:
	_add(player, "nine_lives", 1)
	if reviver != null and reviver != player:
		_count_revive(reviver)


## Our `reviver` brought back a player of squad `squad`'s (another game's).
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


## `healer` (one of ours) gave back `amount` half hearts.
## `player` (ours) spent `amount` resources in the shop.
func spent(player: Node, amount: int) -> void:
	if amount <= 0 or not _tracked(player):
		return
	_add(player, "brand_loyalty", amount)
	_st[player]["shop_spent"] += amount
	if _st[player]["shop_spent"] >= RETAIL_THERAPY_SPEND:
		_award(player, "retail_therapy")


## One of `player`'s shots left their gun (once per pellet: counted once
## per trigger pull).
func _on_shot_fired(shot: Node, player: Node) -> void:
	if not active or str(player.gun.get("type", "")) != "minigun":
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


## `player` (ours) called an airstrike on `rect` from a Campaign pad.
func airstrike_called(player: Node, rect: Rect2) -> void:
	if _st.has(player):
		_st[player]["airstrikes"].append([rect, _clock])


## Another squad's game credited `player` (ours) with a kill at `at`.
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


## The Campaign's tide knocked `player` out.
func tide_down(player: Node) -> void:
	_award(player, "left_behind")


func healed(healer: Node, amount: int) -> void:
	_add(healer, "band_aid_budget", amount)


## `player` bought a Gift.
func gift_bought(player: Node) -> void:
	_award(player, "secret_santa")


# --- Bosses -----------------------------------------------------------------------

func _on_boss_defeated(boss: Node) -> void:
	var id := str(boss.info.get("id", ""))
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
