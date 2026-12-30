## Lets a Button react to any finger, not only the first one.
##
## Godot only turns touch index 0 into an (emulated) mouse click, and Button
## only listens to mouse clicks. So while one thumb holds the joystick, a tap on
## RUN or the interact button with the other thumb was ignored. This helper
## handles InputEventScreenTouch for the other fingers (and for finger 0 too
## when mouse emulation is turned off in the project settings).
class_name MultiTouch
extends RefCounted

static func enable(b: BaseButton) -> void:
	b.gui_input.connect(func(e: InputEvent): _on_input(b, e))

static func _emulation_on() -> bool:
	return bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))

## True when this touch must be handled here (Godot will not click for it).
static func needs_handling(e: InputEvent) -> bool:
	if not (e is InputEventScreenTouch):
		return false
	return e.index != 0 or not _emulation_on()

static func _on_input(b: BaseButton, e: InputEvent) -> void:
	if not needs_handling(e) or b.disabled or not b.is_visible_in_tree():
		return
	var t := e as InputEventScreenTouch
	# Act on release inside the button, like a normal click.
	if t.pressed:
		b.accept_event()
		return
	if not Rect2(Vector2.ZERO, b.size).has_point(t.position):
		return
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	b.accept_event()
