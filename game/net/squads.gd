extends Node
## The host (peer 1) owns the roster and is the only peer that changes it. In
## game it also owns the wave clock. Joiners reach each other through the host,
## which relays for them. Only hosts bind DISCOVERY_PORT, so any number of
## joiners can browse from the same machine. In code a "squad" is one game: one
## screen and its local players, the unit the network talks to. What players see
## as a squad is a *team* (SQUAD_NAMES / SQUAD_COLORS are by team). In the arena
## every game is its own team; in a Campaign several games can share one, which
## then plays one lane together. The team's lane host (lane_host_of) spawns and
## owns all the lane's enemies, and its team mates fight mirrors of them; each
## game still owns and moves its own players.

signal hosts_changed
signal joined
signal roster_changed
signal game_starting
signal session_ended(reason: String)
signal wave_clock(index: int, elapsed: float)
signal wave_ended(index: int, failed: bool)
signal wave_begin(index: int)
signal all_squads_down(index: int)
signal returned_to_lobby
signal final_results(squad: int, results: Dictionary)
signal remote_players(squad: int, players: Array, shots: Array, events: Array)
signal remote_enemies(owner_squad: int, wave: int, ids: PackedInt32Array,
	positions: PackedVector2Array, kinds: PackedByteArray, states: PackedByteArray,
	healths: PackedInt32Array, statuses: PackedByteArray)
signal enemy_hit(shooter_squad: int, enemy_id: int, damage: int, shooter_slot: int,
		knockback: Vector2)
signal enemy_died(owner_squad: int, enemy_id: int, killer_squad: int, killer_slot: int,
	point_shares: Dictionary, drops: int, at: Vector2)
signal objective_report(squad: int, wave: int, data: Dictionary)
signal objective_state(wave: int, data: Dictionary)
signal mode_message(from_squad: int, data: Array)

const Version := preload("res://game/core/version.gd")
const Unlocks := preload("res://game/kits/unlocks.gd")

const GAME_ID := "triantis-squads"
## Games only see and join hosts with the same version. Bump it whenever the
## messages change, or anything both sides must agree on (like MAP_OVERLAP, or
## where the enemy scenes are: link_base.gd numbers them by path). It's also the
## middle number of the game's version (game/core/version.gd).
const PROTOCOL_VERSION := 30
const DISCOVERY_PORT := 47800
const GAME_PORT := 47801
const CONNECT_FAILED := "Couldn't connect to that game."
const MAX_SQUADS := 4
## One screen's worth.
const MAX_TEAM_PLAYERS := 4

const SQUAD_NAMES := ["Alpha", "Bravo", "Charlie", "Delta"]
const SQUAD_COLORS := [
	Color(0.95, 0.35, 0.3),
	Color(0.3, 0.6, 1.0),
	Color(0.35, 0.9, 0.4),
	Color(1.0, 0.8, 0.2),
]
const SQUAD_GRID := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const MAP_OVERLAP := 0.35

const MAX_NAME_LENGTH := 32
const QUERY_INTERVAL := 1.0
const HOST_TIMEOUT := 3.5
const CONNECT_TIMEOUT := 10.0  # ENet itself waits 30 s or more.

enum Mode { NONE, HOST, CLIENT }

var mode := Mode.NONE
var roster := {}
var hosts := {}
var notice := ""
var game_name := ""
var game_mode := "standard"
var custom_settings := {}
var run_seed := 0
var modifiers: Array = []

var _session_id := ""
var _started := false
var _ready_for_wave := {}
var _down := {}
var _discovery: PacketPeerUDP
var _browsing := false
var _query_timer := 0.0
var _join_attempt := 0  # Bumped per join() so a stale timeout is ignored.
var _team_seq := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Browsers can't open the UDP sockets ENet and LAN discovery need.
func is_supported() -> bool:
	return not OS.has_feature("web")


func is_active() -> bool:
	return mode != Mode.NONE


func is_host() -> bool:
	return mode == Mode.HOST


