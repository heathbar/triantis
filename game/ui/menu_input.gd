extends RefCounted
## Turns raw input events into per-device menu intents, so several players can
## each drive their own part of a screen at once (character select, shop).
##
## Intents: "accept", "start", "back", "bank", "reroll", "prev_tab",
##          "next_tab", "up", "down", "left", "right".
##   Keyboard:   Enter / Space, Escape, X, R, Q / E, arrows / WASD
##   Controller: A, Start, B, X, Y, LB / RB, D-pad / left stick
## The buttons are InputMap actions (INTENTS, set up in
## Global._setup_controller_ui_input); the left stick is read here.
##
## Holding up or down repeats it, like a held key: after REPEAT_DELAY, every
## REPEAT_INTERVAL. Screens get the repeats by calling held_repeats(delta)
## every frame (it checks the direction is still held each time, so a missed
## release can't leave it repeating).
##
## The triggers aren't menu intents (most screens have no use for them); a
## screen that wants them calls read_trigger(event) as well, which gives
## "prev_trigger" (LT) / "next_trigger" (RT), once per pull.

const STICK_PRESS := 0.6
const STICK_RELEASE := 0.3
## Seconds up / down has to be held before it starts repeating, then the
## seconds between repeats.
const REPEAT_DELAY := 0.35
const REPEAT_INTERVAL := 0.08
## [action, intent], checked in order. The keyboard's directions are "up" etc.
## (arrows and WASD); a controller's D-pad is in "ui_up" etc.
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

## Last left-stick direction (-1, 0, 1) per [device, axis], for edge detection.
var _stick := {}
## Whether each trigger is pulled, per [device, axis], for edge detection.
var _trigger := {}
## device -> {"intent": "up" | "down", "wait": seconds to the next repeat}.
var _held := {}


## Returns {"device": int, "intent": String}, or {} if the event isn't a menu press.
func read(event: InputEvent) -> Dictionary:
	var press := _read(event)
	if press.get("intent", "") in ["up", "down"]:
		_held[press["device"]] = {"intent": press["intent"], "wait": REPEAT_DELAY}
	return press


## The repeats due this frame from up / down being held: presses like read()
## returns, at most one per device. Call every frame the screen takes input.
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


## Stop repeating whatever is held (the screen stopped taking input).
func release_all() -> void:
	_held.clear()


## Whether `device` still holds the `intent` ("up" / "down") direction.
func _still_held(device: int, intent: String) -> bool:
	var up := intent == "up"
	if device == Global.KEYBOARD:
		return Input.is_action_pressed(&"up" if up else &"down")
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP if up else JOY_BUTTON_DPAD_DOWN):
		return true
	var y := Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
	return y <= -STICK_RELEASE if up else y >= STICK_RELEASE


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


## Left-stick pushes, as up / down / left / right presses (once per push).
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


## A trigger pull, as {"device", "intent": "prev_trigger" (LT) /
## "next_trigger" (RT)} (once per pull), or {}.
func read_trigger(event: InputEvent) -> Dictionary:
	if not (event is InputEventJoypadMotion) \
			or event.axis not in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return {}
	var key := [event.device, event.axis]
	var was: bool = _trigger.get(key, false)
	var pulled := was
	if event.axis_value >= STICK_PRESS:
		pulled = true
	elif event.axis_value < STICK_RELEASE:
		pulled = false
	_trigger[key] = pulled
	if not pulled or was:
		return {}
	return _result(event.device,
		"prev_trigger" if event.axis == JOY_AXIS_TRIGGER_LEFT else "next_trigger")


## Drop remembered stick state for a disconnected controller.
func forget(device: int) -> void:
	_held.erase(device)
	for key in _stick.keys():
		if key[0] == device:
			_stick.erase(key)
	for key in _trigger.keys():
		if key[0] == device:
			_trigger.erase(key)


func _result(device: int, intent: String) -> Dictionary:
	return {"device": device, "intent": intent}
