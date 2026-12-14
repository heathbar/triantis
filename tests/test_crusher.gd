extends "res://tests/test_case.gd"
## The Crusher's acid trail (scripts/bosses/crusher_fire.gd), its garage
## (scripts/bosses/crusher_garage.gd) and its garage marks (crusher.gd).

const CrusherFire := preload("res://scripts/bosses/crusher_fire.gd")
const CrusherGarage := preload("res://scripts/bosses/crusher_garage.gd")
const Crusher := preload("res://scripts/bosses/crusher.gd")


func test_fire_burn_time_follows_its_health() -> void:
	check_eq(CrusherFire.burn_time(1.0, false), 0.0, "full health: no fire")
	check_eq(CrusherFire.burn_time(0.76, true), 0.0, "above 75%: no fire, enraged or not")
	check_near(CrusherFire.burn_time(0.75, false), CrusherFire.BURN_TIME, "75%: fire")
	check_near(CrusherFire.burn_time(0.5, true), CrusherFire.ENRAGED_BURN_TIME, "enraged burns longer")
	check_near(CrusherFire.burn_time(0.4, false), CrusherFire.BURN_TIME, "40%: still normal")
	check_near(CrusherFire.burn_time(0.39, false), CrusherFire.BURN_TIME * CrusherFire.LONG_BURN_MULT,
		"below 40%: longer")
	check_near(CrusherFire.burn_time(0.1, true), CrusherFire.ENRAGED_BURN_TIME * CrusherFire.LONG_BURN_MULT,
		"below 40% enraged: longer than the enraged time")


func test_trail_art_is_there() -> void:
	check_eq(CrusherFire.FRAMES.size(), 6, "six flame frames (the tank wreck)")
	for tex: Texture2D in CrusherFire.FRAMES:
		check_eq(tex.get_size(), Vector2(12, 23), "flame frame is 12x23")
	check_eq(CrusherFire.POOLS.size(), CrusherFire.STAINS.size() * CrusherFire.POOL_SHAPE_FRAMES,
		"every pool shape has its frames")
	for tex: Texture2D in CrusherFire.POOLS + CrusherFire.STAINS:
		check_eq(tex.get_size(), Vector2(24, 16), "acid pictures are 24x16")
	check_eq(CrusherFire.BUBBLES.size(), 6, "the tide's six bubble frames")


func test_garage_ray_stops_at_its_edge() -> void:
	var rect := Rect2(100, 100, 50, 50)
	check_near(CrusherGarage.ray_to_rect(Vector2(0, 120), Vector2.RIGHT, rect), 100.0, "straight at it")
	check_eq(CrusherGarage.ray_to_rect(Vector2(0, 120), Vector2.LEFT, rect), INF, "going away")
	check_eq(CrusherGarage.ray_to_rect(Vector2(0, 0), Vector2.RIGHT, rect), INF, "passing above")
	check_eq(CrusherGarage.ray_to_rect(Vector2(120, 120), Vector2.RIGHT, rect), INF, "inside: on its way out")
	check_near(CrusherGarage.ray_to_rect(Vector2(100, 120), Vector2.RIGHT, rect), 0.0,
		"on the edge (crashed into it) it can't go in")
	check(CrusherGarage.push_out(Vector2(104, 130), rect) == Vector2(100, 130), "pushed out the near side")
	check(CrusherGarage.push_out(Vector2(10, 10), rect) == Vector2(10, 10), "outside: left alone")


func test_garage_goes_somewhere_random_in_the_top_half() -> void:
	var area := Rect2(-400, -450, 728, 912)
	var spots := {}
	for n in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var door := CrusherGarage.random_door(area, 100.0, rng)
		var drawn := Rect2(door + CrusherGarage.OUTLINE.position, CrusherGarage.OUTLINE.size)
		check(drawn.position.y >= area.position.y + 100.0, "roof clear of the top")
		check(door.y <= area.get_center().y, "door in the top half")
		check(drawn.position.x >= area.position.x and drawn.end.x <= area.end.x, "inside across")
		check(door == door.round(), "on whole pixels")
		spots[door] = true
	check(spots.size() > 30, "a different spot most fights")
	# Too short for the gap and the top half both: the gap wins.
	var short := Rect2(0, 0, 400, 300)
	var rng := RandomNumberGenerator.new()
	var door := CrusherGarage.random_door(short, 100.0, rng)
	check_near(door.y + CrusherGarage.OUTLINE.position.y, 100.0, "as high as the gap allows")


func test_routes_go_round_the_garage() -> void:
	var rect := Rect2(-50, -50, 100, 100)
	var around := rect.grow(14.0)
	for ends in [[Vector2(-200, 0), Vector2(200, 0)], [Vector2(0, -200), Vector2(0, 200)],
			[Vector2(-200, -150), Vector2(150, 200)]]:
		var stops: Array[Vector2] = [ends[0]]
		stops.append_array(Crusher.detour(ends[0], ends[1], rect, around))
		stops.append(ends[1])
		check(stops.size() > 2, "it needs a way round")
		for i in range(1, stops.size()):
			var d: Vector2 = stops[i] - stops[i - 1]
			check(CrusherGarage.ray_to_rect(stops[i - 1], d.normalized(), rect) >= d.length(),
				"no leg goes through it")
	check(Crusher.detour(Vector2(-200, 100), Vector2(200, 100), rect, around).is_empty(), "clear: straight there")


func test_damage_stops_at_each_garage_mark() -> void:
	var truck: Node = Crusher.new()
	truck.max_hp = 900
	truck.hp = 900
	truck.mode = Crusher.Mode.IDLE
	truck.apply_damage(0, 100, 0)
	check_eq(truck.hp, 800, "plain damage")
	truck.apply_damage(0, 500, 0)
	check_eq(truck.hp, 600, "stops at 2/3")
	check(truck.garage_pending, "and heads for the garage")
	truck.apply_damage(0, 100, 0)
	check_eq(truck.hp, 600, "can't be hurt on its way")
	# Parked inside: the tanks take damage, the truck doesn't.
	truck.garage_pending = false
	truck.mode = Crusher.Mode.GARAGE
	truck.tank_max = 100
	truck.tank_hp.assign([100, 100])
	truck.apply_damage(0, 100, 0)
	check_eq(truck.hp, 600, "shut in: no damage")
	truck.apply_damage(2, 30, 0)
	check_eq(truck.tank_hp[1], 70, "a tank takes it")
	# Out again (one visit done): the next mark is 1/3.
	truck.mode = Crusher.Mode.IDLE
	truck.garage_done = 1
	truck.apply_damage(1, 30, 0)
	check_eq(truck.tank_hp[0], 100, "tanks can't be hurt with it out")
	truck.apply_damage(0, 500, 0)
	check_eq(truck.hp, 300, "stops at 1/3")
	truck.garage_pending = false
	truck.garage_done = 2
	truck.apply_damage(0, 290, 0)
	check_eq(truck.hp, 10, "no more marks after two visits")
	truck.free()
