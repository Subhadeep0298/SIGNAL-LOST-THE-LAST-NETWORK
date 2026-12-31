## Oscilloscope strip for the lab: one voltage trace against time.
class_name ScopeTrace
extends Control

var t := PackedFloat64Array()
var v := PackedFloat64Array()
var node_name := ""

func set_trace(times: PackedFloat64Array, values: PackedFloat64Array, node: String) -> void:
	t = times
	v = values
	node_name = node
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.05, 0.03), true)
	var gc := Color(0.2, 0.9, 0.5, 0.12)
	for i in range(1, 10):
		var x := size.x * i / 10.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), gc)
	for j in range(1, 4):
		var y := size.y * j / 4.0
		draw_line(Vector2(0, y), Vector2(size.x, y), gc)
	var f := UITheme.display_font(true)
	if v.size() < 2:
		draw_string(f, Vector2(10, size.y / 2 + 6), "SCOPE: tap a dot to see how its voltage changes over time", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.3, 0.9, 0.55, 0.7))
		return
	var lo := INF
	var hi := -INF
	for x in v:
		lo = minf(lo, x)
		hi = maxf(hi, x)
	if hi - lo < 0.1:
		hi += 0.05
		lo -= 0.05
	var pad := (hi - lo) * 0.1
	lo -= pad
	hi += pad
	var t0 := t[0]
	var t1 := t[t.size() - 1]
	var n := v.size()
	var stride := maxi(1, n / int(maxf(size.x, 2.0)))
	var pts := PackedVector2Array()
	for k in range(0, n, stride):
		var x := (t[k] - t0) / maxf(t1 - t0, 1e-9) * size.x
		var y := size.y - (v[k] - lo) / (hi - lo) * size.y
		pts.append(Vector2(x, y))
	draw_polyline(pts, Color(0.35, 1.0, 0.55), 2.0, true)
	var lbl := "%s   %s to %s   over %s" % [node_name, LabRunner.fmt(lo + pad, "V"), LabRunner.fmt(hi - pad, "V"), LabRunner.fmt(t1 - t0, "s")]
	draw_string(f, Vector2(8, 16), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.4, 1.0, 0.6))
