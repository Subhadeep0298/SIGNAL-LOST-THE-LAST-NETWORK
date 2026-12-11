## On-screen analog stick. Works with touch and mouse.
class_name VirtualJoystick
extends Control

signal moved(vec: Vector2)

var radius := 90.0
var knob_radius := 40.0
var _touch_index := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO
var value := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(radius * 2 + 40, radius * 2 + 40)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_center = size / 2.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update(event.position)
		elif not event.pressed and event.index == _touch_index:
			_release()
		accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update(event.position)
		accept_event()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		# Mouse emulated from a touch: the touch events above already drive the
		# stick. Handling both made a second finger fight the first one.
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_index = 0
			_update(event.position)
		else:
			_release()
		accept_event()
	elif event is InputEventMouseMotion and _touch_index == 0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_update(event.position)
		accept_event()

func _update(pos: Vector2) -> void:
	_center = size / 2.0
	var d := pos - _center
	if d.length() > radius:
		d = d.normalized() * radius
	_knob = d
	value = d / radius
	moved.emit(value)
	queue_redraw()

## Drops the finger (used when the app loses focus mid-touch: Android
## never sends the release, so the stick would stay held).
func release() -> void:
	if _touch_index != -1 or value != Vector2.ZERO:
		_release()

func _release() -> void:
	_touch_index = -1
	_knob = Vector2.ZERO
	value = Vector2.ZERO
	moved.emit(value)
	queue_redraw()

func _draw() -> void:
	_center = size / 2.0
	draw_circle(_center, radius, Color(0.05, 0.1, 0.18, 0.45))
	draw_arc(_center, radius, 0, TAU, 48, Color(0.35, 0.9, 1.0, 0.5), 3.0, true)
	draw_circle(_center + _knob, knob_radius, Color(0.35, 0.9, 1.0, 0.35))
	draw_arc(_center + _knob, knob_radius, 0, TAU, 32, Color(0.6, 0.95, 1.0, 0.9), 3.0, true)
