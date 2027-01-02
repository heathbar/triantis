extends "res://tests/test_case.gd"

const CharacterClasses := preload("res://game/player/character_classes.gd")
const ChallengeList := preload("res://game/challenges/challenge_list.gd")
const ChallengeService := preload("res://game/challenges/challenge_service.gd")
const CharacterSelect := preload("res://game/ui/character_select.gd")
const ClassMod := preload("res://game/class_mods/class_mod.gd")
const ClassModFx := preload("res://game/class_mods/class_mod_fx.gd")
const Dot := preload("res://game/class_mods/mod_dot.gd")
const Equipment := preload("res://game/equipment/equipment.gd")
const Guns := preload("res://game/weapons/guns.gd")
const Items := preload("res://game/items/items.gd")
const Kits := preload("res://game/kits/kits.gd")
const Melee := preload("res://game/weapons/melee.gd")
const PlayerStats := preload("res://game/ui/player_stats.gd")
const Projectile := preload("res://game/weapons/projectile.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")
const WaveSummary := preload("res://game/ui/wave_summary.gd")
const CHARACTER_SELECT_SCENE := preload("res://game/ui/character_select.tscn")
const PLAYER_SCENE := "res://game/player/player.tscn"
const RUNNER_SCENE := "res://game/enemies/runner.tscn"

var _was_mode := ""
# One each: a file's last test is still going as the next file's first starts.
var _profiles := "user://%s.cfg" % get_script().resource_path.get_file().get_basename()


class FakeGame extends GameBase:
	var mult := 1.0

	func _init() -> void:
		for made: Array in [["Camera2D", Camera2D.new()], ["Players", Node2D.new()],
				["HUD", CanvasLayer.new()], ["PixelView", CanvasLayer.new()]]:
			made[1].name = made[0]
			add_child(made[1])
		var container := SubViewportContainer.new()
		container.name = "Container"
		get_node("PixelView").add_child(container)
		var view := SubViewport.new()
		view.name = "Viewport"
		container.add_child(view)

	func world_mouse_position() -> Vector2:
		return Vector2.ZERO

	func _records_high_scores() -> bool:
		return true

	func score_multiplier() -> float:
		return mult

	func is_wave_running() -> bool:
		return true

	func shot_bounds() -> Rect2:
		return Rect2()

	func max_player_spread() -> Vector2:
		return Vector2(1000, 1000)

	func spread_anchors() -> Array:
		return []


class FakeShot extends RefCounted:
	var from_equipment := false
	var trigger_pull := -1
	var bounces := 0
	var source_kind := ""
	var wave_art := ""


class FakeBoss extends Node:
	var info := {}
	var enrage_at := 0.0
	var defeated_at := 1.0

	func is_defeated() -> bool:
		return defeated_at >= 0.0


func _enter_tree() -> void:
	use_test_profiles(_profiles)
	Global.challenges.reset_session()
	Global.unlocks.reset_session()
	HitContext.clear()
	_was_mode = Global.game_mode
	Global.game_mode = Global.MODE_BRAID


func _exit_tree() -> void:
	Global.game_mode = _was_mode
	release_test_profiles(_profiles)
	Global.challenges.reset_session()
	Global.unlocks.reset_session()
	HitContext.clear()


func _game(classes: Array, kits: Array = []) -> Array:
	var game := FakeGame.new()
	add_child(game)
	game.class_mod_fx = ClassModFx.new()
	game.class_mod_fx.game = game
	game.add_child(game.class_mod_fx)
	for i in classes.size():
		var player: Node = load(PLAYER_SCENE).instantiate()
		player.player_index = i
		player.class_id = classes[i]
		player.kit = kits[i] if i < kits.size() else ""
		var loadout := Global.loadout_for_character(Global.character_of_class(classes[i]), player.kit)
		player.attributes = loadout["attributes"]
		player.gun_id = loadout["gun"]
		player.melee_id = loadout["melee"]
		player.equipment_id = loadout["equipment"]
		player.position = Vector2(-200 - 20 * i, 0)
		player.game = game
		game.add_child(player)
		game.all_players.append(player)
	var tracker := ChallengeTracker.new()
	game.add_child(tracker)
	tracker.setup(game)
	return [game, tracker]


func _owner_game(class_id: String, kit := "first") -> Array:
	var who := {"profile": "", "key": "guest:0", "name": "", "color": Color.WHITE}
	Global.unlocks.grant(who, class_id, "kit1")
	return _game([class_id], [Kits.of_class(class_id)[0]["id"] if kit == "first" else kit])


func _has(player: Node, step: String) -> bool:
	return Global.unlocks.has(ChallengeService.who_for_player(player), player.class_id, step)


func _done(setup: Array) -> bool:
	var player: Node = setup[0].all_players[0]
	var id: String = Kits.of_class(player.class_id)[0]["challenge"]
	var earned: bool = Global.challenges.has_earned(ChallengeService.who_for_player(player), id)
	check_eq(earned, _has(player, "kit2"), "the challenge and kit 2 come together")
	return earned


func _beat(tracker: ChallengeTracker, id: String) -> void:
	var boss := FakeBoss.new()
	boss.info = {"id": id}
	tracker.watch_boss(boss)
	tracker._on_boss_defeated(boss)
	boss.free()


func _shot(pull: int) -> FakeShot:
	var shot := FakeShot.new()
	shot.trigger_pull = pull
	return shot


func _fire(setup: Array, hits: int, at_boss := false) -> void:
	var shot := Projectile.new()
	shot.enemies_hit = hits
	shot.boss_hit = at_boss
	setup[0].add_child(shot)
	setup[1].kit_goals.shot_fired(shot, setup[0].all_players[0])
	shot.free()


func _kill(setup: Array, kind: StringName, dealer: Object, melee := false, elite := false) -> void:
	var enemy: Node = load(RUNNER_SCENE).instantiate()
	enemy.is_elite = elite
	var player: Node = setup[0].all_players[0]
	var outer: Node = Enemy.melee_striker
	if melee:
		Enemy.melee_striker = player
	HitContext.push(kind, dealer)
	setup[1].enemy_killed(player, enemy)
	HitContext.pop()
	Enemy.melee_striker = outer
	enemy.free()


func _runner(game: Node, at: Vector2, health: int) -> Node:
	var enemy: Node = load(RUNNER_SCENE).instantiate()
	enemy.max_health = health
	enemy.position = at
	game.add_child(enemy)
	return enemy


func _place(game: Node, id: String, at: Vector2) -> Node:
	var item := Equipment.find(id)
	var player: Node = game.all_players[0]
	var placed := Equipment.create(item, player, Equipment.stats(item, 0))
	placed.position = at
	game.add_child(placed)
	return placed


func _clear(game: Node) -> void:
	await get_tree().process_frame
	game.free()