func in_game() -> bool:
	return is_active() and _started


func my_squad() -> int:
	if not is_active():
		return -1
	var me: Dictionary = roster.get(multiplayer.get_unique_id(), {})
	return me.get("squad", -1)


func squads_present() -> Array:
	var squads := []
	for id in roster:
		squads.append(roster[id]["squad"])
	return squads


func _peer_of_squad(squad: int) -> int:
	for id in roster:
		if roster[id]["squad"] == squad:
			return id
	return 0


func _sender_squad() -> int:
	var entry: Dictionary = roster.get(multiplayer.get_remote_sender_id(), {})
	return entry.get("squad", -1)


func squad_entry(squad: int) -> Dictionary:
	for id in roster:
		if roster[id]["squad"] == squad:
			return roster[id]
	return {}


func all_squads_ready() -> bool:
	if roster.is_empty():
		return false
	for id in roster:
		var e: Dictionary = roster[id]
		if e["joined"] == 0 or e["ready"] < e["joined"]:
			return false
	return true


## An arena squad's map has room for one game.
func sharing_allowed() -> bool:
	return game_mode == Global.MODE_BRAID


func team_of(squad: int) -> int:
	var e := squad_entry(squad)
	return int(e.get("team", squad)) if not e.is_empty() else -1


func my_team() -> int:
	return maxi(team_of(my_squad()), 0) if is_active() else 0


func teams_present() -> Array:
	var teams := []
	for id in roster:
		var t := int(roster[id].get("team", roster[id]["squad"]))
		if t not in teams:
			teams.append(t)
	teams.sort()
	return teams


func team_members(team: int) -> Array:
	var out := []
	for id in roster:
		if int(roster[id].get("team", roster[id]["squad"])) == team:
			out.append(roster[id]["squad"])
	out.sort()
	return out


func team_mates() -> Array:
	var me := my_squad()
	return team_members(my_team()).filter(func(s: int) -> bool: return s != me)


func lane_host_of(team: int) -> int:
	var members := team_members(team)
	return members[0] if not members.is_empty() else -1


func is_lane_host() -> bool:
	if not is_active():
		return true
	return lane_host_of(my_team()) == my_squad()


func team_player_count(team: int) -> int:
	var n := 0
	for id in roster:
		if int(roster[id].get("team", roster[id]["squad"])) == team:
			n += int(roster[id].get("joined", 0))
	return n


static func team_name(team: int) -> String:
	return SQUAD_NAMES[team] if team >= 0 and team < SQUAD_NAMES.size() else "?"


static func team_color(team: int) -> Color:
	return SQUAD_COLORS[team] if team >= 0 and team < SQUAD_COLORS.size() else Color.WHITE


## `team` == teams_present().size() is a new team of our own, which only makes
## sense while we share one.
func can_move_to(team: int) -> bool:
	return _move_allowed(roster.get(multiplayer.get_unique_id(), {}), team)


func request_team(team: int) -> void:
	if not is_active() or _started:
		return
	if is_host():
		_move_game(1, team)
	else:
		_team_request.rpc_id(1, team)


@rpc("any_peer", "reliable")
func _team_request(team: int) -> void:
	if is_host():
		_move_game(multiplayer.get_remote_sender_id(), team)


func _move_allowed(e: Dictionary, team: int) -> bool:
	if e.is_empty() or _started or not sharing_allowed():
		return false
	var now := int(e.get("team", e["squad"]))
	var teams := teams_present()
	if team == now or team < 0 or team > teams.size() or team >= MAX_SQUADS:
		return false
	if team == teams.size():
		return team_members(now).size() > 1  # Alone already: nothing would change.
	return team_player_count(team) + int(e.get("joined", 0)) <= MAX_TEAM_PLAYERS


func _move_game(id: int, team: int) -> void:
	var e: Dictionary = roster.get(id, {})
	if not _move_allowed(e, team):
		return
	e["team"] = team
	e["since"] = _next_team_seq()
	_compact()
	_push_roster()


