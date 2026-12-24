extends "res://tests/test_case.gd"
## The Vault's rules (scripts/bosses/vault.gd, scripts/bosses/vault_lasers.gd).

const Vault := preload("res://scripts/bosses/vault.gd")
const VaultLasers := preload("res://scripts/bosses/vault_lasers.gd")


func test_codes_are_five_and_engineering_shortens_them() -> void:
	check_eq(Vault.code_length(0), 5, "a plain code: 5")
	check_eq(Vault.code_length(40), 4, "engineering over 30 shortens it")
	check_eq(Vault.code_length(60), 3, "engineering over 50 shortens it more")


func test_codes_never_repeat_a_button_three_times() -> void:
	var longest := 0
	var pairs := 0
	for n in 2000:
		var code: Array = Vault.make_code(5)
		var run := 1
		for i in range(1, code.size()):
			run = run + 1 if code[i] == code[i - 1] else 1
			longest = maxi(longest, run)
			if run == 2:
				pairs += 1
	check_eq(longest, 2, "two in a row happens, three never does")
	check(pairs > 0, "pairs are still allowed")


func test_stages_end_at_65_and_30() -> void:
	check_eq(Vault.STAGE_MARKS.size(), Vault.WALK_PHASE, "it walks after the last mark")
	check_near(Vault.STAGE_MARKS[0], 0.65, "the lock ends at 65%")
	check_near(Vault.STAGE_MARKS[1], 0.3, "the keypad ends at 30%")
	check_near(Vault.BURN_TIME, 10.0, "the wall stays down 10 s")
	check_near(Vault.WINDOW_CUT, 0.25, "a window takes at most a quarter")


func test_pins_get_harder_and_engineering_helps() -> void:
	for pin in Vault.PINS - 1:
		check(Vault.pin_arc(0, pin) > Vault.pin_arc(0, pin + 1), "each pin's arc is smaller")
		check(Vault.pin_speed(pin) < Vault.pin_speed(pin + 1), "each pin's needle is faster")
	check(Vault.pin_arc(40, 0) > Vault.pin_arc(0, 0), "engineering over 30 widens the arc")
	check(Vault.pin_arc(60, 0) > Vault.pin_arc(40, 0), "engineering over 50 widens it more")


func test_needle_in_arc_wraps_round() -> void:
	check(Vault.needle_in_arc(0.1, 0.0, 0.4), "inside")
	check(not Vault.needle_in_arc(0.3, 0.0, 0.4), "outside")
	check(Vault.needle_in_arc(PI - 0.05, -PI + 0.05, 0.4), "across the wrap")


func test_burst_bullets_fly_in_order_and_fan_out() -> void:
	var line := {"pos": Vector2.ZERO, "dir": Vector2.RIGHT, "fire": 1.0, "n": 4, "gap": 0.15,
		"spread": 0.0}
	check(Vault.bullet_position(line, 0, 0.9) == null, "nothing before it fires")
	check(Vault.bullet_position(line, 0, 1.1) != null, "the first bullet's out")
	check(Vault.bullet_position(line, 1, 1.1) == null, "the second waits its turn")
	check(Vault.bullet_position(line, 0, 1.0 + Vault.BULLET_LIFE + 0.1) == null, "gone after its range")
	var fan := line.duplicate()
	fan["gap"] = 0.0
	fan["n"] = 7
	fan["spread"] = 1.2
	check_near(Vault.bullet_dir(fan, 0).angle(), -0.6, "the fan's first edge")
	check_near(Vault.bullet_dir(fan, 6).angle(), 0.6, "the fan's other edge")
	check_near(Vault.bullet_dir(fan, 3).angle(), 0.0, "the middle goes straight")


func test_corridor_runs_out_from_the_wall() -> void:
	var lasers := VaultLasers.new(null)
	var map := Rect2(0, 0, 1000, 1000)
	var keypad := Vector2(500, 500)
	for out: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		lasers.build(keypad, out, map, Vault.STATION_OUT)
		check_eq(lasers.beams.size(), 2, "two beams")
		var a: Array = lasers.beams[0]
		var b: Array = lasers.beams[1]
		check(((a[1] - a[0]) as Vector2).normalized().is_equal_approx(out), "straight out from the wall")
		check(((b[1] - b[0]) as Vector2).normalized().is_equal_approx(out), "parallel")
		check_near((a[0] as Vector2).distance_to(b[0]), VaultLasers.CORRIDOR_WIDTH, "64 px apart")
		var wall := keypad - out * Vault.STATION_OUT
		check_near(((a[0] as Vector2) - wall).dot(out), 0.0, "starting at the wall")
		var reach := (a[0] as Vector2).distance_to(a[1])
		check(reach >= VaultLasers.CORRIDOR_REACH.x - 0.01 and reach <= VaultLasers.CORRIDOR_REACH.y + 0.01,
			"160-256 out")
		for beam: Array in lasers.beams:
			check(not VaultLasers.touches(beam[0], beam[1], keypad + Vector2.ONE * Vault.KEYPAD_REACH * 0.7),
				"anywhere on the keypad is clear")
		check(VaultLasers.touches(a[0], a[1], (a[0] + a[1]) / 2.0), "the beam itself hurts")
	lasers.build(Vector2(10, 10), Vector2.UP, map)
	for beam: Array in lasers.beams:
		for end: Vector2 in beam:
			check(map.grow(0.01).has_point(end), "kept on the map")


