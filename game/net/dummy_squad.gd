extends Node
## The player can't be hurt and walls don't stop it, so the Campaign's tide
## pushes it along its lane through anything in the way. Its squad always counts
## as at the checkpoint, so the real squad decides when the shop opens.

const ARG := "--dummy-squad"
const TEAMMATE_ARG := "--dummy-teammate"
const HEADLESS_ENV := "TRIANTIS_DUMMY_HEADLESS"
## No real controller gets this id.
const DEVICE := 90
const PLAYER_NAME := "Dummy"
const WINDOW_SIZE := Vector2i(720, 466)
const WINDOW_GAP := 40
const PRESS_EVERY := 0.3

static var _launched := 0

var _press_timer := 0.0
var _joining := false


static func requested() -> bool:
	return ARG in OS.get_cmdline_user_args()


static func wants_host_team() -> bool:
	return TEAMMATE_ARG in OS.get_cmdline_user_args()


static func launch(teammate := false) -> int:
	var args := PackedStringArray()
	# From the editor the executable is Godot itself: point it at the project.
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	if OS.get_environment(HEADLESS_ENV) in ["1", "true", "yes"]:
		args.append("--headless")
	else:
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		@warning_ignore("integer_division")
		var slot := posmod(_launched, maxi(screen.size.y / (WINDOW_SIZE.y + WINDOW_GAP), 1))
		var at := Vector2i(screen.end.x - WINDOW_SIZE.x - WINDOW_GAP,
			screen.position.y + WINDOW_GAP + slot * (WINDOW_SIZE.y + WINDOW_GAP))
		args.append_array(["--windowed", "--resolution", "%dx%d" % [WINDOW_SIZE.x, WINDOW_SIZE.y],
			"--position", "%d,%d" % [at.x, at.y]])
	args.append_array(["--", ARG])
	if teammate:
		args.append(TEAMMATE_ARG)
	_launched += 1
	return OS.create_process(OS.get_executable_path(), args)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # The shop and summaries pause the game.
	# Signed in as a guest, so character select has it joined already.
	Global.profiles.sign_in_guest(0, DEVICE, PLAYER_NAME)
	Squads.session_ended.connect(_on_session_ended)
	get_window().title = "Dummy squad"


func _on_session_ended(_reason: String) -> void:
	get_tree().quit()


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if not _joining:
		# Join once the title screen is up (it moves on to character select).
		if scene.scene_file_path != Global.TITLE_SCENE:
			return
		_joining = true
		var err := Squads.join("127.0.0.1", Squads.GAME_PORT)
		if err != OK:
			push_error("Dummy squad: couldn't join (%s)" % error_string(err))
			get_tree().quit(1)
		return
	# Nothing's left for a dummy to do then, and one left playing on its own
	# keeps a CPU core busy.
	if not Squads.is_active():
		get_tree().quit()
		return
	if scene.scene_file_path != Global.CHARACTER_SELECT_SCENE:
		return
	_press_timer -= delta
	if _press_timer > 0.0:
		return
	_press_timer = PRESS_EVERY
	if wants_host_team() and Squads.my_team() != Squads.team_of(0):
		if Squads.can_move_to(Squads.team_of(0)):
			Squads.request_team(Squads.team_of(0))
	for slot: Dictionary in scene.slots:
		if not slot.is_empty() and slot["device"] == DEVICE and slot["ready"]:
			return
	_press(JOY_BUTTON_A)


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = DEVICE
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
