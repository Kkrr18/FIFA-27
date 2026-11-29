class_name TouchControls
extends Control
## On-screen stick and buttons for touch devices.
##
## The phone has no keyboard, so without this the browser build would show a
## pitch you cannot play. It writes into the same actions the keyboard already
## uses (`InputManager`), through `Input.action_press()`, so no gameplay system
## knows a touch exists: the controller keeps reading the actions.
##
## Drawn with `_draw()` on purpose — no textures, no theme, no asset pipeline,
## and it looks the same on every device.
##
## Hidden unless the platform reports a touchscreen, so the desktop and the
## headless runs are unaffected.

## Stick base radius, in pixels of the design resolution.
const STICK_RADIUS := 96.0
## Stick knob radius.
const KNOB_RADIUS := 42.0
## Button radius.
const BUTTON_RADIUS := 52.0
## Distance from the screen edge to the centre of the controls.
const EDGE := 40.0

## Actions for the on-screen buttons, in draw order.
const BUTTON_ACTIONS: Array[StringName] = [&"shoot", &"pass", &"sprint"]
const BUTTON_LABELS: Array[String] = ["SHOOT", "PASS", "RUN"]

const STICK_IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.14)
const STICK_RIM := Color(1.0, 1.0, 1.0, 0.30)
const KNOB_COLOR := Color(1.0, 1.0, 1.0, 0.32)
const BUTTON_COLOR := Color(1.0, 1.0, 1.0, 0.14)
const BUTTON_HELD_COLOR := Color(1.0, 1.0, 1.0, 0.40)
const LABEL_COLOR := Color(1.0, 1.0, 1.0, 0.85)

## Show the controls even without a touchscreen, for a desktop browser test.
@export var always_show := false

## Used before the control has been laid out, and by tests outside a scene tree.
const DEFAULT_SIZE := Vector2(1280.0, 720.0)

var _active := false
var _stick_center := Vector2.ZERO
var _stick_origin := Vector2.ZERO
var _stick_offset := Vector2.ZERO
var _stick_touch := -1
var _button_centers: Array[Vector2] = []
## touch index -> action held by that finger.
var _button_touches: Dictionary = {}


func _ready() -> void:
	_active = always_show or DisplayServer.is_touchscreen_available()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


func is_active() -> bool:
	return _active


## Centre of the stick base, in this control's coordinates.
func stick_center() -> Vector2:
	return _stick_center


## Centres of the buttons, in this control's coordinates.
func button_centers() -> Array[Vector2]:
	return _button_centers


func _layout() -> void:
	var area := _area_size()
	var bottom := area.y - EDGE

	_stick_center = Vector2(EDGE + STICK_RADIUS, bottom - STICK_RADIUS)

	# Stacked up the right edge, the shoot button nearest the thumb.
	_button_centers.clear()
	var y := bottom - BUTTON_RADIUS
	for index in BUTTON_ACTIONS.size():
		_button_centers.append(Vector2(area.x - EDGE - BUTTON_RADIUS, y))
		y -= BUTTON_RADIUS * 2.0 + 14.0

	_request_redraw()


## The area the controls are laid out in: the control's own size once the
## scene has given it one, else the viewport, else a sane default so the
## layout is still computable outside a scene tree (tests).
func _area_size() -> Vector2:
	if size.x > 0.0 and size.y > 0.0:
		return size
	if is_inside_tree():
		return get_viewport_rect().size
	return DEFAULT_SIZE


func _input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_touch(touch.index, touch.position)
		else:
			_end_touch(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_touch:
			_move_stick(drag.position)
			get_viewport().set_input_as_handled()


func _begin_touch(index: int, position: Vector2) -> void:
	var local := _to_local(position)

	for button_index in _button_centers.size():
		if local.distance_to(_button_centers[button_index]) <= BUTTON_RADIUS * 1.25:
			var action := BUTTON_ACTIONS[button_index]
			_button_touches[index] = action
			Input.action_press(action)
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

	# The left half of the screen is the stick, so a thumb landing anywhere
	# there starts from where it landed instead of snapping to a fixed centre.
	if local.x <= _area_size().x * 0.5:
		_stick_touch = index
		_stick_origin = local
		_stick_offset = Vector2.ZERO
		queue_redraw()


func _end_touch(index: int) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		_stick_origin = Vector2.ZERO
		_stick_offset = Vector2.ZERO
		_apply_stick()
		queue_redraw()
		return

	if _button_touches.has(index):
		var action: StringName = _button_touches[index]
		_button_touches.erase(index)
		Input.action_release(action)
		queue_redraw()


func _move_stick(position: Vector2) -> void:
	var offset := _to_local(position) - _stick_origin
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_stick_offset = offset
	_apply_stick()
	queue_redraw()


## Push the stick position into the movement actions the keyboard already uses.
func _apply_stick() -> void:
	var direction := _stick_offset / STICK_RADIUS
	_set_action(&"move_right", direction.x)
	_set_action(&"move_left", -direction.x)
	_set_action(&"move_forward", -direction.y)
	_set_action(&"move_back", direction.y)


static func _set_action(action: StringName, strength: float) -> void:
	# Guarded because the actions are registered by InputManager at run time:
	# outside the game (tests, the editor) they may not exist yet, and pressing
	# an unknown action is an engine error.
	if not InputMap.has_action(action):
		return
	if strength > 0.05:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
	elif Input.is_action_pressed(action):
		Input.action_release(action)


static func is_action_held(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


## Redraw only when there is a canvas: the layout is also computed outside a
## scene tree, where a redraw request is meaningless.
func _request_redraw() -> void:
	if is_inside_tree():
		queue_redraw()


func _to_local(viewport_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_position


func _draw() -> void:
	if not _active:
		return

	# While a thumb is down, the stick is drawn where that thumb landed, so the
	# knob stays under the finger. Drawing it at the fixed corner position
	# instead would make the stick look broken on the first touch.
	var base := _stick_origin if _stick_touch >= 0 else _stick_center
	draw_circle(base, STICK_RADIUS, STICK_IDLE_COLOR)
	draw_arc(base, STICK_RADIUS, 0.0, TAU, 64, STICK_RIM, 2.0, true)
	draw_circle(base + _stick_offset, KNOB_RADIUS, KNOB_COLOR)

	for index in _button_centers.size():
		var center := _button_centers[index]
		var action := BUTTON_ACTIONS[index]
		var color := BUTTON_HELD_COLOR if is_action_held(action) else BUTTON_COLOR
		draw_circle(center, BUTTON_RADIUS, color)
		draw_arc(center, BUTTON_RADIUS, 0.0, TAU, 48, STICK_RIM, 2.0, true)
		var label := BUTTON_LABELS[index]
		draw_string(
			ThemeDB.fallback_font,
			center + Vector2(-BUTTON_RADIUS + 10.0, 6.0),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			18,
			LABEL_COLOR
		)
