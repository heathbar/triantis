extends Control
## Junction test (the Braid dock's "Play junction", addons/braid_tools/): the
## editor runs this scene, which hosts a Squads Campaign game, starts dummy
## squads (scripts/net/dummy_squad.gd) to fill the other lanes, and once
## they've joined and readied up, starts the run: one act with the chosen
## junction in every chapter, in the chosen act's art (braid_game.gd reads
## the test from Squads.custom_settings["braid_test"], so every game builds
## the same act).
##
## The test comes in braid_game.gd's DEBUG_FILE: [test] junction = scene name
## ("" = the seed's own), act = 1-based act for the art, lanes = 2 to 4 (one
## for us, dummies in the rest), written = unix time. Plays with every
## connected controller, or the keyboard if there are none, like a strip test.

const BraidGame := preload("res://scripts/braid/braid_game.gd")
const BraidTuning := preload("res://scripts/braid/braid_tuning.gd")
const DummySquad := preload("res://scripts/net/dummy_squad.gd")

## Seconds to wait for the dummies to join and ready up (each starts a whole
## copy of the game first).
const JOIN_TIMEOUT := 60.0

var _label: Label
var _players: Array[Dictionary] = []
var _lanes := 2
var _dummies: Array[int] = []
var _wait := JOIN_TIMEOUT
var _started := false
var _failed := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.06, 0.07, 0.08)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 64)
	add_child(_label)

	var cfg := ConfigFile.new()
	if cfg.load(BraidGame.DEBUG_FILE) != OK:
		_fail("No junction test to play: start one from the Braid dock.")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BraidGame.DEBUG_FILE))
	var test := {
		"junction": str(cfg.get_value("test", "junction", "")),
		"act": int(cfg.get_value("test", "act", 1)),
	}
	_lanes = clampi(int(cfg.get_value("test", "lanes", 2)), 2, BraidTuning.MAX_LANES)

	_players = _default_players()
	var err := Squads.host(Global.MODE_BRAID, {"braid_test": test})
	if err != OK:
		_fail("Couldn't host a Squads game (%s). Is another copy of the game hosting one?"
			% error_string(err))
		return
	Squads.game_starting.connect(_on_game_starting)
	Squads.session_ended.connect(_on_session_ended)
	var names := []
	for p in _players:
		names.append([p["name"], int(p["character"]), true])
	Squads.set_local_status(_players.size(), _players.size(), names)
	for k in _lanes - 1:
		var pid := DummySquad.launch()
		if pid == -1:
			_fail("Couldn't start a dummy squad.")
			return
		_dummies.append(pid)
	_show_waiting()


func _process(delta: float) -> void:
	if _started or _failed:
		return
	_wait -= delta
	if Squads.roster.size() >= _lanes and Squads.all_squads_ready():
		_started = Squads.start_game()
		return
	if _wait <= 0.0:
		_fail("The dummy squad%s didn't join in %d s." % ["s" if _lanes > 2 else "", JOIN_TIMEOUT])
		return
	_show_waiting()


func _show_waiting() -> void:
	var junction: String = Squads.custom_settings.get("braid_test", {}).get("junction", "")
	_label.text = "Junction test: %s\n\nWaiting for %d dummy squad%s...  (%d of %d squads in)" % [
		junction if not junction.is_empty() else "the seed's junctions",
		_lanes - 1, "s" if _lanes > 2 else "", Squads.roster.size(), _lanes]


func _on_session_ended(reason: String) -> void:
	_fail("The Squads game closed: " + reason)


func _on_game_starting() -> void:
	Global.start_game(_players)


## Every connected controller, or the keyboard if there are none (as a strip
## test run straight from the editor).
func _default_players() -> Array[Dictionary]:
	var pads := Input.get_connected_joypads().filter(func(joy: int) -> bool:
		return joy != DummySquad.DEVICE)
	var devices: Array = pads.slice(0, Global.MAX_PLAYERS) if not pads.is_empty() else [Global.KEYBOARD]
	var out: Array[Dictionary] = []
	for i in devices.size():
		out.append({"slot": i, "device": devices[i], "character": i, "name": "P%d" % (i + 1)})
	return out


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	_label.text = message + "\n\nStop the game to close this."
	push_warning("Braid junction test: " + message)
	for pid in _dummies:
		OS.kill(pid)
	_dummies.clear()
	if Squads.is_active():
		Squads.leave()
