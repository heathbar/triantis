extends Node2D
## Reviving: a player standing over a knocked-out one holds X (E on the
## keyboard) for HOLD seconds and brings them back with one full heart. It
## works on our own squad's players and, in a Squads game, on other squads'
## too (shown here as remote players: scripts/net/remote_player.gd). Then our
## game times the hold and tells theirs, which revives its player; that can
## bring a squad that was out back in (GameBase.revive_player). Walls and
## fences (Campaign lanes) are in the way: nobody revives through them.
##
## While someone is in reach an X bubble shows over the knocked-out player,
## and a ring round them fills as the button is held (and empties again,
## DECAY times as fast, once it's let go). Another squad reviving one of ours
## sends how far it's got, so we see the ring fill here too.
##
## GameBase adds one (game_base.gd); it finds the players itself, and asks
## GameBase.can_revive whether one of ours may be revived right now.
##
## Messages (Squads mode messages, to the downed player's squad):
##   ["reviving", slot, fraction]  how far the hold is (unreliable)
##   ["revive", slot, name]        done: revive your player `slot` (reliable)

const BraidPrompt := preload("res://scripts/braid/braid_prompt.gd")

## Seconds the button must be held.
const HOLD := 1.0
## A reviver's centre must be this close to the knocked-out player's.
const REACH := 22.0
## Once nobody holds, progress drains this many times as fast as it filled.
const DECAY := 2.0
## Nobody revives through these.
const BLOCKERS := PhysicsLayers.WALLS | PhysicsLayers.FENCES
const PROMPT_OFFSET := Vector2(0, -22)
const RING_RADIUS := 12.0
const RING_COLOR := Color(0.45, 1.0, 0.55)
## Seconds between progress updates to the downed player's squad, and how
## long one counts for there.
const SEND_INTERVAL := 0.1
const INCOMING_STALE := 0.35
## After asking another squad to revive one of theirs, don't ask again for
## this long (their player shows as up once the news gets back).
const ASK_AGAIN_AFTER := 1.0

## The game (GameBase).
var game: Node2D

## Our knocked-out player -> seconds held so far.
var _progress := {}
## Another squad's knocked-out player ((squad << 4) | slot) -> seconds held
## so far by ours.
var _remote_progress := {}
## Remote key -> _clock when we asked their squad to revive them.
var _asked := {}
## Our player's slot -> [fraction, _clock] another squad says it has got to.
var _incoming := {}
## This frame's X bubbles: [world position, keyboard player?].
var _prompts := []
## This frame's rings: [world position, fraction].
var _rings := []
var _send_timer := 0.0
var _clock := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 60  # Over players and walls.
	Squads.mode_message.connect(_on_mode_message)


func _physics_process(delta: float) -> void:
	_clock += delta
	_prompts.clear()
	_rings.clear()
	if not game.is_wave_running():
		_progress.clear()
		_remote_progress.clear()
		queue_redraw()
		return
	var revivers := _revivers()
	# Ours.
	for player: Node2D in game.revivable_players():
		if not player.is_dead() or not game.can_revive(player):
			_progress.erase(player)
			continue
		var who := _tend(_progress, player, player.global_position, revivers, delta)
		var fraction: float = _progress.get(player, 0.0) / HOLD
		var news: Array = _incoming.get(player.player_index, [])
		if not news.is_empty() and _clock - float(news[1]) < INCOMING_STALE:
			fraction = maxf(fraction, float(news[0]))
		if fraction > 0.0:
			_rings.append([player.global_position, fraction])
		if who and _progress.get(player, 0.0) >= HOLD:
			_progress.erase(player)
			game.revive_player(player, who.display_name(), who)
	# Other squads'.
	var link: Node = game.get("link")
	if link and link.has_method("remote_player_keys"):
		for key: int in link.remote_player_keys():
			var proxy: Node2D = link.remote_player(key)
			if proxy == null or proxy.is_alive() or not proxy.visible \
					or _clock - float(_asked.get(key, -INF)) < ASK_AGAIN_AFTER:
				_remote_progress.erase(key)
				continue
			var who := _tend(_remote_progress, key, proxy.global_position, revivers, delta)
			var held: float = _remote_progress.get(key, 0.0)
			if held > 0.0:
				_rings.append([proxy.global_position, held / HOLD])
			if who and held >= HOLD:
				_remote_progress.erase(key)
				_asked[key] = _clock
				Squads.send_mode_message(key >> 4, ["revive", key & 15, who.display_name()])
				var tracker := ChallengeTracker.find(self)
				if tracker:
					tracker.revived_remote(who, key >> 4)
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = SEND_INTERVAL
			for key: int in _remote_progress:
				Squads.send_mode_message(key >> 4,
					["reviving", key & 15, float(_remote_progress[key]) / HOLD], false)
	queue_redraw()


## Our players who can revive someone right now.
func _revivers() -> Array:
	var out := []
	for p: Node2D in game.all_players:
		if p.is_dead() or p.dummy or p.is_mounted() or p.is_carrying():
			continue
		if p.keypad != null and is_instance_valid(p.keypad):
			continue
		out.append(p)
	return out


## One knocked-out player at `at` (`key` in `table`): the bubble if any of
## `revivers` is in reach, and the hold timed. Returns whoever is holding
## (null if nobody).
func _tend(table: Dictionary, key: Variant, at: Vector2, revivers: Array, delta: float) -> Node:
	var in_reach := false
	var keyboard := false
	var holder: Node = null
	for r: Node2D in revivers:
		if r.global_position.distance_to(at) > REACH or not _clear_between(r.global_position, at):
			continue
		if not in_reach:
			keyboard = r.device == Global.KEYBOARD
		in_reach = true
		if holder == null and r.interact_held():
			holder = r
	var held: float = table.get(key, 0.0)
	held = clampf(held + (delta if holder else -delta * DECAY), 0.0, HOLD)
	if held > 0.0:
		table[key] = held
	else:
		table.erase(key)
	if in_reach:
		_prompts.append([at, keyboard])
	return holder


## No wall or fence between `a` and `b`.
func _clear_between(a: Vector2, b: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(a, b, BLOCKERS)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _on_mode_message(squad: int, data: Array) -> void:
	if data.size() < 3 or squad == Squads.my_squad():
		return
	match str(data[0]):
		"reviving":
			_incoming[int(data[1])] = [clampf(float(data[2]), 0.0, 1.0), _clock]
		"revive":
			_incoming.erase(int(data[1]))
			for player: Node in game.all_players:
				if player.player_index == int(data[1]) and player.is_dead() and game.can_revive(player):
					game.revive_player(player, str(data[2]))


func _draw() -> void:
	for ring: Array in _rings:
		BraidPrompt.draw_ring(self, ring[0], RING_RADIUS, ring[1], RING_COLOR)
	for prompt: Array in _prompts:
		BraidPrompt.draw_button(self, prompt[0] + PROMPT_OFFSET, prompt[1])
