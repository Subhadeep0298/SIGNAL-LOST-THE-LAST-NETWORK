## Mobile layout audit: opens the HUD and every panel at several phone aspect
## ratios, safe-area insets and UI scales, and reports layout problems.
## Used by the test suite (must be clean) and by tests/ui_audit_report.gd.
extends RefCounted

## Smallest touch target (viewport px at UI scale 1). 720 px tall UI on a
## 6.5" 20:9 phone is about 10.6 px/mm, so 60 px is about 5.7 mm (36 dp);
## primary HUD controls are larger (see docs/mobile-ui.md).
const MIN_TARGET := 60.0
const MIN_FONT := 14

const ASPECTS := {"16:9": Vector2i(1280, 720), "19.5:9": Vector2i(1560, 720), "20:9": Vector2i(1600, 720)}

var issues: Array = []

func _vis(c: Control) -> bool:
	return c.is_visible_in_tree() and c.get_global_rect().size.x > 0.5 and c.get_global_rect().size.y > 0.5

## Inside a ScrollContainer: what matters is the scroll area, not the child.
func _in_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _clipped_out(c: Control) -> bool:
	# Children of a scroll container that are scrolled out of view are fine.
	var p := c.get_parent()
	while p:
		if p is ScrollContainer:
			return not (p as Control).get_global_rect().intersects(c.get_global_rect())
		p = p.get_parent()
	return false

func _path(c: Node, root: Node) -> String:
	var t := ""
	if c is Button:
		t = " '%s'" % (c as Button).text.substr(0, 24)
	elif c is Label:
		t = " '%s'" % (c as Label).text.substr(0, 24)
	return "%s%s" % [c.get_class(), t]

func audit_tree(screen: String, root: Control, vp: Viewport, scale: float, check_safe := true) -> void:
	var safe := SafeArea.rect(vp)
	var full := vp.get_visible_rect()
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if not _vis(c) or _clipped_out(c):
			continue
		var r := c.get_global_rect()
		# Interactive controls must sit inside the safe area; any control must be on screen.
		var interactive := c is BaseButton or c is Range and c.mouse_filter != Control.MOUSE_FILTER_IGNORE or c is LineEdit
		if c is ProgressBar:
			interactive = false
		if not full.grow(2.0).encloses(r) and not (c is ColorRect or c is TextureRect) and c.size.x < full.size.x + 2 and not _in_scroll(c):
			issues.append("%s: off screen %s at %s" % [screen, _path(c, root), r])
		elif check_safe and interactive and not safe.grow(1.0).encloses(r) and not _in_scroll(c):
			issues.append("%s: outside safe area %s at %s" % [screen, _path(c, root), r])
		if interactive and not c is ScrollBar:
			var mn := MIN_TARGET
			if c is Slider:
				if r.size.y * scale < 44.0:
					issues.append("%s: slider too thin %s (%.0f px)" % [screen, _path(c, root), r.size.y])
			elif minf(r.size.x, r.size.y) * scale < mn - 0.5:
				issues.append("%s: small touch target %s (%.0fx%.0f)" % [screen, _path(c, root), r.size.x, r.size.y])
		var need := c.get_combined_minimum_size()
		if (r.size.x + 1.0 < need.x or r.size.y + 1.0 < need.y) and not _in_scroll(c):
			issues.append("%s: squeezed below its minimum size %s (%s < %s)" % [screen, _path(c, root), r.size.round(), need.round()])
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF and (c as Label).text.length() > 8:
			var fsz := c.get_theme_font_size("font_size")
			if r.size.x < fsz * 5.0:
				issues.append("%s: squeezed text %s (%.0f px wide)" % [screen, _path(c, root), r.size.x])
		if c is Label or c is Button:
			var fs := c.get_theme_font_size("font_size")
			if fs * scale < MIN_FONT:
				issues.append("%s: tiny text %s (%d px)" % [screen, _path(c, root), fs])

## Panel frames must fit (their minimum size must not exceed the space they get).
func audit_panel_fit(screen: String, panel: Control, vp: Viewport) -> void:
	if not ("frame" in panel) or panel.frame == null:
		return
	var f: Control = panel.frame
	var need := f.get_combined_minimum_size()
	var safe := SafeArea.rect(vp)
	if need.x > safe.size.x + 1 or need.y > safe.size.y + 1:
		issues.append("%s: panel needs %s but safe area is %s (content cut off)" % [screen, need.round(), safe.size.round()])

## HUD widgets must not overlap each other.
func audit_hud_overlap(screen: String, hud: Control) -> void:
	var widgets: Array = []
	for c in hud.get_children():
		if c is Control and _vis(c) and c != hud.get("touch_layer") and c != hud.get("toast_box"):
			widgets.append(c)
	var tl: Control = hud.get("touch_layer")
	if tl and tl.visible:
		for c in tl.get_children():
			if _vis(c): widgets.append(c)
	for i in widgets.size():
		for j in range(i + 1, widgets.size()):
			var a: Rect2 = widgets[i].get_global_rect()
			var b: Rect2 = widgets[j].get_global_rect()
			if a.intersects(b):
				issues.append("%s: HUD overlap %s / %s" % [screen, _path(widgets[i], hud), _path(widgets[j], hud)])
