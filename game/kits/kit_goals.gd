extends RefCounted
# Kits 2 and 3 only count for a player who owned kit 1 when the run started, or
# one run could unlock all three.

const ChallengeService := preload("res://game/challenges/challenge_service.gd")
const CharacterClasses := preload("res://game/player/character_classes.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Kits := preload("res://game/kits/kits.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")

const CAP_BOSS := "lighthouse"
const PENNY_PINCHER_BOSS := "lighthouse"
const CRASH_TEST_KILLS := 8
const STEADY_HANDS_SHOTS := 25
const DELEGATING_KILLS := 30
const FULL_HOUSE_KILLS := 6
const CRITICAL_MASS_KILLS := 8
const QUARANTINE_KILLS := 10
const RUNNING_HOT_KILLS := 30
const RUNNING_HOT_HEAT := 0.75
const SIGNED_FOR_STUNS := 8
const TOUCHE_ELITES := 3

var _tracker: Node
var _st := {}
var _boss_round := false
var _playing := false


func setup(tracker: Node) -> void:
	_tracker = tracker
	for player: Node in _tracker.game.all_players:
		_st[player] = {
			"owns_first": _has(player, Unlocks.KIT_STEPS[0]),
			"batches": {}, "shots": 0, "hot_kills": 0, "elites": 0,
			"turret_kills": 0, "own_kills": 0, "act_spent": 0,
		}


func round_started(shop_spent: Dictionary) -> void:
	_playing = true
	# The shop straight after a boss belongs to the act that just ended.
	var new_act := _boss_round
	_boss_round = false
	for player: Node in _st:
		var s: Dictionary = _st[player]
		s["batches"] = {}
		s["turret_kills"] = 0
		s["own_kills"] = 0
		s["act_spent"] = 0 if new_act else int(s["act_spent"]) + int(shop_spent.get(player, 0))


func boss_started() -> void:
	_boss_round = true


func round_ended() -> void:
	_playing = false
	if _boss_round:
		return
	for player: Node in _st:
		var s: Dictionary = _st[player]
		if _trying(player, "engineer") and int(s["turret_kills"]) >= DELEGATING_KILLS \
				and int(s["turret_kills"]) > int(s["own_kills"]):
			_complete(player)


func boss_defeated(id: String) -> void:
	if Global.current_mode() != Global.MODE_BRAID:
		return
	for player: Node in _st:
		if id == PENNY_PINCHER_BOSS and _trying(player, "scavenger") and _st[player]["act_spent"] == 0:
			_complete(player)
		if id == CAP_BOSS and _tracker.counts_for(player):
			player.raised_caps = CharacterClasses.raised_caps(player.class_id)
			_grant(player, Unlocks.CAP)


func campaign_won(score_multiplier: float) -> void:
	for player: Node in _st:
		if not _tracker.counts_for(player):
			continue
		_grant(player, Unlocks.KIT_STEPS[0])
		# Some mixes of modifiers add up to 1.7999999.
		if _st[player]["owns_first"] and score_multiplier > Unlocks.KIT_3_SCORE - 0.005:
			_grant(player, Unlocks.KIT_STEPS[2])


func enemy_killed(killer: Node, enemy: Node, melee: bool) -> void:
	if not _trying(killer, killer.class_id):
		return
	var s: Dictionary = _st[killer]
	var kind := HitContext.kind()
	var dealer := HitContext.by()
	if dealer == null:
		return
	var own_shot: bool = kind == &"shot" and not dealer.from_equipment
	match killer.class_id:
		"soldier":
			if kind == &"booby_trap" and _batch(s, dealer.get_instance_id()) >= CRASH_TEST_KILLS:
				_complete(killer)
		"engineer":
			var by_turret: bool = kind == &"shot" and Equipment.is_turret(str(dealer.source_kind))
			s["turret_kills" if by_turret else "own_kills"] += 1
		"brawler":
			if own_shot and _gun_type(killer) == "double_barrel" \
					and _batch(s, int(dealer.trigger_pull)) >= FULL_HOUSE_KILLS:
				_complete(killer)
		"mage":
			if own_shot and str(dealer.get("wave_art")) == "fireball" \
					and _batch(s, dealer.get_instance_id()) >= CRITICAL_MASS_KILLS:
				_complete(killer)
		"medic":
			if kind == &"plague" and _batch(s, int(dealer.batch)) >= QUARANTINE_KILLS:
				_complete(killer)
		"gunner":
			if (own_shot or kind == &"burn") and _gun_type(killer) == "redline_minigun" \
					and killer.heat >= RUNNING_HOT_HEAT:
				s["hot_kills"] += 1
				if s["hot_kills"] >= RUNNING_HOT_KILLS:
					_complete(killer)
		"duelist":
			if melee and enemy.is_elite and str(killer.melee.get("type", "")) == "rapier":
				s["elites"] += 1
				if s["elites"] >= TOUCHE_ELITES:
					_complete(killer)


func shot_fired(shot: Node, player: Node) -> void:
	if not _st.has(player):
		return
	if player.overheated:
		_st[player]["hot_kills"] = 0
	if player.class_id == "sniper" and _gun_type(player) == "marksman_rifle":
		shot.tree_exiting.connect(_shot_done.bind(shot, player))


# Clearing the field at the end of a round takes away shots that never got to
# hit or miss anything.
func _shot_done(shot: Node, player: Node) -> void:
	if not _playing or not is_instance_valid(player) or not _trying(player, "sniper"):
		return
	if shot.enemies_hit > 0:
		_st[player]["shots"] += 1
		if _st[player]["shots"] >= STEADY_HANDS_SHOTS:
			_complete(player)
	elif not shot.boss_hit:
		_st[player]["shots"] = 0


func slam_landed(player: Node, stunned: int) -> void:
	if _trying(player, "tank") and stunned >= SIGNED_FOR_STUNS:
		_complete(player)


func hurt(player: Node) -> void:
	if _st.has(player):
		_st[player]["elites"] = 0


func _trying(player: Node, class_id: String) -> bool:
	return _st.has(player) and player.class_id == class_id and _st[player]["owns_first"] \
		and player.kit == _first_kit(class_id).get("id") \
		and Global.current_mode() == Global.MODE_BRAID and _tracker.counts_for(player)


func _complete(player: Node) -> void:
	_tracker.award(player, _first_kit(player.class_id)["challenge"])
	_grant(player, Unlocks.KIT_STEPS[1])


func _grant(player: Node, step: String) -> void:
	Global.unlocks.grant(ChallengeService.who_for_player(player), player.class_id, step)


func _has(player: Node, step: String) -> bool:
	return Global.unlocks.has(ChallengeService.who_for_player(player), player.class_id, step)


static func _first_kit(class_id: String) -> Dictionary:
	var kits := Kits.of_class(class_id)
	return kits[0] if not kits.is_empty() else {}


static func _gun_type(player: Node) -> String:
	return str(player.gun.get("type", ""))


static func _batch(s: Dictionary, key: int) -> int:
	return ChallengeTracker.count_up(s["batches"], key)
