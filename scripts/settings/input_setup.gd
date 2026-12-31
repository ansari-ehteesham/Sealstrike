class_name InputSetup
extends RefCounted
## Adds the game's extra buttons at start-up: seal arts, ultimate, pause, and a full separate
## set for each player of a two-player match. (Walking, jumping, punch and kick for one player
## are in the project's Input Map.)
##
##   one player : move_left, jump, punch ... art_1, art_2, art_3, ultimate
##   two players: the same names with p1_ or p2_ in front

const DEADZONE := 0.35
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"jump", &"crouch", &"punch", &"kick",
		&"art_1", &"art_2", &"art_3", &"ultimate"]

const P1_KEYS := {
	&"move_left": [KEY_A], &"move_right": [KEY_D], &"jump": [KEY_W, KEY_SPACE], &"crouch": [KEY_S],
	&"punch": [KEY_J], &"kick": [KEY_K], &"art_1": [KEY_U], &"art_2": [KEY_I], &"art_3": [KEY_O],
	&"ultimate": [KEY_L],
}
## The number pad, with the keys left of the arrows for laptops without one.
const P2_KEYS := {
	&"move_left": [KEY_LEFT], &"move_right": [KEY_RIGHT], &"jump": [KEY_UP], &"crouch": [KEY_DOWN],
	&"punch": [KEY_KP_1, KEY_COMMA], &"kick": [KEY_KP_2, KEY_PERIOD], &"art_1": [KEY_KP_4, KEY_BRACKETLEFT],
	&"art_2": [KEY_KP_5, KEY_BRACKETRIGHT], &"art_3": [KEY_KP_6, KEY_APOSTROPHE],
	&"ultimate": [KEY_KP_3, KEY_SLASH],
}
const PAD_BUTTONS := {
	&"move_left": JOY_BUTTON_DPAD_LEFT, &"move_right": JOY_BUTTON_DPAD_RIGHT, &"jump": JOY_BUTTON_A,
	&"crouch": JOY_BUTTON_DPAD_DOWN, &"punch": JOY_BUTTON_X, &"kick": JOY_BUTTON_B,
	&"art_1": JOY_BUTTON_RIGHT_SHOULDER, &"art_2": JOY_BUTTON_LEFT_SHOULDER,
	&"ultimate": JOY_BUTTON_Y,
}
const PAD_AXES := {
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"jump": [JOY_AXIS_LEFT_Y, -1.0], &"crouch": [JOY_AXIS_LEFT_Y, 1.0], &"art_3": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}
const ANY_DEVICE := -1


static func register() -> void:
	for move: StringName in [&"art_1", &"art_2", &"art_3", &"ultimate"]:
		_add(move, P1_KEYS[move], ANY_DEVICE)
	for move in MOVES:
		_add(StringName("p1_" + move), P1_KEYS[move], 0)
		_add(StringName("p2_" + move), P2_KEYS[move], 1)
	_add(&"pause", [KEY_ESCAPE], ANY_DEVICE)
	_add_button(&"pause", JOY_BUTTON_START, ANY_DEVICE)


## With only one gamepad, player two gets it (player one has the keyboard).
static func share_gamepads() -> void:
	var pads := Input.get_connected_joypads()
	var p1 := pads[0] if pads.size() > 1 else 99
	var p2 := pads[1] if pads.size() > 1 else (pads[0] if pads.size() == 1 else 99)
	for move in MOVES:
		for pair: Array in [["p1_", p1], ["p2_", p2]]:
			for event in InputMap.action_get_events(StringName(pair[0] + move)):
				if event is InputEventJoypadButton or event is InputEventJoypadMotion:
					event.device = pair[1]


## The key to show on screen for a move ("" = none).
static func key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			var code := KEY_NONE
			# The number pad is the same on every keyboard, and Num Lock would change its names.
			var on_pad := OS.get_keycode_string(key.physical_keycode).begins_with("Kp ")
			if not on_pad and DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
			return OS.get_keycode_string(code if code != KEY_NONE else key.physical_keycode).replace("Kp ", "Num ")
	return ""


static func _add(action: StringName, keys: Array, device: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for code: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.device = ANY_DEVICE
		InputMap.action_add_event(action, event)
	var move := StringName(String(action).trim_prefix("p1_").trim_prefix("p2_"))
	if PAD_BUTTONS.has(move):
		_add_button(action, PAD_BUTTONS[move], device)
	if PAD_AXES.has(move):
		var motion := InputEventJoypadMotion.new()
		motion.axis = PAD_AXES[move][0]
		motion.axis_value = PAD_AXES[move][1]
		motion.device = device
		InputMap.action_add_event(action, motion)


static func _add_button(action: StringName, button: JoyButton, device: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = device
	InputMap.action_add_event(action, event)
