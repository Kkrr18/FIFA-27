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

## Stick base radius, in canvas units.
##
## Canvas units, deliberately, and sized for a phone. Sizing these from the
## window in pixels is wrong wherever the canvas is a device-pixel surface
## (a phone's is three times its size in points), and an earlier attempt at it
## made every control *smaller* instead of bigger. A fraction of the canvas is
## the same proportion on every screen.
const STICK_RADIUS := 160.0
## Stick knob radius.
const KNOB_RADIUS := 64.0
## Button radius. On a phone the canvas is about half its own size in points,
## so this is roughly a 45 point target — above the 44 point minimum.
const BUTTON_RADIUS := 90.0
## Distance from the screen edge to the controls.
const EDGE := 34.0
## Gap between two buttons.
const BUTTON_GAP := 20.0
## Fraction of the stick travel that does nothing, so a resting thumb is still.
const STICK_DEADZONE := 0.12
## How far outside a button a touch still counts, as a multiple of its radius.
const HIT_MARGIN := 1.2
## Button label size.
const LABEL_SIZE := 26

## Actions for the on-screen buttons, in draw order.
const BUTTON_ACTIONS: Array[StringName] = [&"shoot", &"pass", &"sprint"]
const BUTTON_LABELS: Array[String] = ["SHOOT", "PASS", "RUN"]

const STICK_IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.20)
const STICK_RIM := Color(1.0, 1.0, 1.0, 0.36)
const KNOB_COLOR := Color(1.0, 1.0, 1.0, 0.40)
const BUTTON_COLOR := Color(1.0, 1.0, 1.0, 0.20)
const BUTTON_HELD_COLOR := Color(1.0, 1.0, 1.0, 0.46)
const LABEL_COLOR := Color(1.0, 1.0, 1.0, 0.90)

## Show the controls even without a touchscreen, for a desktop browser test.
@export var always_show := false
## Multiple of the drawn size, set by the on-screen size button so the controls
## can be made comfortable while playing instead of by guessing here.
@export var size_scale := 1.0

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
	add_to_group("touch_controls")
	_active = always_show or DisplayServer.is_touchscreen_available()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


## Lay the controls out again, after the size changed.
func relayout() -> void:
	_layout()


func is_active() -> bool:
	return _active


## Centre of the stick base, in this control's coordinates.
func stick_center() -> Vector2:
	return _stick_center


## Centres of the buttons, in this control's coordinates.
func button_centers() -> Array[Vector2]:
	return _button_centers


## Stick radius in canvas units. Public because the tests and the drawing must
## agree on it.
func stick_radius() -> float:
	return STICK_RADIUS * maxf(size_scale, 0.5)


func knob_radius() -> float:
	return KNOB_RADIUS * maxf(size_scale, 0.5)


func button_radius() -> float:
	return BUTTON_RADIUS * maxf(size_scale, 0.5)


func _layout() -> void:
	var area := _area_size()
	var stick := stick_radius()
	var button := button_radius()

	_stick_center = Vector2(EDGE + stick, area.y - EDGE - stick)

	# A row along the bottom, under the right thumb: sprint, pass, shoot from
	# left to right. Sliding the thumb reaches all three without moving the
	# hand, and a row cannot run off the top of a short screen the way a
	# column did.
	var shoot := Vector2(area.x - EDGE - button, area.y - EDGE - button)
	var step := button * 2.0 + BUTTON_GAP
	_button_centers.clear()
	_button_centers.append(shoot)
	_button_centers.append(shoot - Vector2(step, 0.0))
	_button_centers.append(shoot - Vector2(step * 2.0, 0.0))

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
	var button := button_radius()

	for button_index in _button_centers.size():
		if local.distance_to(_button_centers[button_index]) <= button * HIT_MARGIN:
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
	var radius := stick_radius()
	var offset := _to_local(position) - _stick_origin
	if offset.length() > radius:
		offset = offset.normalized() * radius
	_stick_offset = offset
	_apply_stick()
	queue_redraw()


## Push the stick position into the movement actions the keyboard already uses.
##
## A deadzone keeps a resting thumb from drifting the player, and the rest of
## the travel is rescaled to a full 0..1 so the whole stick is useful instead of
## only its outer edge.
func _apply_stick() -> void:
	var radius := stick_radius()
	if radius <= 0.0:
		return
	var raw := _stick_offset / radius
	var travel := raw.length()
	var direction := Vector2.ZERO
	if travel > STICK_DEADZONE:
		var strength := (travel - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		direction = raw.normalized() * strength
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

	var stick := stick_radius()
	var knob := knob_radius()
	var button := button_radius()

	# While a thumb is down, the stick is drawn where that thumb landed, so the
	# knob stays under the finger. Drawing it at the fixed corner position
	# instead would make the stick look broken on the first touch.
	var base := _stick_origin if _stick_touch >= 0 else _stick_center
	draw_circle(base, stick, STICK_IDLE_COLOR)
	draw_arc(base, stick, 0.0, TAU, 64, STICK_RIM, 2.0, true)
	draw_circle(base + _stick_offset, knob, KNOB_COLOR)

	var font := ThemeDB.fallback_font
	for index in _button_centers.size():
		var center := _button_centers[index]
		var action := BUTTON_ACTIONS[index]
		var color := BUTTON_HELD_COLOR if is_action_held(action) else BUTTON_COLOR
		draw_circle(center, button, color)
		draw_arc(center, button, 0.0, TAU, 48, STICK_RIM, 2.0, true)
		draw_string(
			font,
			center + Vector2(-button, LABEL_SIZE * 0.35),
			BUTTON_LABELS[index],
			HORIZONTAL_ALIGNMENT_CENTER,
			button * 2.0,
			LABEL_SIZE,
			LABEL_COLOR
		)
