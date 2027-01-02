extends "res://tests/siege_defense_case.gd"

const Kits := preload("res://game/kits/kits.gd")
const SiegeTargeting := preload("res://game/siege/siege_targeting.gd")
const ResourcePickup := preload("res://game/items/resource_pickup.gd")


func test_a_kit_and_raised_cap_come_along() -> void:
	await _start_kit("mage", "fireball", true)
	check_eq(_player().gun_id, "scrap_fire_staff", "the kit's weapon")
	check_eq(_player().stat_cap("fire_rate"), 105, "and the raised cap")
	_stop()


func test_every_kit_survives_a_fight() -> void:
	for class_id: String in Kits.KITS:
		for kit: Dictionary in Kits.of_class(class_id):
			await _start_kit(class_id, kit["id"])
			var player := _player()
			player.place_at(_open_plate().global_position)
			player.body.rotation = 0.0
			for i in 6:
				_enemy(player.global_position + Vector2(24 + 9 * i, 6 * (i % 3) - 6), "brute" if i < 2 else "enemy", i < 2)
			for i in 90:
				player.extend_invulnerability(1.0)
				if i % 45 == 0:
					player.recharge_equipment()
					player.use_equipment()
				if i % 15 == 0:
					player._try_melee()
				if i % 6 == 0:
					var nearest: Node2D = _game.crowd.nearest(player.global_position, 999.0)
					if nearest:
						player.body.rotation = player.global_position.angle_to_point(nearest.global_position)
						player._shoot(Vector2.from_angle(player.body.rotation))
				await get_tree().physics_frame
			var dealt := 0
			for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
				dealt += _hurt(enemy)
				check(_game.map.is_floor_at(enemy.global_position), "%s: everyone's still on the map" % kit["id"])
			check(dealt > 0, "%s hurts them" % kit["id"])
			check(_game.map.is_floor_at(player.global_position), "%s: so is the player" % kit["id"])
			_game._clear_field()
			_game.state = _game.State.BUILD
			await _frames(3)
			_stop()
			await _frames(1)


func test_enemies_lose_sight_of_a_hidden_player() -> void:
	await _start_kit("sniper", "ghillie_suit")
	var enemy := _enemy(_player().global_position + Vector2(50, 0), "brute")
	check_eq(_game.targeting.pick(enemy), _player(), "in plain sight")
	_player().recharge_equipment()
	_player().use_equipment()
	await _frames(2)
	check(_player().is_in_group(&"cloaked"), "hidden")
	check_eq(_game.targeting.pick(enemy), _game.crystal, "it goes for the crystal")
	_stop()


func test_decoys_draw_enemies_off() -> void:
	for made: Array in [["soldier", "booby_trap"], ["mage", "smoke_and_mirrors"]]:
		await _start_kit(made[0], made[1])
		_player().recharge_equipment()
		_player().use_equipment()
		await _frames(2)
		var decoy := get_tree().get_first_node_in_group("decoys")
		var enemy := _enemy(decoy.global_position + Vector2(60, 0), "enemy")
		check_eq(enemy._pick_target(), decoy, "%s draws it" % made[1])
		_stop()
		await _frames(1)


func test_mining_is_thinned_like_any_drop() -> void:
	await _start_kit("scavenger", "prospector")
	var dropped := [0]
	_game.child_entered_tree.connect(func(node: Node) -> void: dropped[0] += int(node is ResourcePickup))
	for i in 600:
		_game.drop_mined(_player().global_position + Vector2(0, 400))
	await _frames(1)
	check_near(dropped[0], 600.0 * SiegeTuning.DROPS / SiegeTuning.ENEMY_COUNT, "about a third", 60.0)
	_stop()


func _start_kit(class_id: String, kit: String, raised_cap := false) -> void:
	_kit = {"character": Global.character_of_class(class_id), "kit": kit, "raised_cap": raised_cap}
	await _start()
	_kit = {}
