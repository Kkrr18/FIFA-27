extends Node
## Input abstraction and action registration (autoload: `InputManager`).
##
## The actions are registered at runtime instead of being stored in
## project.godot. Two reasons:
##
## * project.godot serialises InputEvent objects as long inline dictionaries; a
##   typo there breaks the whole project on load, and it is unreviewable in a
##   diff. This file is readable, testable and version-controllable.
## * Touch and gamepad bindings will be added and swapped per platform, which is
##   a code decision, not an editor one.
##
## Gameplay code never reads Input directly: it asks this node. When the touch
## controls land (stage 9) they will push into the same API, so no gameplay
## system changes.

const MOVE_FORWARD := &"move_forward"
const MOVE_BACK := &"move_back"
const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const SPRINT := &"sprint"
const SHOOT := &"shoot"
const PASS := &"pass"
const SWITCH_PLAYER := &"switch_player"
const TOGGLE_DEBUG := &"toggle_debug"
const PAUSE_MATCH := &"pause_match"

## Deadzone for analogue sticks, applied per action.
const STICK_DEADZONE := 0.2


func _enter_tree() -> void:
	_register_default_bindings()


## Horizontal movement intent as a vector in the XZ plane: x = right/left,
## y = forward/back (forward is negative, matching Godot's -Z forward).
func read_move() -> Vector2:
	return Input.get_vector(MOVE_LEFT, MOVE_RIGHT, MOVE_FORWARD, MOVE_BACK)


func is_down(action: StringName) -> bool:
	return Input.is_action_pressed(action)


func just_pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action)


func _register_default_bindings() -> void:
	_register(MOVE_FORWARD, [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_register(MOVE_BACK, [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_register(MOVE_LEFT, [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_register(MOVE_RIGHT, [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_register(SPRINT, [_key(KEY_SHIFT), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_register(SHOOT, [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_register(PASS, [_key(KEY_E), _button(JOY_BUTTON_B)])
	_register(SWITCH_PLAYER, [_key(KEY_Q), _button(JOY_BUTTON_X)])
	_register(TOGGLE_DEBUG, [_key(KEY_F3), _button(JOY_BUTTON_BACK)])
	_register(PAUSE_MATCH, [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])


func _register(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, STICK_DEADZONE)
	for event in events:
		InputMap.action_add_event(action, event)


static func _key(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	return event


static func _axis(axis: int, direction: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	return event


static func _button(index: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	return event
