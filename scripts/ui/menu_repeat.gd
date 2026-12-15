extends Node
## Held D-pad / left-stick up or down repeats in the menus that use Godot's
## own focus navigation (title screen, custom game, Boss Test, pause menu...),
## like a held key: after MenuInput.REPEAT_DELAY, every
## MenuInput.REPEAT_INTERVAL. The keyboard already repeats there (key echo);
## controllers don't, so this sends the repeats as ui_up / ui_down actions.
## Only while a visible control has focus, so holding the stick to walk in a
## game does nothing. Screens that drive their own cursors (the shop,
## character select...) repeat through MenuInput.held_repeats instead.
##
## Global adds one. It keeps running while the game is paused (pause menu).

const MenuInput := preload("res://scripts/ui/menu_input.gd")

## -1 up, 1 down, 0 neither, and the seconds until the next repeat.
var _dir := 0
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var dir := _held_dir()
	if dir != _dir:
		# Newly pressed (the press itself navigates as usual) or let go.
		_dir = dir
		_wait = MenuInput.REPEAT_DELAY
		return
	if dir == 0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = MenuInput.REPEAT_INTERVAL
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_visible_in_tree():
		return
	var event := InputEventAction.new()
	event.action = &"ui_up" if dir < 0 else &"ui_down"
	event.pressed = true
	get_viewport().push_input(event)


## Up or down held on a controller's D-pad or left stick: any controller's,
## or only player 1's on the title screen (ProfileService.menu_joypads).
func _held_dir() -> int:
	for device: int in Global.profiles.menu_joypads():
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP):
			return -1
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN):
			return 1
		var y := Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
		if y <= -MenuInput.STICK_PRESS:
			return -1
		if y >= MenuInput.STICK_PRESS:
			return 1
	return 0