func test_corridor_always_leaves_a_way_in() -> void:
	var lasers := VaultLasers.new(null)
	# A two-lane Campaign room (688 tall, a 240 tall wall): 224 px from the
	# wall to the edge, less than the longest corridor.
	var map := Rect2(0, 0, 1728, 688)
	var half_body := 13.0
	for out: Vector2 in [Vector2.UP, Vector2.DOWN]:
		var wall_y := 224.0 if out == Vector2.UP else 464.0
		var keypad := Vector2(864, wall_y) + out * Vault.STATION_OUT
		for n in 20:
			lasers.build(keypad, out, map, Vault.STATION_OUT)
			for beam: Array in lasers.beams:
				check(VaultLasers.room_out(beam[1], out, map) >= VaultLasers.ENTRY_GAP - 0.01,
					"its far end stops short of the edge")
			# Walk in: along the edge (as close as a player gets), then
			# straight down the corridor's middle to the keypad.
			var edge_y := half_body if out == Vector2.UP else map.end.y - half_body
			var path := []
			for i in 41:
				path.append(Vector2(lerpf(700.0, 864.0, i / 40.0), edge_y))
			for i in 41:
				path.append(Vector2(864.0, lerpf(edge_y, keypad.y, i / 40.0)))
			var hurt := false
			for p: Vector2 in path:
				for beam: Array in lasers.beams:
					hurt = hurt or VaultLasers.touches(beam[0], beam[1], p)
			check(not hurt, "a player can reach the keypad without touching a beam")
	lasers.build(Vector2(864, 30), Vector2.UP, map, Vault.STATION_OUT)
	check(lasers.beams.is_empty(), "no room at all: no corridor")


func test_wall_is_sized_to_the_map_in_whole_cells() -> void:
	check_eq(Vault.wall_cells_for(Rect2(0, 0, 988, 912)), Vector2i(8, 7), "the arena: 384 x 336")
	check_eq(Vault.wall_cells_for(Rect2(0, 0, 200, 200)), Vector2i(5, 5), "never under 5 cells")
	var cells := Vault.wall_cells_for(Rect2(0, 0, 1728, 688))
	check_eq(cells, Vector2i(14, 5), "a two-lane Campaign room")


func test_stations_sit_in_the_wall_facing_out() -> void:
	var cells := Vector2i(8, 7)
	var half := Vector2(cells) * Vault.WALL_CELL / 2.0
	for side in 4:
		var normal: Vector2 = Vault.SIDES[side]
		check_eq(Vault.side_length(cells, side), (cells.x if side % 2 == 0 else cells.y) - 2,
			"corners left out")
		for i in Vault.side_length(cells, side):
			var cell := Vault.side_cell(cells, side, i)
			check(cell.x == 0 or cell.y == 0 or cell.x == cells.x - 1 or cell.y == cells.y - 1,
				"on the ring")
			check(not (cell.x in [0, cells.x - 1] and cell.y in [0, cells.y - 1]), "not a corner")
			var face := Vault.side_cell_centre(cells, side, i) + normal * Vault.WALL_CELL / 2.0
			check_near(face.dot(normal), half.dot(normal.abs()), "its face is the wall's outside")
	check_eq(Vault.SQUAD_SIDES.duplicate().size(), 4, "a side for every squad")
	var seen := {}
	for side: int in Vault.SQUAD_SIDES:
		seen[side] = true
	check_eq(seen.size(), 4, "every squad on its own side")


