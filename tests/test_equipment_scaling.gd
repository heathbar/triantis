extends "res://tests/test_case.gd"

const Equipment := preload("res://game/equipment/equipment.gd")


func test_cooldown_thirds_at_max_engineering() -> void:
	check_near(Equipment.cooldown(100), 8.0, "24 s / 3")
	check_near(Equipment.cooldown(100, 9.0), 3.0, "own base / 3")
	check_near(Equipment.cooldown(0), 24.0, "unchanged at 0")
	check_near(Equipment.cooldown(-100), 40.0, "unchanged below 0")


func test_scale_rates() -> void:
	var ray := Equipment.find("freeze_ray")
	for eng in [100, -100, 50]:
		var base := Equipment.stats(ray, 0)
		var s := Equipment.stats(ray, eng)
		var p := Equipment.power(eng)
		check_near(s["freeze"], base["freeze"] * p, "freeze at the full rate (%d)" % eng)
		check_near(s["range"], base["range"] * sqrt(p), "range at half the rate (%d)" % eng)
