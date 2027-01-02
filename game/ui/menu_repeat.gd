extends Node
## The keyboard already repeats in Godot's focus navigation (key echo);
## controllers don't. Only while a visible control has focus, so holding the
## stick to walk in a game does nothing.

const MenuInput := preload("res://game/ui/menu_input.gd")

var _dir := 0
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var dir := _held_dir()
	if dir != _dir:
		# The press itself navigates as usual.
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
