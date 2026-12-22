extends "res://tests/test_case.gd"
## Elite enemies (Enemy.make_elite): a full heart a hit, and a crown.

const EliteCrown := preload("res://scripts/enemyai/elite_crown.gd")
const SCENES := [
	"res://scenenodethings/enemy.tscn",
	"res://scenenodethings/enemies/runner.tscn",
	"res://scenenodethings/enemies/brute.tscn",
	"res://scenenodethings/enemies/charger.tscn",
	"res://scenenodethings/enemies/shooter.tscn",
	"res://scenenodethings/enemies/bomber.tscn",
	"res://scenenodethings/enemies/sprayer.tscn",
	"res://scenenodethings/enemies/splitter.tscn",
	"res://scenenodethings/enemies/swarmling.tscn",
	"res://scenenodethings/enemies/grenadier.tscn",
]


func test_elites_hit_for_a_full_heart_and_wear_a_crown() -> void:
	var scaling := PlayerScaling.new()
	for path: String in SCENES:
		var scene_name := path.get_file()
		var normal: Enemy = load(path).instantiate()
		var elite: Enemy = load(path).instantiate()
		elite.make_elite(scaling)
		for key in ["contact_damage", "bullet_damage", "spray_damage", "blast_damage"]:
			var base: Variant = normal.get(key)
			if base == null or int(base) == 0:
				check_eq(elite.get(key), base, "%s: %s stays %s" % [scene_name, key, base])
			else:
				check_eq(elite.get(key), maxi(int(base), Enemy.ELITE_DAMAGE),
					"%s: elite %s is a full heart" % [scene_name, key])
		var crowns := elite.get_children().filter(func(c: Node) -> bool: return c.get_script() == EliteCrown)
		check_eq(crowns.size(), 1, "%s: elite wears a crown" % scene_name)
		check(not normal.get_children().any(func(c: Node) -> bool: return c.get_script() == EliteCrown),
			"%s: a normal one doesn't" % scene_name)
		normal.free()
		elite.free()


func test_elite_shooters_fire_a_fan_of_three() -> void:
	var scaling := PlayerScaling.new()
	for elite_one in [false, true]:
		var world := Node2D.new()
		add_child(world)
		var shooter: Enemy = load("res://scenenodethings/enemies/shooter.tscn").instantiate()
		world.add_child(shooter)
		if elite_one:
			shooter.make_elite(scaling)
		shooter._fire(Vector2.RIGHT)
		var bullets := world.get_children().filter(func(c: Node) -> bool: return c != shooter)
		var angles: Array = bullets.map(func(b: Node) -> float: return rad_to_deg(b.direction.angle()))
		angles.sort()
		if elite_one:
			check_eq(bullets.size(), 3, "an elite fires three")
			if angles.size() == 3:
				check_near(angles[0], -15.0, "one 15° to one side")
				check_near(angles[1], 0.0, "one at the target")
				check_near(angles[2], 15.0, "one 15° to the other")
			check(bullets.all(func(b: Node) -> bool: return b.damage == Enemy.ELITE_DAMAGE),
				"each a full heart")
		else:
			check_eq(bullets.size(), 1, "a normal one fires one")
		world.free()