func test_sweep_lines_cross_the_whole_map() -> void:
	var map := Rect2(0, 0, 900, 600)
	var h := VaultLasers.line_across(Vector2(300, 200), 0.0, map)
	check(h.size() == 2 and h[0].is_equal_approx(Vector2(0, 200)) and h[1].is_equal_approx(Vector2(900, 200)),
		"horizontal: edge to edge")
	var v := VaultLasers.line_across(Vector2(300, 200), PI / 2.0, map)
	check(v.size() == 2 and absf(v[0].y) < 0.01 and absf(v[1].y - 600) < 0.01, "vertical: top to bottom")
	var d := VaultLasers.line_across(Vector2(300, 300), PI / 4.0, map)
	check(d.size() == 2 and d[0].is_equal_approx(Vector2(0, 0)) and d[1].is_equal_approx(Vector2(600, 600)),
		"diagonal: clipped at the edges")
	check(VaultLasers.line_across(Vector2(-50, -50), PI / 2.0, map).is_empty(), "off the map: nothing")


func test_charge_lane_stops_at_the_edge() -> void:
	var rect := Rect2(0, 0, 1000, 800)
	check_near(Vault.ray_to_edge(Vector2(100, 400), Vector2.RIGHT, rect), 900.0, "right to the edge")
	check_near(Vault.ray_to_edge(Vector2(100, 400), Vector2.LEFT, rect), 100.0, "left to the edge")
	check_near(Vault.ray_to_edge(Vector2(500, 700), Vector2(1, 1).normalized(), rect),
		100.0 * sqrt(2.0), "a diagonal stops at the nearer side", 0.01)
	check(Vault.CHARGE_MIN >= 500.0 and Vault.CHARGE_MAX <= 600.0, "a charge sprints 500-600 px")
	check(Vault.CHARGE_SPEED > Vault.WALK_SPEED * 2.0, "the sprint is well over its walk")


func test_charge_waits_then_sprints_down_its_lane() -> void:
	var h := {"pos": Vector2(100, 100), "dir": Vector2.RIGHT, "len": 550.0, "go": 2.0,
		"speed": Vault.CHARGE_SPEED}
	check(Vault.charge_position(h, 1.5) == Vector2(100, 100), "planted while it winds up")
	check_near(Vault.charge_position(h, 2.5).x, 100.0 + Vault.CHARGE_SPEED * 0.5,
		"sprinting down the lane", 0.01)
	check(Vault.charge_position(h, 10.0) == Vector2(650, 100), "stops at the end of its lane")


func test_wander_spots_stay_on_the_map_and_go_somewhere() -> void:
	var roam := Rect2(0, 0, 900, 700)
	for i in 200:
		var me := Vector2(randf_range(0, 900), randf_range(0, 700))
		var spot := Vault.wander_spot(me, roam)
		check(roam.has_point(spot), "on the map")
		check(spot.distance_to(me) >= Vault.WANDER_MIN, "far enough to be a walk")


func test_note_flies_out_and_settles_full_screen() -> void:
	var VaultWreck := preload("res://scripts/bosses/vault_wreck.gd")
	check(VaultWreck.TIME > VaultWreck.BLOW_AT + EndingNote.FLY_TIME,
		"the wave lasts until the note's settled")
	var note := EndingNote.new()
	var screen := Vector2(2880, 1864)
	note._from = Vector2(700, 500)
	note._from_height = 40.0
	var start: Dictionary = note.pose(0.0, screen)
	check((start["at"] as Vector2).distance_to(note._from) < 1.0, "it starts at the Vault")
	check_near(float(start["height"]), 40.0, "as small as it came out", 0.5)
	var settled: Dictionary = note.pose(EndingNote.FLY_TIME, screen)
	check_near(float(settled["height"]), screen.y * EndingNote.FULL_HEIGHT, "filling the screen", 1.0)
	check_near(float(settled["flip"]), 1.0, "writing side up", 0.001)
	check((settled["at"] as Vector2).distance_to(screen / 2.0) < screen.y * 0.05, "in the middle")
	var flipped := false
	for i in 60:
		if float(note.pose(i * EndingNote.FLY_TIME / 60.0, screen)["flip"]) < 0.0:
			flipped = true
	check(flipped, "it turns over on the way")
	note.free()


func test_a_second_toss_lands_the_first_one_on_the_ground() -> void:
	# The Vault blasting a player out of its wall while they're still in the air.
	var player: Player = load("res://scenenodethings/player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	var rest := player.sprite.position
	player.toss(Vector2(100, 0), 1.0, 40.0, 0.0)
	player._toss_step(0.5)
	check(player.sprite.position.y < rest.y, "lifted mid-air")
	player.toss(Vector2(200, 0), 1.0, 40.0, 0.0)
	check(player.global_position.is_equal_approx(Vector2(100, 0)), "the first toss landed")
	check(player.sprite.position.is_equal_approx(rest), "on the ground between them")
	player._toss_step(INF)
	check(player.sprite.position.is_equal_approx(rest), "back on the ground after the second")
	check(player.global_position.is_equal_approx(Vector2(200, 0)), "where the second was going")
	check(not player.is_tossed(), "landed")
	player.free()