func _next_team_seq() -> int:
	_team_seq += 1
	return _team_seq


## In the arena a game's team is always its squad.
func _compact() -> void:
	if not sharing_allowed():
		for id in roster:
			roster[id]["team"] = roster[id]["squad"]
		return
	if _started:
		return  # A run's lanes are set when it starts.
	var teams := teams_present()
	for id in roster:
		roster[id]["team"] = teams.find(int(roster[id].get("team", roster[id]["squad"])))


func _rebalance() -> bool:
	if not sharing_allowed() or _started:
		return false
	var moved := false
	for team in teams_present():
		while team_player_count(team) > MAX_TEAM_PLAYERS and team_members(team).size() > 1:
			var last := -1
			for id in roster:
				var e: Dictionary = roster[id]
				if int(e["team"]) == team and (last == -1 or int(e["since"]) > int(roster[last]["since"])):
					last = id
			roster[last]["team"] = teams_present().size()
			roster[last]["since"] = _next_team_seq()
			moved = true
	if moved:
		_compact()
	return moved


## Never the computer's user name, which shouldn't go out on the LAN unasked.
func local_name() -> String:
	var slot := Global.profiles.player_one()
	return Global.profiles.player_name(slot) if slot != -1 else "Player"


func hosted_game_name() -> String:
	return "%s's Game" % local_name()


func host(mode_for_game: String, custom := {}) -> Error:
	if not is_supported():
		return ERR_UNAVAILABLE
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, MAX_SQUADS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	_started = false
	_session_id = "%x%x" % [Time.get_ticks_usec(), randi()]
	game_name = hosted_game_name()
	game_mode = mode_for_game
	custom_settings = custom.duplicate(true)
	_team_seq = 0
	roster = {1: _entry(0, local_name())}

	_discovery = PacketPeerUDP.new()
	if _discovery.bind(DISCOVERY_PORT) != OK:
		# Still hosting, but nobody can find us (another host on this machine?).
		push_warning("Squads: couldn't listen for LAN discovery on port %d" % DISCOVERY_PORT)
		_discovery = null
	roster_changed.emit()
	return OK


func start_game(mods: Array = []) -> bool:
	if not is_host() or not all_squads_ready():
		return false
	_started = true
	(multiplayer.multiplayer_peer as ENetMultiplayerPeer).refuse_new_connections = true
	_begin.rpc(randi(), mods)
	return true


func _answer_queries() -> void:
	while _discovery.get_available_packet_count() > 0:
		var packet := _discovery.get_packet()
		var ip := _discovery.get_packet_ip()
		var port := _discovery.get_packet_port()
		var msg: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not (msg is Dictionary) or msg.get("game") != GAME_ID or msg.get("type") != "query":
			continue
		var reply := {
			"game": GAME_ID, "type": "host", "v": PROTOCOL_VERSION,
			"id": _session_id, "name": game_name, "port": GAME_PORT,
			"squads": roster.size(), "open": not _started and roster.size() < MAX_SQUADS,
			"mode": game_mode,
		}
		_discovery.set_dest_address(ip, port)
		_discovery.put_packet(JSON.stringify(reply).to_utf8_buffer())


func _on_peer_connected(_id: int) -> void:
	pass  # Wait for _register; the joiner sends it as soon as it connects.


func _on_peer_disconnected(id: int) -> void:
	if is_host() and roster.erase(id):
		# Forget what it said about the wave, so the checks below only go by
		# squads still here.
		_ready_for_wave.erase(id)
		_down.erase(id)
		_compact()  # A team it leaves empty closes up.
		_push_roster()
		# The squad that left may have been the last one everyone was waiting on.
		_check_wave_begin()
		_check_all_down()


