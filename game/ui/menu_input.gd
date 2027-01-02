extends RefCounted
## held_repeats(delta) checks the direction is still held each time, so a missed
## release can't leave it repeating.

const STICK_PRESS := 0.6
const STICK_RELEASE := 0.3
const REPEAT_DELAY := 0.35
const REPEAT_INTERVAL := 0.08
const DPAD := {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT}
## Checked in order.
const INTENTS := [
	[&"escape", "back"],
	[&"menu_start", "start"],
	[&"ui_accept", "accept"],
	[&"menu_bank", "bank"],
	[&"menu_reroll", "reroll"],
	[&"menu_prev_tab", "prev_tab"],
	[&"menu_next_tab", "next_tab"],
	[&"up", "up"], [&"down", "down"], [&"left", "left"], [&"right", "right"],
	[&"ui_up", "up"], [&"ui_down", "down"], [&"ui_left", "left"], [&"ui_right", "right"],
]

var repeats: Array[String] = ["up", "down"]

## For edge detection.
var _stick := {}
var _held := {}


func read(event: InputEvent) -> Dictionary:
	var press := _read(event)
	if press.get("intent", "") in repeats:
		_held[press["device"]] = {"intent": press["intent"], "wait": REPEAT_DELAY}
	return press


func held_repeats(delta: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for device in _held.keys():
		var hold: Dictionary = _held[device]
		if not _still_held(device, hold["intent"]):
			_held.erase(device)
			continue
		hold["wait"] -= delta
		if hold["wait"] <= 0.0:
			hold["wait"] = REPEAT_INTERVAL
			out.append(_result(device, hold["intent"]))
	return out


func release_all() -> void:
	_held.clear()


func _still_held(device: int, intent: String) -> bool:
	if device == Global.KEYBOARD:
		return Input.is_action_pressed(intent)
	if Input.is_joy_button_pressed(device, DPAD[intent]):
		return true
	var push := Input.get_joy_axis(device, JOY_AXIS_LEFT_X if intent in ["left", "right"] else JOY_AXIS_LEFT_Y)
	return push <= -STICK_RELEASE if intent in ["up", "left"] else push >= STICK_RELEASE


func _read(event: InputEvent) -> Dictionary:
	var device: int
	if event is InputEventKey:
		device = Global.KEYBOARD
	elif event is InputEventJoypadButton:
		device = event.device
	else:
		return _read_stick(event)
	if not event.is_pressed() or event.is_echo():
		return {}
	for pair: Array in INTENTS:
		if event.is_action_pressed(pair[0]):
			return _result(device, pair[1])
	return {}


func _read_stick(event: InputEvent) -> Dictionary:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var key := [event.device, event.axis]
		var prev: int = _stick.get(key, 0)
		var dir := prev
		if event.axis_value <= -STICK_PRESS:
			dir = -1
		elif event.axis_value >= STICK_PRESS:
			dir = 1
		elif absf(event.axis_value) < STICK_RELEASE:
			dir = 0
		_stick[key] = dir
		if dir == prev or dir == 0:
			return {}
		if event.axis == JOY_AXIS_LEFT_X:
			return _result(event.device, "left" if dir < 0 else "right")
		return _result(event.device, "up" if dir < 0 else "down")

	return {}


func forget(device: int) -> void:
	_held.erase(device)
	for key in _stick.keys():
		if key[0] == device:
			_stick.erase(key)


func _result(device: int, intent: String) -> Dictionary:
	return {"device": device, "intent": intent}
