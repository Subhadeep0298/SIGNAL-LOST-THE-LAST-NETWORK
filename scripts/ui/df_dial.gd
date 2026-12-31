## Compass dial for the direction finder: shows where the handheld Yagi
## points, the last sweep as a polar plot, and lets the player drag the
## antenna round with a finger.
class_name DfDial
extends Control

signal bearing_changed(deg: float)

var bearing := 0.0
## Readings (dB) for evenly spaced directions starting at north.
var sweep: Array = []
## Bearings already taken here, drawn as thin marks.
var marks: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(200, 200)

func _gui_input(event: InputEvent) -> void:
	var drag: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT) \
		or event is InputEventScreenDrag
	if not drag:
		return
	var d: Vector2 = event.position - size / 2.0
	if d.length() < 8.0:
		return
	bearing = fposmod(roundf(rad_to_deg(atan2(d.x, -d.y))), 360.0)
	bearing_changed.emit(bearing)
	queue_redraw()
	accept_event()

func set_bearing(deg: float) -> void:
	bearing = deg
	queue_redraw()

static func dir(deg: float) -> Vector2:
	var t := deg_to_rad(deg)
	return Vector2(sin(t), -cos(t))

func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 16.0
	draw_circle(c, r, Color(0.02, 0.04, 0.07))
	for k in [0.33, 0.66, 1.0]:
		draw_arc(c, r * k, 0, TAU, 48, Color(0.3, 0.6, 0.8, 0.25), 1.0)
	var font := get_theme_default_font()
	for i in 12:
		var a := i * 30.0
		var p := dir(a)
		draw_line(c + p * (r - 6), c + p * r, Color(0.5, 0.7, 0.9, 0.6), 1.5)
	for l in [["N", 0.0], ["E", 90.0], ["S", 180.0], ["W", 270.0]]:
		var p: Vector2 = c + dir(l[1]) * (r + 9) - Vector2(5, -5)
		draw_string(font, p, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.DIM)
	if sweep.size() >= 3:
		var hi := 1.0
		for v in sweep:
			hi = maxf(hi, float(v))
		var pts := PackedVector2Array()
		for i in sweep.size():
			var k := clampf((float(sweep[i]) + 10.0) / (hi + 10.0), 0.03, 1.0)
			pts.append(c + dir(i * 360.0 / sweep.size()) * r * k)
		pts.append(pts[0])
		var fill := pts.duplicate()
		fill.remove_at(fill.size() - 1)
		if Geometry2D.triangulate_polygon(fill).size() > 0:
			draw_colored_polygon(fill, Color(0.35, 0.9, 1.0, 0.18))
		draw_polyline(pts, Color(0.35, 0.9, 1.0, 0.8), 2.0, true)
	for m in marks:
		draw_line(c, c + dir(float(m)) * r, Color(0.4, 0.95, 0.55, 0.55), 1.5)
	var nd := dir(bearing)
	var side := Vector2(-nd.y, nd.x)
	draw_colored_polygon(PackedVector2Array([c + nd * r * 0.92, c + side * 7.0, c - nd * 12.0, c - side * 7.0]), UITheme.ORANGE)
	draw_circle(c, 5.0, UITheme.TEXT)
	draw_string(font, Vector2(4, 18), "%03d°" % int(bearing), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.ORANGE)
