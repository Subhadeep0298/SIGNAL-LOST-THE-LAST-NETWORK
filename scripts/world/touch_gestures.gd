## Multitouch gesture tracker for the camera.
## Only touches that began on empty screen (not on a button, joystick or panel)
## are fed here, so camera gestures never steal input from the UI.
## One finger = orbit (drag delta). Two fingers = pinch zoom (distance ratio).
class_name TouchGestures
extends RefCounted

## index -> current position, for touches the camera owns.
var touches: Dictionary = {}
var _pinch_dist := 0.0

func owns(index: int) -> bool:
	return touches.has(index)

func count() -> int:
	return touches.size()

func clear() -> void:
	touches.clear()
	_pinch_dist = 0.0

func press(index: int, pos: Vector2) -> void:
	touches[index] = pos
	_reset_pinch()

func release(index: int) -> void:
	touches.erase(index)
	_reset_pinch()

## Feeds a drag. Returns {"orbit": Vector2, "zoom": float}. zoom multiplies
## the camera distance: previous / current finger spread, so spreading the
## fingers gives < 1 (move closer) and pinching gives > 1 (move away).
func drag(index: int, pos: Vector2) -> Dictionary:
	var out := {"orbit": Vector2.ZERO, "zoom": 1.0}
	if not touches.has(index):
		return out
	var prev: Vector2 = touches[index]
	touches[index] = pos
	if touches.size() == 1:
		out["orbit"] = pos - prev
	elif touches.size() >= 2:
		var d := _finger_distance()
		if _pinch_dist > 1.0 and d > 1.0:
			out["zoom"] = _pinch_dist / d
		_pinch_dist = d
	return out

func _finger_distance() -> float:
	var keys := touches.keys()
	keys.sort()
	return (touches[keys[0]] as Vector2).distance_to(touches[keys[1]])

func _reset_pinch() -> void:
	_pinch_dist = _finger_distance() if touches.size() >= 2 else 0.0
