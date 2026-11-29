class_name ViewSettings
extends Control
## On-screen framing and control-size buttons.
##
## These exist because the person using the build is the only one who can see
## it: judging a camera distance or a button size from numbers alone led to two
## wrong guesses in a row. Two buttons cycle the choices while the game runs, so
## one session settles what a week of guessing could not.
##
## Visible only where there is a touchscreen, like TouchControls, so the desktop
## and the headless runs are unaffected.

const CAMERA_GROUP := "match_camera"
const CONTROLS_GROUP := "touch_controls"

## Camera presets, from the widest broadcast view to the closest chase.
##
## Metres and degrees. `tracking` is how much of the action's X and Z the
## camera follows: a nearer camera follows less, or the view slides too much.
const CAMERA_PRESETS := [
	{"label": "FAR", "height": 16.0, "distance": 26.0, "fov": 55.0, "tracking": 0.9},
	{"label": "WIDE", "height": 16.0, "distance": 26.0, "fov": 40.0, "tracking": 0.9},
	{"label": "MID", "height": 14.0, "distance": 22.0, "fov": 34.0, "tracking": 0.9},
	{"label": "NEAR", "height": 11.0, "distance": 17.0, "fov": 42.0, "tracking": 0.85},
]

## Control size steps, as a multiple of the drawn radius.
const SIZE_STEPS := [0.9, 1.0, 1.3, 1.7]

const BUTTON_WIDTH := 220.0
const BUTTON_HEIGHT := 62.0
const EDGE := 24.0
const GAP := 12.0
const LABEL_SIZE := 24
const FILL := Color(0.06, 0.07, 0.09, 0.55)
const FILL_HELD := Color(0.06, 0.07, 0.09, 0.85)
const RIM := Color(1.0, 1.0, 1.0, 0.28)
const LABEL_COLOR := Color(1.0, 1.0, 1.0, 0.92)

## Show the buttons even without a touchscreen, for a desktop browser.
@export var always_show := false
## Preset the game starts on: the long lens from the broadcast stand, which is
## what the match scene's camera is built with.
@export var camera_index := 1
## Size step the game starts on: 1.0, the drawn size.
@export var size_index := 1

## Used before the control has been laid out, and by tests outside a scene tree.
const DEFAULT_SIZE := Vector2(1280.0, 720.0)

var _active := false
var _touches: Dictionary = {}
var _rects: Array[Rect2] = []


func _ready() -> void:
	_active = always_show or DisplayServer.is_touchscreen_available()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()
	_apply_all()


## Camera preset by index, wrapping. Pure, so the table can be checked without
## a scene.
static func camera_preset(index: int) -> Dictionary:
	var wrapped := wrapi(index, 0, CAMERA_PRESETS.size())
	var preset: Dictionary = CAMERA_PRESETS[wrapped]
	return preset


## Next index in a cycle of `count`, wrapping. Pure.
static func next_index(index: int, count: int) -> int:
	if count <= 0:
		return 0
	return wrapi(index + 1, 0, count)


func cam_button_rect() -> Rect2:
	return _rect_at(0)


func size_button_rect() -> Rect2:
	return _rect_at(1)


func camera_label() -> String:
	var preset := ViewSettings.camera_preset(camera_index)
	return "CAM %s" % String(preset["label"])


func size_label() -> String:
	return "UI %.1fx" % float(SIZE_STEPS[wrapi(size_index, 0, SIZE_STEPS.size())])


## Cycle the camera and apply it to the match camera.
func cycle_camera() -> void:
	camera_index = ViewSettings.next_index(camera_index, CAMERA_PRESETS.size())
	_apply_camera()
	_request_redraw()


## Cycle the control size and apply it to the touch controls.
func cycle_size() -> void:
	size_index = ViewSettings.next_index(size_index, SIZE_STEPS.size())
	_apply_size()
	_request_redraw()


func _rect_at(index: int) -> Rect2:
	if index >= 0 and index < _rects.size():
		return _rects[index]
	return Rect2()


func _layout() -> void:
	var area := _area_size()
	_rects.clear()
	var y := EDGE
	for index in 2:
		var x := area.x - EDGE - BUTTON_WIDTH
		_rects.append(Rect2(Vector2(x, y), Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)))
		y += BUTTON_HEIGHT + GAP
	_request_redraw()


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
			var local := _to_local(touch.position)
			for index in _rects.size():
				if _rects[index].has_point(local):
					_touches[touch.index] = index
					if index == 0:
						cycle_camera()
					else:
						cycle_size()
					get_viewport().set_input_as_handled()
					return
		elif _touches.has(touch.index):
			_touches.erase(touch.index)
			_request_redraw()


func _apply_all() -> void:
	_apply_camera()
	_apply_size()


## Push the current preset into the match camera.
func _apply_camera() -> void:
	if not is_inside_tree():
		return
	var camera := get_tree().get_first_node_in_group(CAMERA_GROUP) as Camera3D
	if camera == null:
		return
	var preset := ViewSettings.camera_preset(camera_index)
	camera.set(&"height", float(preset["height"]))
	camera.set(&"distance", float(preset["distance"]))
	camera.set(&"tracking", float(preset["tracking"]))
	camera.fov = float(preset["fov"])


## Push the current step into the touch controls.
func _apply_size() -> void:
	if not is_inside_tree():
		return
	var controls := get_tree().get_first_node_in_group(CONTROLS_GROUP) as TouchControls
	if controls == null:
		return
	controls.size_scale = float(SIZE_STEPS[wrapi(size_index, 0, SIZE_STEPS.size())])
	controls.relayout()


func _to_local(viewport_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_position


func _request_redraw() -> void:
	if is_inside_tree():
		queue_redraw()


func _draw() -> void:
	if not _active:
		return

	var font := ThemeDB.fallback_font
	var labels := [camera_label(), size_label()]
	for index in _rects.size():
		var rect := _rects[index]
		var held := _touches.values().has(index)
		draw_rect(rect, FILL_HELD if held else FILL, true)
		draw_rect(rect, RIM, false, 2.0)
		draw_string(
			font,
			rect.position + Vector2(0.0, rect.size.y * 0.66),
			String(labels[index]),
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			LABEL_SIZE,
			LABEL_COLOR
		)
