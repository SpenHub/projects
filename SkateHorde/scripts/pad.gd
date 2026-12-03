extends Node
## Input bindings (controller first), device detection, prompts, and rumble.

var using_pad := true
var device := 0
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

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		using_pad = true
		device = e.device
		last_pad = Time.get_ticks_msec()
	elif (e is InputEventKey or e is InputEventMouseButton) and Time.get_ticks_msec() - last_pad > 1000:
		using_pad = false # only changes the prompts; every device always works

func label(a: String) -> String:
	return binds[a][2 if using_pad else 3]

func rumble(weak: float, strong: float, time: float) -> void:
	if using_pad:
		Input.start_joy_vibration(device, weak, strong, time)