@rpc("any_peer", "reliable")
func _register(player_name: String, version: int) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var reason := ""
	if version != PROTOCOL_VERSION:
		reason = "That host is running a different version of the game (v%s)." % Version.full()
	elif _started:
		reason = "That game has already started."
	var squad := _free_squad()
	if reason.is_empty() and squad == -1:
		reason = "That game is full."
	if not reason.is_empty():
		_rejected.rpc_id(id, reason)
		return
	var team := teams_present().size() if sharing_allowed() else squad
	roster[id] = _entry(squad, player_name, team)
	_push_roster()


@rpc("any_peer", "reliable")
func _status(joined_count: int, ready_count: int, players: Array, unlocks: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.has(id):
		roster[id]["joined"] = clampi(joined_count, 0, MAX_TEAM_PLAYERS)
		roster[id]["ready"] = ready_count
		roster[id]["players"] = players.slice(0, MAX_TEAM_PLAYERS)
		roster[id]["unlocks"] = Unlocks.sanitized(unlocks)
		_rebalance()
		_push_roster()


func _free_squad() -> int:
	for squad in MAX_SQUADS:
		if squad_entry(squad).is_empty():
			return squad
	return -1


func _push_roster() -> void:
	_sync_roster.rpc(roster, game_mode, custom_settings)
	roster_changed.emit()


func start_browsing() -> void:
	if not is_supported():
		return
	stop_browsing()
	hosts.clear()
	_discovery = PacketPeerUDP.new()
	_discovery.set_broadcast_enabled(true)
	if _discovery.bind(0) != OK:
		push_warning("Squads: couldn't open a socket for LAN discovery")
		_discovery = null
		return
	_browsing = true
	_query_timer = 0.0
	hosts_changed.emit()


func stop_browsing() -> void:
	if _browsing and _discovery:
		_discovery.close()
		_discovery = null
	_browsing = false


## Hostnames aren't looked up here: pass "host" to resolve_host.
func parse_address(text: String) -> Dictionary:
	var address := text.strip_edges()
	var port := GAME_PORT
	if address.is_empty():
		return {"error": "Type the host's IP address or hostname."}
	var port_text := ""
	if address.begins_with("["):
		var close := address.find("]")
		if close == -1:
			return {"error": "Missing ] in \"%s\"." % address}
		port_text = address.substr(close + 1).trim_prefix(":")
		address = address.substr(1, close - 1)
	elif address.count(":") == 1:  # More colons means bare IPv6.
		port_text = address.get_slice(":", 1)
		address = address.get_slice(":", 0)
	if not port_text.is_empty():
		if not port_text.is_valid_int() or int(port_text) < 1 or int(port_text) > 65535:
			return {"error": "\"%s\" isn't a valid port." % port_text}
		port = int(port_text)
	if address.is_empty():
		return {"error": "Type the host's IP address or hostname."}
	return {"host": address, "port": port}


## A coroutine, so the game doesn't freeze on a slow DNS server.
func resolve_host(address: String) -> String:
	if address.is_valid_ip_address():
		return address
	# Prefer IPv4: port forwarding on home routers is almost always IPv4.
	for type: IP.Type in [IP.TYPE_IPV4, IP.TYPE_ANY]:
		var id := IP.resolve_hostname_queue_item(address, type)
		if id == IP.RESOLVER_INVALID_ID:
			continue
		while IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_WAITING:
			await get_tree().process_frame
		var ip := ""
		if IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_DONE:
			ip = IP.get_resolve_item_address(id)
		IP.erase_resolve_item(id)
		if not ip.is_empty():
			return ip
	return ""


func join(ip: String, port: int) -> Error:
	if not is_supported():
		return ERR_UNAVAILABLE
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_join_attempt += 1
	var attempt := _join_attempt
	get_tree().create_timer(CONNECT_TIMEOUT).timeout.connect(func():
		if attempt == _join_attempt and mode == Mode.CLIENT \
				and peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			_on_connection_failed())
	return OK


func _send_query() -> void:
	var packet := JSON.stringify({"game": GAME_ID, "type": "query", "v": PROTOCOL_VERSION}).to_utf8_buffer()
	# Loopback so a host on this machine shows up too.
	for address in ["255.255.255.255", "127.0.0.1"]:
		_discovery.set_dest_address(address, DISCOVERY_PORT)
		_discovery.put_packet(packet)


func _read_replies() -> void:
	var changed := false
	var now := Time.get_ticks_msec()
	while _discovery.get_available_packet_count() > 0:
		var packet := _discovery.get_packet()
		var ip := _discovery.get_packet_ip()
		var msg: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not (msg is Dictionary) or msg.get("game") != GAME_ID or msg.get("type") != "host":
			continue
		if int(msg.get("v", 0)) != PROTOCOL_VERSION:
			continue
		var id := str(msg.get("id", ""))
		var info := {
			"ip": ip, "port": int(msg.get("port", GAME_PORT)),
			"name": str(msg.get("name", "?")).strip_edges().left(MAX_NAME_LENGTH), "squads": int(msg.get("squads", 1)),
			"open": bool(msg.get("open", false)), "seen": now,
			"mode": str(msg.get("mode", "standard")),
		}
		var old: Dictionary = hosts.get(id, {})
		if not old.is_empty():
			info["ip"] = old["ip"]  # Same host seen via broadcast and loopback.
			changed = changed or old["squads"] != info["squads"] or old["open"] != info["open"]
		else:
			changed = true
		hosts[id] = info
	for id in hosts.keys():
		if now - hosts[id]["seen"] > HOST_TIMEOUT * 1000.0:
			hosts.erase(id)
			changed = true
	if changed:
		hosts_changed.emit()


func _on_connected_to_server() -> void:
	_register.rpc_id(1, local_name(), PROTOCOL_VERSION)


func _on_connection_failed() -> void:
	_end(CONNECT_FAILED)


func _on_server_disconnected() -> void:
	_end("The host left the game.")


@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	_end(reason)


@rpc("authority", "reliable")
func _sync_roster(new_roster: Dictionary, mode_of_game: String, custom: Dictionary) -> void:
	var was_waiting := my_squad() == -1
	roster = new_roster
	game_mode = mode_of_game
	custom_settings = custom
	if my_squad() == -1:
		if not was_waiting:
			# We were dropped from the roster; nothing to stay connected for.
			_end("You were removed from the game.")
		return
	if was_waiting:
		joined.emit()
	roster_changed.emit()


func set_local_status(joined_count: int, ready_count: int, players: Array = [],
		unlocks := {}) -> void:
	# The host's copy comes back sanitized: it has to match, or we'd keep
	# sending ours.
	unlocks = Unlocks.sanitized(unlocks)
	var me: Dictionary = roster.get(multiplayer.get_unique_id(), {})
	if me.is_empty() or (me["joined"] == joined_count and me["ready"] == ready_count \
			and me.get("players", []) == players and me.get("unlocks", {}) == unlocks):
		return
	me["joined"] = joined_count
	me["ready"] = ready_count
	me["players"] = players
	me["unlocks"] = unlocks
	if is_host():
		_rebalance()
		_push_roster()
	else:
		_status.rpc_id(1, joined_count, ready_count, players, unlocks)
		roster_changed.emit()


# Only for what a lobby shares (Unlocks).
func shared_unlocks() -> Dictionary:
	var out := {}
	for id in roster:
		Unlocks.merge(out, Unlocks.sanitized(roster[id].get("unlocks", {})))
	return out


@rpc("authority", "call_local", "reliable")
func _begin(seed_for_run: int, mods: Array) -> void:
	run_seed = seed_for_run
	modifiers = mods.duplicate()
	_started = true
	game_starting.emit()


func send_wave_clock(index: int, elapsed: float) -> void:
	if is_host() and roster.size() > 1:
		_wave_clock.rpc(index, elapsed)


@rpc("authority", "unreliable_ordered")
func _wave_clock(index: int, elapsed: float) -> void:
	# The host's time was this old when it arrived: half a round trip.
	var latency := 0.0
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var host_peer := enet.get_peer(1) if enet else null
	if host_peer:
		latency = host_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 2000.0
	wave_clock.emit(index, elapsed + latency)


func end_wave(index: int, failed := false) -> void:
	if is_host():
		_down.clear()
		_wave_ended.rpc(index, failed)


@rpc("authority", "reliable")
func _wave_ended(index: int, failed: bool) -> void:
	wave_ended.emit(index, failed)


func report_ready_for_wave(index: int) -> void:
	if is_host():
		_ready_for_wave[1] = index
		_check_wave_begin()
	elif is_active():
		_ready_for_wave_rpc.rpc_id(1, index)


@rpc("any_peer", "reliable")
func _ready_for_wave_rpc(index: int) -> void:
	if is_host():
		_ready_for_wave[multiplayer.get_remote_sender_id()] = index
		_check_wave_begin()


## A report about another wave, like a late one from before, just waits to be
## replaced by that squad's next.
func _check_wave_begin() -> void:
	if not is_host() or not _ready_for_wave.has(1):
		return
	var index: int = _ready_for_wave[1]
	for id in roster:
		if _ready_for_wave.get(id, -1) != index:
			return
	_ready_for_wave.clear()
	_wave_begin.rpc(index)


@rpc("authority", "call_local", "reliable")
func _wave_begin(index: int) -> void:
	wave_begin.emit(index)


func report_squad_down(index: int) -> void:
	if is_host():
		_down[1] = index
		_check_all_down()
	elif is_active():
		_squad_down_rpc.rpc_id(1, index)


@rpc("any_peer", "reliable")
func _squad_down_rpc(index: int) -> void:
	if is_host():
		_down[multiplayer.get_remote_sender_id()] = index
		_check_all_down()


func report_squad_up(index: int) -> void:
	if is_host():
		if _down.get(1, -1) == index:
			_down.erase(1)
	elif is_active():
		_squad_up_rpc.rpc_id(1, index)


@rpc("any_peer", "reliable")
func _squad_up_rpc(index: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host() and _down.get(id, -1) == index:
		_down.erase(id)


func _check_all_down() -> void:
	if not is_host() or not _down.has(1):
		return
	var index: int = _down[1]
	for id in roster:
		if _down.get(id, -1) != index:
			return
	_down.clear()
	_all_down.rpc(index)


@rpc("authority", "call_local", "reliable")
func _all_down(index: int) -> void:
	all_squads_down.emit(index)


func return_to_lobby() -> void:
	if is_host():
		_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	_started = false
	_ready_for_wave.clear()
	_down.clear()
	if is_host():
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).refuse_new_connections = false
		# Everyone picks players again; character select reports the new counts.
		for id in roster:
			roster[id]["joined"] = 0
			roster[id]["ready"] = 0
			roster[id]["players"] = []
		_compact()
		_push_roster()
	returned_to_lobby.emit()


func send_final_results(results: Dictionary) -> void:
	if in_game() and roster.size() > 1:
		_net_final_results.rpc(results)


@rpc("any_peer", "reliable")
func _net_final_results(results: Dictionary) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		final_results.emit(squad, results)


func send_players(players: Array, shots: Array, events: Array) -> void:
	if in_game() and roster.size() > 1:
		_net_players.rpc(players, shots, events)


@rpc("any_peer", "unreliable_ordered")
func _net_players(players: Array, shots: Array, events: Array) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		remote_players.emit(squad, players, shots, events)


## `healths` is each one's damage_to_kill(), so overkill shots there know when
## they've killed it.
func send_enemies(to_squad: int, wave: int, ids: PackedInt32Array,
		positions: PackedVector2Array, kinds: PackedByteArray, states: PackedByteArray,
		healths: PackedInt32Array, statuses: PackedByteArray) -> void:
	var peer := _peer_of_squad(to_squad)
	if in_game() and peer != 0:
		_net_enemies.rpc_id(peer, wave, ids, positions, kinds, states, healths, statuses)


@rpc("any_peer", "unreliable_ordered")
func _net_enemies(wave: int, ids: PackedInt32Array, positions: PackedVector2Array,
		kinds: PackedByteArray, states: PackedByteArray, healths: PackedInt32Array,
		statuses: PackedByteArray) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		remote_enemies.emit(squad, wave, ids, positions, kinds, states, healths, statuses)


func send_enemy_hit(owner_squad: int, enemy_id: int, damage: int, shooter_slot: int,
		knockback := Vector2.ZERO) -> void:
	var peer := _peer_of_squad(owner_squad)
	if in_game() and peer != 0:
		_net_enemy_hit.rpc_id(peer, enemy_id, damage, shooter_slot, knockback)


@rpc("any_peer", "reliable")
func _net_enemy_hit(enemy_id: int, damage: int, shooter_slot: int, knockback: Vector2) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		enemy_hit.emit(squad, enemy_id, damage, shooter_slot, knockback)


func send_enemy_died(enemy_id: int, killer_squad: int, killer_slot: int,
		point_shares: Dictionary, drops: int, at: Vector2) -> void:
	if in_game() and roster.size() > 1:
		_net_enemy_died.rpc(enemy_id, killer_squad, killer_slot, point_shares, drops, at)


@rpc("any_peer", "reliable")
func _net_enemy_died(enemy_id: int, killer_squad: int, killer_slot: int,
		point_shares: Dictionary, drops: int, at: Vector2) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		enemy_died.emit(squad, enemy_id, killer_squad, killer_slot, point_shares, drops, at)


func send_objective_report(wave: int, data: Dictionary) -> void:
	if is_host():
		objective_report.emit(my_squad(), wave, data)
	elif in_game():
		_net_objective_report.rpc_id(1, wave, data)


@rpc("any_peer", "reliable")
func _net_objective_report(wave: int, data: Dictionary) -> void:
	var squad := _sender_squad()
	if is_host() and squad >= 0:
		objective_report.emit(squad, wave, data)


func send_objective_state(wave: int, data: Dictionary) -> void:
	if is_host() and in_game() and roster.size() > 1:
		_net_objective_state.rpc(wave, data)


@rpc("authority", "reliable")
func _net_objective_state(wave: int, data: Dictionary) -> void:
	objective_state.emit(wave, data)


## `reliable`: false for frequent updates where only the latest matters.
func send_mode_message(to_squad: int, data: Array, reliable := true) -> void:
	if not in_game() or roster.size() < 2:
		return
	if to_squad < 0:
		if reliable:
			_net_mode_message.rpc(data)
		else:
			_net_mode_stream.rpc(data)
		return
	var peer := _peer_of_squad(to_squad)
	if peer == 0 or to_squad == my_squad():
		return
	if reliable:
		_net_mode_message.rpc_id(peer, data)
	else:
		_net_mode_stream.rpc_id(peer, data)


@rpc("any_peer", "reliable")
func _net_mode_message(data: Array) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		mode_message.emit(squad, data)


@rpc("any_peer", "unreliable_ordered")
func _net_mode_stream(data: Array) -> void:
	var squad := _sender_squad()
	if squad >= 0:
		mode_message.emit(squad, data)


func leave() -> void:
	stop_browsing()
	if _discovery:
		_discovery.close()
		_discovery = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	roster = {}
	_started = false
	_ready_for_wave.clear()
	_down.clear()


func _end(reason: String) -> void:
	var was_active := is_active()
	leave()
	if was_active:
		notice = reason
		session_ended.emit(reason)


func _entry(squad: int, player_name: String, team := 0) -> Dictionary:
	return {"squad": squad, "team": team, "since": _next_team_seq(), "name": player_name,
		"joined": 0, "ready": 0, "players": [], "unlocks": {}}


func _process(delta: float) -> void:
	if _discovery == null:
		return
	if is_host():
		_answer_queries()
	elif _browsing:
		_query_timer -= delta
		if _query_timer <= 0.0:
			_query_timer = QUERY_INTERVAL
			_send_query()
		_read_replies()
