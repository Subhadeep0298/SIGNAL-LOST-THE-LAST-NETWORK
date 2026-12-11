## Screen safe area (notches, punch-hole cameras, rounded corners) expressed
## in viewport (UI) coordinates, so Controls can keep out of it.
##
## Android reports the safe area in physical window pixels through
## DisplayServer.get_display_safe_area(). With the canvas_items stretch mode the
## UI works in a scaled 1280x720-based space, so the insets are converted here.
## Tests and desktop previews can force insets with `override`.
class_name SafeArea
extends RefCounted

## Left, top, right, bottom in viewport pixels. Negative x = no override.
static var override := Vector4(-1, -1, -1, -1)
## Minimum breathing room from every screen edge, in viewport pixels.
const EDGE := 12.0

## Insets (left, top, right, bottom) in viewport pixels for `vp`.
static func insets(vp: Viewport) -> Vector4:
	var e := Vector4(EDGE, EDGE, EDGE, EDGE)
	if override.x >= 0.0:
		return Vector4(maxf(override.x, EDGE), maxf(override.y, EDGE), maxf(override.z, EDGE), maxf(override.w, EDGE))
	if vp == null or not (vp is Window):
		return e
	var win := vp as Window
	var ds := DisplayServer.get_name()
	if ds == "headless":
		return e
	var safe := DisplayServer.get_display_safe_area()
	var win_pos := DisplayServer.window_get_position()
	var win_size := Vector2(DisplayServer.window_get_size())
	if safe.size.x <= 0 or win_size.x <= 0:
		return e
	var vis := win.get_visible_rect().size
	var sx := vis.x / win_size.x
	var sy := vis.y / win_size.y
	var l := float(safe.position.x - win_pos.x) * sx
	var t := float(safe.position.y - win_pos.y) * sy
	var r := float((win_pos.x + int(win_size.x)) - (safe.position.x + safe.size.x)) * sx
	var b := float((win_pos.y + int(win_size.y)) - (safe.position.y + safe.size.y)) * sy
	return Vector4(maxf(l, EDGE), maxf(t, EDGE), maxf(r, EDGE), maxf(b, EDGE))

## The safe rectangle of the viewport, in viewport pixels.
static func rect(vp: Viewport) -> Rect2:
	var full := vp.get_visible_rect()
	var i := insets(vp)
	return Rect2(full.position + Vector2(i.x, i.y), full.size - Vector2(i.x + i.z, i.y + i.w))

## Runs `apply` now (if in the tree), when the node enters the tree, and
## whenever its viewport changes size (rotation, resize, UI scale change).
static func track(n: Node, apply: Callable) -> void:
	var hook := func():
		apply.call()
		var vp := n.get_viewport()
		if vp and not vp.size_changed.is_connected(apply):
			vp.size_changed.connect(apply)
	n.tree_entered.connect(hook)
	# Disconnect on exit: the viewport outlives the node, and a lambda whose
	# captured node was freed logs an error on every resize.
	n.tree_exiting.connect(func():
		var vp := n.get_viewport()
		if vp and vp.size_changed.is_connected(apply):
			vp.size_changed.disconnect(apply))
	if n.is_inside_tree():
		hook.call()

## Keeps a full-rect Control's offsets clear of the insets, plus `extra` px.
static func fit(c: Control, extra := 0.0) -> void:
	track(c, func():
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
		var i := insets(c.get_viewport())
		c.offset_left = i.x + extra
		c.offset_top = i.y + extra
		c.offset_right = -(i.z + extra)
		c.offset_bottom = -(i.w + extra))

## For a MarginContainer: margin = max(base, inset) on each side.
static func fit_margins(m: MarginContainer, base: Vector4) -> void:
	track(m, func():
		if not is_instance_valid(m) or not m.is_inside_tree():
			return
		var i := insets(m.get_viewport())
		m.add_theme_constant_override("margin_left", int(maxf(base.x, i.x)))
		m.add_theme_constant_override("margin_top", int(maxf(base.y, i.y)))
		m.add_theme_constant_override("margin_right", int(maxf(base.z, i.z)))
		m.add_theme_constant_override("margin_bottom", int(maxf(base.w, i.w))))
