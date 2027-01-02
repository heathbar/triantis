extends "res://tests/test_case.gd"

const CharacterClasses := preload("res://game/player/character_classes.gd")
const Items := preload("res://game/items/items.gd")
const Guns := preload("res://game/weapons/guns.gd")


func test_stat_multiplier_ends() -> void:
	check_near(CharacterClasses.stat_multiplier(0), 1.0, "average")
	check_near(CharacterClasses.stat_multiplier(100), CharacterClasses.STAT_MULT_MAX, "+100")
	check_near(CharacterClasses.stat_multiplier(-100), CharacterClasses.STAT_MULT_MIN, "-100")
	var ends := {
		"speed": [CharacterClasses.SPEED_MULT_MIN, CharacterClasses.SPEED_MULT_MAX],
		"harvesting": [CharacterClasses.HARVEST_MULT_MIN, CharacterClasses.HARVEST_MULT_MAX],
	}
	for id in ends:
		check_near(CharacterClasses.stat_multiplier(-100, id), ends[id][0], "%s's own -100 end" % id)
		check_near(CharacterClasses.stat_multiplier(100, id), ends[id][1], "%s's own +100 end" % id)
		check_near(CharacterClasses.stat_multiplier(0, id), 1.0, "%s's average" % id)
	check_near(CharacterClasses.stat_multiplier(120) / CharacterClasses.stat_multiplier(100),
		CharacterClasses.stat_multiplier(20), "20 more is worth as much past +100")


func test_armor_past_the_cap() -> void:
	check(CharacterClasses.block_chance(140) > CharacterClasses.block_chance(105), "still worth having")
	check_near(CharacterClasses.block_chance(150), 0.9, "up to 90%")
	check_near(CharacterClasses.block_chance(400), 0.9, "and never more")


func test_stat_multiplier_rises() -> void:
	var last := 0.0
	for value in range(-100, 101, 10):
		var mult := CharacterClasses.stat_multiplier(value)
		check(mult > last, "multiplier at %d is above the one before" % value)
		last = mult


func test_prices_rise_with_waves() -> void:
	var item := Items.find("extra_heart")
	check(not item.is_empty(), "extra_heart exists")
	check_eq(Items.price(item, 1), int(item["cost"]), "the first shop charges the listed cost")
	check_eq(Items.price(item, 0), int(item["cost"]), "and so does the shop before wave 1")
	var last := 0
	for waves_done in range(1, 20):
		var price := Items.price(item, waves_done)
		check(price >= last, "price after %d waves doesn't drop" % waves_done)
		last = price


func test_reroll_cost_doubles() -> void:
	var first := Items.reroll_cost(0, 1)
	check_eq(first, Items.REROLL_BASE_COST, "first re-roll")
	check_eq(Items.reroll_cost(1, 1), first * 2, "second re-roll")
	check_eq(Items.reroll_cost(2, 1), first * 4, "third re-roll")


func test_every_gun_tier_fires_slower_than_a_frame_or_at_it() -> void:
	# The player fires at most once per physics frame (player.gd _shoot), so a
	# gun faster than that couldn't reach its stated rate.
	var frame := 1.0 / float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60))
	for gun: Dictionary in Guns.LIST:
		check(float(gun["interval"]) >= frame, "%s fires every %s s" % [gun["id"], gun["interval"]])


func test_weapons_are_never_sold() -> void:
	for item: Dictionary in Items.all():
		check(not item.has("gun") and not item.has("melee"),
			"%s: every class keeps its starting weapons" % item.get("id", "?"))


func test_healing_bubble_speeds_up_with_the_wave() -> void:
	const Equipment := preload("res://game/equipment/equipment.gd")
	var bubble := Equipment.find("healing_bubble")
	var base: float = bubble["heal_time"]
	var speedup: Dictionary = Equipment.WAVE_SPEEDUP["heal_time"]
	check_near(Equipment.stats(bubble, 0, 1.0)["heal_time"], base, "wave 1 heals at its base rate")
	var w10: float = Equipment.stats(bubble, 0, 2.23)["heal_time"]
	check(w10 < base and w10 > speedup["floor"], "wave 10 is faster, not yet the fastest: %.2f" % w10)
	# Wave 20 (enemy health x5.63): base / (1 + weight x 4.63), ~0.59s from 1.3s.
	var w20: float = maxf(base / (1.0 + speedup["weight"] * 4.63), speedup["floor"])
	check_near(Equipment.stats(bubble, 0, 5.63)["heal_time"], w20, "wave 20 heals faster still", 0.01)
	check(w20 < w10, "faster at wave 20 than wave 10")
	check_near(Equipment.stats(bubble, 0, 12.0)["heal_time"], speedup["floor"], "never faster than its floor")


func test_shop_shows_what_an_item_really_adds_past_the_caps() -> void:
	var player := _AttrHolder.new()
	player.attrs = {"speed": 95, "fire_rate": 100, "armor": -95, "range": 20, "lives": 1}
	check_eq(Items.effective_delta(player, "speed", 10), 5, "+95 speed: a +10 adds 5")
	check_eq(Items.effective_delta(player, "fire_rate", 10), 0, "+100 fire rate: nothing")
	check_eq(Items.effective_delta(player, "armor", -10), -5, "-95 armor: a -10 takes 5")
	check_eq(Items.effective_delta(player, "range", 15), 15, "room to spare: all of it")
	check_eq(Items.effective_delta(player, "lives", 1), 1, "hearts have no +100 cap")
	player.free()


class _AttrHolder:
	extends Node
	var attrs := {}
	var caps := {}

	func get_attribute(id: String) -> int:
		return attrs.get(id, 0)

	func stat_cap(id: String) -> int:
		return caps.get(id, CharacterClasses.MAX_VALUE)


func test_gift_share() -> void:
	check_eq(Items.gift_share(20), 16, "a Gift that cost 20 gives 16 each")
	check_eq(Items.gift_share(55), 44, "80% of whatever it cost")


func test_armor_in_the_red_risks_an_extra_half_heart() -> void:
	check_eq(CharacterClasses.extra_damage_chance(0), 0.0, "none at 0 armor")
	check_eq(CharacterClasses.extra_damage_chance(40), 0.0, "none with armor")
	check(is_equal_approx(CharacterClasses.extra_damage_chance(-5), 0.05), "5% at -5")
	check(is_equal_approx(CharacterClasses.extra_damage_chance(-100), 0.8), "80% at -100")
	check(is_equal_approx(CharacterClasses.extra_damage_chance(-150), 0.8), "capped at -100")
	check(is_equal_approx(CharacterClasses.extra_damage_chance(-1), 0.01), "1% a point to -5")
	var mid := CharacterClasses.extra_damage_chance(-50)
	check(mid > 0.05 and mid < 0.8, "in between at -50 (got %s)" % mid)
	var player: Player = load("res://game/player/player.tscn").instantiate()
	add_child(player)
	player.block_chance = 0.0
	player.extra_damage_chance = 1.0
	player.hurt_by(2)
	check_eq(player.health, player.max_health - 3, "a sure extra half heart on top of the hit")
	player.free()
