extends "res://tests/test_case.gd"
## The Squads autoload's address parsing and the host's wave bookkeeping.


func test_parse_address() -> void:
	var port: int = Squads.GAME_PORT
	check_eq(Squads.parse_address("192.168.1.20"), {"host": "192.168.1.20", "port": port}, "IPv4")
	check_eq(Squads.parse_address("  example.lan  "), {"host": "example.lan", "port": port},
		"hostname, trimmed")
	check_eq(Squads.parse_address("example.lan:5000"), {"host": "example.lan", "port": 5000},
		"host:port")
	check_eq(Squads.parse_address("[::1]:6000"), {"host": "::1", "port": 6000}, "[IPv6]:port")
	check_eq(Squads.parse_address("fe80::1"), {"host": "fe80::1", "port": port}, "bare IPv6")
	check(Squads.parse_address("").has("error"), "empty")
	check(Squads.parse_address("host:99999").has("error"), "port out of range")
	check(Squads.parse_address("host:abc").has("error"), "port not a number")
	check(Squads.parse_address("[::1").has("error"), "missing ]")


func test_resolve_host_passes_ips_through() -> void:
	var ip: String = await Squads.resolve_host("10.0.0.7")
	check_eq(ip, "10.0.0.7", "an IP address needs no lookup")


func test_departed_squad_does_not_hold_up_the_wave() -> void:
	var began: Array[int] = []
	var on_begin := func(index: int) -> void: began.append(index)
	Squads.wave_begin.connect(on_begin)
	# A host (peer 1) and a joiner (peer 5) that said it was ready for an
	# earlier wave, then left.
	Squads.mode = Squads.Mode.HOST
	Squads.roster = {1: Squads._entry(0, "Player"), 5: Squads._entry(1, "Player")}
	Squads._ready_for_wave = {5: 2}
	Squads.report_ready_for_wave(3)
	check(began.is_empty(), "waits for the joiner while it's here")
	Squads._on_peer_disconnected(5)
	check_eq(began, [3] as Array[int], "starts once the joiner is gone")
	Squads.wave_begin.disconnect(on_begin)
	Squads.leave()


func test_all_down_goes_by_the_current_wave() -> void:
	var down: Array[int] = []
	var on_down := func(index: int) -> void: down.append(index)
	Squads.all_squads_down.connect(on_down)
	Squads.mode = Squads.Mode.HOST
	Squads.roster = {1: Squads._entry(0, "Player"), 5: Squads._entry(1, "Player")}
	# The joiner's report from the last wave arrived after that wave ended.
	Squads._down = {5: 4}
	Squads.report_squad_down(5)
	check(down.is_empty(), "an old report doesn't count")
	Squads._down[5] = 5  # Its report for this wave.
	Squads._check_all_down()
	check_eq(down, [5] as Array[int], "every squad down in wave 5")
	Squads.all_squads_down.disconnect(on_down)
	Squads.leave()


## Campaign lane squads (teams) on character select: an overfull team pushes
## out the game that came in last, moves can't overfill a team, and a team
## left empty closes up (no gaps). The arena keeps one game per squad.
func test_lobby_teams_push_overflow_and_close_gaps() -> void:
	Squads.mode = Squads.Mode.HOST
	Squads.game_mode = Global.MODE_BRAID
	Squads.roster = {1: Squads._entry(0, "Host", 0), 5: Squads._entry(1, "Guest", 0)}
	Squads.roster[1]["joined"] = 2
	Squads.roster[5]["joined"] = 2
	check_eq(Squads.teams_present(), [0], "two games of two share Alpha")
	check_eq(Squads.team_player_count(0), 4, "four players in Alpha")
	check(Squads.is_lane_host(), "the host runs Alpha's lane")
	check_eq(Squads.lane_host_of(0), 0, "lowest game in the team is its lane host")

	# A third player signs in on the guest's screen.
	Squads.roster[5]["joined"] = 3
	check(Squads._rebalance(), "an overfull team pushes a game out")
	check_eq(Squads.team_of(0), 0, "the host (in first) stays in Alpha")
	check_eq(Squads.team_of(1), 1, "the guest (in last) moves to Bravo")
	check(not Squads._move_allowed(Squads.roster[1], 1), "the host's two don't fit with Bravo's three")
	check(not Squads._move_allowed(Squads.roster[5], 2), "a game alone can't start another team")

	# The guest's third player leaves: the host can join Bravo, and the
	# emptied Alpha closes up (Bravo becomes Alpha).
	Squads.roster[5]["joined"] = 2
	check(Squads._move_allowed(Squads.roster[1], 1), "two and two fit")
	Squads._move_game(1, 1)
	check_eq(Squads.teams_present(), [0], "no gap left behind")
	check_eq(Squads.team_members(0), [0, 1], "both games in Alpha")

	# The arena: a team is a squad, and nothing moves.
	Squads.game_mode = "standard"
	Squads._compact()
	check_eq(Squads.teams_present(), [0, 1], "one game per arena squad")
	check(not Squads._move_allowed(Squads.roster[5], 0), "no sharing in the arena")
	Squads.leave()


func test_team_helpers_by_game() -> void:
	Squads.mode = Squads.Mode.HOST
	Squads.game_mode = Global.MODE_BRAID
	Squads.roster = {1: Squads._entry(0, "Host", 0), 5: Squads._entry(1, "B1", 1),
		7: Squads._entry(2, "B2", 1)}
	check_eq(Squads.my_team(), 0, "the host's team")
	check(Squads.team_mates().is_empty(), "the host plays Alpha alone")
	check_eq(Squads.team_members(1), [1, 2], "Bravo's games")
	check_eq(Squads.lane_host_of(1), 1, "Bravo's lane host is its lowest game")
	check_eq(Squads.team_name(Squads.team_of(2)), "Bravo", "a game goes by its team's name")
	Squads.game_mode = "standard"
	Squads.leave()
