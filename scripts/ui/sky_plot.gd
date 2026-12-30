## The sky above the dish as a round chart: north up, straight overhead in
## the middle. Shows the satellite, the path it will take and where the dish
## points. Drag anywhere on it to turn the dish that way.
class_name SkyPlot
extends Control

signal aimed(p: Vector2)

var pass_n := 0
var sat := Vector2.ZERO
var show_sat := false
var dish := Vector2.ZERO
var target := Vector2.ZERO
var locked := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(380, 380)

func radius() -> float:
	return minf(size.x, size.y) / 2.0 - 22.0

func to_screen(p: Vector2) -> Vector2:
	return size / 2.0 + p * radius()

func _gui_input(event: InputEvent) -> void:
	var drag: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT) \
		or event is InputEventScreenDrag
	if not drag:
		return
	var p: Vector2 = (event.position - size / 2.0) / radius()
	target = p.limit_length(1.0)
	aimed.emit(target)
	queue_redraw()
	accept_event()

func _draw() -> void:
	var c := size / 2.0
	var r := radius()
	draw_circle(c, r, Color(0.02, 0.04, 0.09))
	for k in [1.0 / 3.0, 2.0 / 3.0, 1.0]:
		draw_arc(c, r * k, 0, TAU, 64, Color(0.3, 0.6, 0.8, 0.3), 1.0, true)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0.3, 0.6, 0.8, 0.2), 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0.3, 0.6, 0.8, 0.2), 1.0)
	var font := get_theme_default_font()
	for l in [["N", Vector2(0, -1)], ["E", Vector2(1, 0)], ["S", Vector2(0, 1)], ["W", Vector2(-1, 0)]]:
		draw_string(font, c + (l[1] as Vector2) * (r + 12) + Vector2(-5, 6), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.DIM)
	var ch := SatPass.chord(pass_n)
	var from := to_screen(ch[0])
	var to := to_screen(ch[1])
	for i in 24:
		if i % 2 == 0:
			draw_line(from.lerp(to, i / 24.0), from.lerp(to, (i + 1) / 24.0), Color(1.0, 0.8, 0.4, 0.55), 2.0)
	draw_string(font, from + Vector2(8, -6), "rises", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.DIM)
	# Where the dish is going, and the dish itself with its beam.
	draw_arc(to_screen(target), 9.0, 0, TAU, 20, Color(1, 1, 1, 0.5), 1.5, true)
	var beam := r * SatPass.BEAMWIDTH / 2.0 / 90.0 + 6.0
	var col := UITheme.GOOD if locked else UITheme.CYAN
	draw_circle(to_screen(dish), beam, Color(col.r, col.g, col.b, 0.2))
	draw_arc(to_screen(dish), beam, 0, TAU, 32, col, 2.5, true)
	if show_sat:
		var p := to_screen(sat)
		draw_circle(p, 6.0, UITheme.ORANGE)
		draw_line(p - Vector2(13, 0), p + Vector2(13, 0), UITheme.ORANGE, 3.0)
