extends Node
## Input bindings (controller first), device detection, prompts, and rumble.

var using_pad := true
var device := 0
var allow_rumble := true
var waiting := "" # action waiting for a new button

signal rebound
var last_pad := -1e9

# action: [pad binding, keyboard/mouse bindings, pad label, kbm label]
# Pad binding is a button, or [axis, direction].
var binds := {
	"steer_left": [[JOY_AXIS_LEFT_X, -1.0], [KEY_A], "LS", "A"],
	"steer_right": [[JOY_AXIS_LEFT_X, 1.0], [KEY_D], "LS", "D"],
	"lean_fwd": [[JOY_AXIS_LEFT_Y, -1.0], [KEY_W], "LS", "W"],
	"lean_back": [[JOY_AXIS_LEFT_Y, 1.0], [KEY_S], "LS", "S"],
	"cam_left": [[JOY_AXIS_RIGHT_X, -1.0], [], "RS", ""],
	"cam_right": [[JOY_AXIS_RIGHT_X, 1.0], [], "RS", ""],
	"spin_left": [JOY_BUTTON_LEFT_SHOULDER, [KEY_Q], "LB", "Q"],
	"spin_right": [JOY_BUTTON_RIGHT_SHOULDER, [KEY_R], "RB", "R"],
	"ollie": [JOY_BUTTON_A, [KEY_SPACE], "A", "Space"],
	"flip": [JOY_BUTTON_X, [MOUSE_BUTTON_LEFT], "X", "LMB"],
	"grab": [JOY_BUTTON_B, [MOUSE_BUTTON_RIGHT], "B", "RMB"],
	"grind": [JOY_BUTTON_Y, [KEY_E], "Y", "E"],
	"manual": [[JOY_AXIS_TRIGGER_RIGHT, 1.0], [KEY_SHIFT], "RT", "Shift"],
	"skill": [[JOY_AXIS_TRIGGER_LEFT, 1.0], [KEY_F], "LT", "F"],
	"pause": [JOY_BUTTON_START, [KEY_ESCAPE], "Start", "Esc"],
	"menu_left": [JOY_BUTTON_DPAD_LEFT, [KEY_LEFT], "", ""],
	"menu_right": [JOY_BUTTON_DPAD_RIGHT, [KEY_RIGHT], "", ""],
	"menu_ok": [JOY_BUTTON_A, [KEY_ENTER, KEY_SPACE], "A", "Space"],
	"menu_back": [JOY_BUTTON_B, [KEY_BACKSPACE], "B", "Backspace"],
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in binds:
		InputMap.add_action(a, 0.2)
		var p = binds[a][0]
		if p is Array:
			var m := InputEventJoypadMotion.new()
			m.device = -1
			m.axis = p[0]
			m.axis_value = p[1]
			InputMap.action_add_event(a, m)
		else:
			_button(a, p)
		for k in binds[a][1]:
			var e: InputEvent
			if k < 16:
				e = InputEventMouseButton.new()
				e.button_index = k
			else:
				e = InputEventKey.new()
				e.physical_keycode = k
			e.device = -1
			InputMap.action_add_event(a, e)
	using_pad = not Input.get_connected_joypads().is_empty()

func _button(a: String, b: int) -> void:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = b as JoyButton
	InputMap.action_add_event(a, e)

const CAN_REBIND := ["ollie", "flip", "grab", "grind", "manual", "skill", "spin_left", "spin_right"]
const PAD_NAMES := ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB"]

## Gives an action a new key, mouse button or pad button. Two actions never share one: they trade.
func rebind(action: String, e: InputEvent) -> bool:
	if not e.is_pressed() or not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		return false
	var is_pad := e is InputEventJoypadButton
	if e is InputEventKey and e.physical_keycode in [KEY_ESCAPE, KEY_W, KEY_A, KEY_S, KEY_D]:
		return false
	if is_pad and (e.button_index == JOY_BUTTON_START or e.button_index > JOY_BUTTON_RIGHT_SHOULDER):
		return false
	var old := first_event(action, is_pad)
	for other in CAN_REBIND:
		if other != action and old and InputMap.action_has_event(other, e):
			put(other, old, is_pad)
	put(action, e, is_pad)
	return true

func first_event(action: String, is_pad: bool) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if (e is InputEventJoypadButton or e is InputEventJoypadMotion) == is_pad:
			return e
	return null

func put(action: String, e: InputEvent, is_pad: bool) -> void:
	for x in InputMap.action_get_events(action):
		if (x is InputEventJoypadButton or x is InputEventJoypadMotion) == is_pad:
			InputMap.action_erase_event(action, x)
	var copy: InputEvent = e.duplicate()
	copy.device = -1
	InputMap.action_add_event(action, copy)
	binds[action][2 if is_pad else 3] = event_name(copy)

func event_name(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return PAD_NAMES[e.button_index] if e.button_index < PAD_NAMES.size() else "Button %d" % e.button_index
	if e is InputEventJoypadMotion:
		return "LT" if e.axis == JOY_AXIS_TRIGGER_LEFT else "RT"
	if e is InputEventMouseButton:
		return ["", "LMB", "RMB", "MMB"][e.button_index] if e.button_index < 4 else "Mouse %d" % e.button_index
	return OS.get_keycode_string(e.physical_keycode)

## [pad, keyboard] for every action that can change, ready for the save file.
func pack() -> Dictionary:
	var all := {}
	for a in CAN_REBIND:
		var row: Array = []
		for is_pad in [true, false]:
			var e := first_event(a, is_pad)
			if e is InputEventJoypadButton: row.append(["button", e.button_index])
			elif e is InputEventJoypadMotion: row.append(["axis", e.axis])
			elif e is InputEventMouseButton: row.append(["mouse", e.button_index])
			elif e is InputEventKey: row.append(["key", e.physical_keycode])
		all[a] = row
	return all

func unpack(all: Dictionary) -> void:
	for a in all:
		if a not in CAN_REBIND:
			continue
		for row in all[a]:
			var e: InputEvent
			match row[0]:
				"button":
					e = InputEventJoypadButton.new()
					e.button_index = int(row[1]) as JoyButton
				"axis":
					e = InputEventJoypadMotion.new()
					e.axis = int(row[1]) as JoyAxis
					e.axis_value = 1.0
				"mouse":
					e = InputEventMouseButton.new()
					e.button_index = int(row[1]) as MouseButton
				_:
					e = InputEventKey.new()
					e.physical_keycode = int(row[1]) as Key
			put(a, e, row[0] in ["button", "axis"])

func _input(e: InputEvent) -> void:
	if waiting != "":
		if e is InputEventKey and e.physical_keycode == KEY_ESCAPE and e.pressed:
			waiting = ""
			rebound.emit()
		elif rebind(waiting, e):
			waiting = ""
			rebound.emit()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		using_pad = true
		device = e.device
		last_pad = Time.get_ticks_msec()
	elif (e is InputEventKey or e is InputEventMouseButton) and Time.get_ticks_msec() - last_pad > 1000:
		using_pad = false # only changes the prompts; every device always works

func label(a: String) -> String:
	return binds[a][2 if using_pad else 3]

func rumble(weak: float, strong: float, time: float) -> void:
	if using_pad and allow_rumble:
		Input.start_joy_vibration(device, weak, strong, time)
