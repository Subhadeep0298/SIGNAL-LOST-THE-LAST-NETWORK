## Draws a lab project's circuit from its layout and lets the player tap
## nodes (to measure) and parts (to pick one for replacement).
## Layout: {"parts": {id: [from, to] or centre}, "wires": [[points]],
##  "nodes": {name: point}, "grounds": [points]} in grid units.
class_name SchematicView
extends Control

signal node_clicked(node_name: String)
signal part_clicked(part_id: String)

var project: LabProjectData
## Element overrides from the player's choices (labels and present/absent).
var picks: Dictionary = {}
## node -> {"text", "color"} shown beside the node.
var readings: Dictionary = {}
var burnt: Array = []
var selected_part := ""
var selectable_parts := false
var _scale := 40.0
var _offset := Vector2.ZERO
var _hover_node := ""

const WIRE := Color(0.55, 0.75, 0.9)
const PART := Color(0.9, 0.95, 1.0)
const NODE := Color(1.0, 0.75, 0.3)

func _init() -> void:
	custom_minimum_size = Vector2(300, 240)
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_project(p: LabProjectData) -> void:
	project = p
	readings = {}
	burnt = []
	selected_part = ""
	queue_redraw()

func _bounds() -> Rect2:
	var pts: Array = []
	var lay: Dictionary = project.layout
	for id in lay.get("parts", {}).keys():
		var v = lay["parts"][id]
		if typeof(v) == TYPE_ARRAY:
			pts.append_array(v)
		else:
			pts.append(v - Vector2(1.3, 1.2))
			pts.append(v + Vector2(1.3, 1.2))
	for w in lay.get("wires", []):
		pts.append_array(w)
	for k in lay.get("nodes", {}).keys():
		pts.append(lay["nodes"][k])
	for g in lay.get("grounds", []):
		pts.append(g + Vector2(0, 0.6))
	if pts.is_empty():
		return Rect2(0, 0, 10, 7)
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r.grow(0.8)

func _layout_xf() -> void:
	var b := _bounds()
	_scale = minf(size.x / b.size.x, size.y / b.size.y)
	_offset = (size - b.size * _scale) / 2.0 - b.position * _scale

func gp(v: Vector2) -> Vector2:
	return _offset + v * _scale

func _element(id: String) -> Dictionary:
	for e in project.netlist:
		if String(e["id"]) == id:
			return e
	return {}

func _present(id: String) -> bool:
	for c in project.choices:
		if String(c.get("field", "")) == "_present" and String(c.get("target", c["id"])) == id:
			var idx := int(picks.get(String(c["id"]), c.get("start", 0)))
			return bool(c["options"][clampi(idx, 0, c["options"].size() - 1)])
	return true

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.1), true)
	# Faint grid like engineering paper.
	var step := 24.0
	var gc := Color(0.2, 0.4, 0.6, 0.08)
	for x in range(0, int(size.x), int(step)):
		draw_line(Vector2(x, 0), Vector2(x, size.y), gc, 1.0)
	for y in range(0, int(size.y), int(step)):
		draw_line(Vector2(0, y), Vector2(size.x, y), gc, 1.0)
	if project == null:
		return
	_layout_xf()
	var w := clampf(_scale * 0.07, 1.5, 3.5)
	var lay: Dictionary = project.layout
	for wire in lay.get("wires", []):
		var pts := PackedVector2Array()
		for v in wire:
			pts.append(gp(v))
		draw_polyline(pts, WIRE, w, true)
	for g in lay.get("grounds", []):
		var o := gp(g)
		var s := _scale * 0.3
		draw_line(o, o + Vector2(0, s), WIRE, w)
		for i in 3:
			var hw := s * (1.0 - i * 0.3)
			draw_line(o + Vector2(-hw, s + i * s * 0.35), o + Vector2(hw, s + i * s * 0.35), WIRE, w)
	var font := UITheme.display_font(true)
	var fs := int(clampf(_scale * 0.32, 11, 18))
	for id in lay.get("parts", {}).keys():
		var e := _element(id)
		if e.is_empty() or bool(e.get("hide", false)):
			continue
		var present := _present(id)
		var col := PART
		if burnt.has(id):
			col = UITheme.BAD
		elif id == selected_part:
			col = UITheme.ORANGE
		if not present:
			col = Color(0.5, 0.6, 0.7, 0.35)
		var v = lay["parts"][id]
		var mid: Vector2
		if typeof(v) == TYPE_ARRAY:
			var a := gp(v[0])
			var b := gp(v[1])
			mid = (a + b) / 2.0
			_two_pin(e, a, b, col, w, present)
		else:
			mid = gp(v)
			_multi_pin(e, mid, col, w)
		var lbl := String(e.get("label", id))
		var tpos := mid + Vector2(_scale * 0.45, -_scale * 0.35)
		if typeof(v) == TYPE_ARRAY and absf((v[1] - v[0]).y) < 0.01:
			tpos = mid + Vector2(-_scale * 0.6, -_scale * 0.45)
		draw_string(font, tpos, lbl if present else lbl + " (none)", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lerp(UITheme.DIM, 0.2))
	for n in lay.get("nodes", {}).keys():
		var o := gp(lay["nodes"][n])
		var r := clampf(_scale * 0.14, 4.0, 9.0)
		var hot := readings.has(n)
		draw_circle(o, r * (1.5 if n == _hover_node else 1.0), NODE if not hot else UITheme.CYAN)
		if hot:
			var rd: Dictionary = readings[n]
			var txt := String(rd["text"])
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var box := Rect2(o + Vector2(r + 3, -fs - 4), Vector2(tw + 10, fs + 8))
			if box.end.x > size.x:
				box.position.x = o.x - r - 3 - box.size.x
			draw_rect(box, Color(0.02, 0.04, 0.08, 0.9), true)
			draw_rect(box, rd.get("color", UITheme.CYAN), false, 1.5)
			draw_string(font, box.position + Vector2(5, fs + 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, rd.get("color", UITheme.CYAN))

func _two_pin(e: Dictionary, a: Vector2, b: Vector2, col: Color, w: float, present: bool) -> void:
	var t := String(e["type"])
	var mid := (a + b) / 2.0
	var len := a.distance_to(b)
	var rot := (b - a).angle()
	var s := minf(len / 2.0, _scale * 0.9)
	# Leads from the pins to the symbol.
	var dir := (b - a).normalized()
	draw_line(a, mid - dir * s, WIRE if present else col, w, true)
	draw_line(mid + dir * s, b, WIRE if present else col, w, true)
	if not present:
		draw_dashed_line(mid - dir * s, mid + dir * s, col, w * 0.7, 6.0)
		return
	match t:
		"R":
			SchematicDraw.draw_symbol(self, "resistor", mid, s, rot, col, w)
		"C":
			SchematicDraw.draw_symbol(self, "capacitor", mid, s, rot, col, w)
		"L":
			SchematicDraw.draw_symbol(self, "inductor", mid, s, rot, col, w)
		"D":
			SchematicDraw.draw_symbol(self, "led" if String(e.get("item", "")) == "led_red" else "diode", mid, s, rot, col, w)
		"Z":
			SchematicDraw.draw_symbol(self, "diode", mid, s, rot, col, w)
			# Zener: bent ends on the bar.
			var bar_top := mid + (Vector2(0.25, -0.3) * s).rotated(rot)
			var bar_bot := mid + (Vector2(0.25, 0.3) * s).rotated(rot)
			draw_line(bar_top, bar_top + (Vector2(-0.15, -0.1) * s).rotated(rot), col, w, true)
			draw_line(bar_bot, bar_bot + (Vector2(0.15, 0.1) * s).rotated(rot), col, w, true)
		"V":
			if e.has("sine") or e.has("pwl"):
				draw_arc(mid, s * 0.55, 0, TAU, 32, col, w, true)
				var pts := PackedVector2Array()
				for k in 17:
					var x := -0.35 + 0.7 * k / 16.0
					var y := -sin(x / 0.35 * PI) * 0.18 if e.has("sine") else (-0.15 if x < 0.0 else 0.15)
					pts.append(mid + Vector2(x, y) * s)
				draw_polyline(pts, col, w * 0.8, true)
				draw_line(mid - dir * s, mid - dir * s * 0.55, col, w, true)
				draw_line(mid + dir * s * 0.55, mid + dir * s, col, w, true)
			else:
				# Battery: long plate (+) on the first pin's side.
				SchematicDraw.draw_symbol(self, "battery", mid, s, rot, col, w)
		"I":
			draw_arc(mid, s * 0.55, 0, TAU, 32, col, w, true)
			draw_line(mid - dir * s * 0.3, mid + dir * s * 0.3, col, w, true)
		"SW":
			SchematicDraw.draw_symbol(self, "switch", mid, s, rot, col, w)
		_:
			draw_rect(Rect2(mid - Vector2(s, s) * 0.4, Vector2(s, s) * 0.8), col, false, w)

func _multi_pin(e: Dictionary, o: Vector2, col: Color, w: float) -> void:
	var t := String(e["type"])
	var u := _scale
	match t:
		"Q", "M":
			# Left: base/gate; top right: collector/drain; bottom right: emitter/source.
			var bx := o + Vector2(-0.25, 0) * u
			draw_arc(o + Vector2(0.15, 0) * u, 0.62 * u, 0, TAU, 32, col, w * 0.8, true)
			draw_line(o + Vector2(-1, 0) * u, bx, WIRE, w, true)
			if t == "Q":
				draw_line(bx + Vector2(0, -0.35) * u, bx + Vector2(0, 0.35) * u, col, w * 1.5, true)
				draw_line(bx + Vector2(0, -0.15) * u, o + Vector2(0.6, -0.55) * u, col, w, true)
				draw_line(bx + Vector2(0, 0.15) * u, o + Vector2(0.6, 0.55) * u, col, w, true)
				var tip := o + Vector2(0.6, 0.55) * u
				draw_line(tip, tip + Vector2(-0.22, -0.02) * u, col, w, true)
				draw_line(tip, tip + Vector2(-0.06, -0.2) * u, col, w, true)
			else:
				draw_line(bx + Vector2(0, -0.35) * u, bx + Vector2(0, 0.35) * u, col, w, true)
				var ch := bx + Vector2(0.15, 0) * u
				for k in 3:
					var y := -0.35 + k * 0.35
					draw_line(ch + Vector2(0, y - 0.1) * u, ch + Vector2(0, y + 0.1) * u, col, w * 1.4, true)
				draw_line(ch + Vector2(0, -0.35) * u, o + Vector2(0.6, -0.35) * u, col, w, true)
				draw_line(ch + Vector2(0, 0.35) * u, o + Vector2(0.6, 0.35) * u, col, w, true)
				draw_line(ch, o + Vector2(0.6, 0) * u, col, w, true)
				draw_line(o + Vector2(0.6, 0) * u, o + Vector2(0.6, 0.35) * u, col, w, true)
				draw_line(o + Vector2(0.6, -0.35) * u, o + Vector2(0.6, -0.55) * u, col, w, true)
				draw_line(o + Vector2(0.6, 0.35) * u, o + Vector2(0.6, 0.55) * u, col, w, true)
			draw_line(o + Vector2(0.6, -0.55) * u, o + Vector2(0.6, -1) * u, WIRE, w, true)
			draw_line(o + Vector2(0.6, 0.55) * u, o + Vector2(0.6, 1) * u, WIRE, w, true)
		"OA":
			var tri := PackedVector2Array([o + Vector2(-0.8, -0.85) * u, o + Vector2(0.9, 0) * u, o + Vector2(-0.8, 0.85) * u, o + Vector2(-0.8, -0.85) * u])
			draw_polyline(tri, col, w, true)
			draw_line(o + Vector2(-1.2, -0.5) * u, o + Vector2(-0.8, -0.5) * u, WIRE, w, true)
			draw_line(o + Vector2(-1.2, 0.5) * u, o + Vector2(-0.8, 0.5) * u, WIRE, w, true)
			draw_line(o + Vector2(0.9, 0) * u, o + Vector2(1.2, 0) * u, WIRE, w, true)
			var f := UITheme.display_font(true)
			var fs := int(clampf(u * 0.4, 10, 20))
			draw_string(f, o + Vector2(-0.72, -0.35) * u, "+", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			draw_string(f, o + Vector2(-0.72, 0.68) * u, "−", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"REG":
			draw_rect(Rect2(o - Vector2(0.75, 0.5) * u, Vector2(1.5, 1.0) * u), col, false, w)
			draw_line(o + Vector2(-1.2, 0) * u, o + Vector2(-0.75, 0) * u, WIRE, w, true)
			draw_line(o + Vector2(0.75, 0) * u, o + Vector2(1.2, 0) * u, WIRE, w, true)
			draw_line(o + Vector2(0, 0.5) * u, o + Vector2(0, 1) * u, WIRE, w, true)
			var f2 := UITheme.display_font(true)
			draw_string(f2, o + Vector2(-0.55, 0.15) * u, "REG", HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(u * 0.38, 10, 18)), col)
		"T":
			for side in [-1.0, 1.0]:
				var cx: float = o.x + side * 0.3 * u
				var pts := PackedVector2Array()
				for k in 25:
					var y := -0.8 + 1.6 * k / 24.0
					pts.append(Vector2(cx - side * absf(sin(y * PI * 2.5)) * 0.18 * u, o.y + y * u))
				draw_polyline(pts, col, w, true)
				draw_line(Vector2(cx, o.y - 0.8 * u), Vector2(o.x + side * u, o.y - u), WIRE, w, true)
				draw_line(Vector2(cx, o.y + 0.8 * u), Vector2(o.x + side * u, o.y + u), WIRE, w, true)
			draw_line(o + Vector2(-0.04, -0.85) * u, o + Vector2(-0.04, 0.85) * u, col, w * 0.7)
			draw_line(o + Vector2(0.04, -0.85) * u, o + Vector2(0.04, 0.85) * u, col, w * 0.7)
		"RLY":
			# Coil on the left (pins top/bottom), contact on the right.
			draw_rect(Rect2(o + Vector2(-1.3, -0.45) * u, Vector2(0.6, 0.9) * u), col, false, w)
			draw_line(o + Vector2(-1.3, -0.45) * u, o + Vector2(-0.7, 0.45) * u, col, w * 0.7)
			draw_line(o + Vector2(-1, -1) * u, o + Vector2(-1, -0.45) * u, WIRE, w, true)
			draw_line(o + Vector2(-1, 0.45) * u, o + Vector2(-1, 1) * u, WIRE, w, true)
			draw_line(o + Vector2(1, -1) * u, o + Vector2(1, -0.3) * u, WIRE, w, true)
			draw_line(o + Vector2(1, -0.3) * u, o + Vector2(0.7, 0.35) * u, col, w, true)
			draw_line(o + Vector2(1, 0.45) * u, o + Vector2(1, 1) * u, WIRE, w, true)
			draw_dashed_line(o + Vector2(-0.7, 0) * u, o + Vector2(0.82, 0) * u, col.darkened(0.3), w * 0.6, 5.0)
		_:
			draw_rect(Rect2(o - Vector2(0.5, 0.5) * u, Vector2(1, 1) * u), col, false, w)

func _gui_input(event: InputEvent) -> void:
	if project == null:
		return
	var pos := Vector2.ZERO
	var press := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		press = true
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
		press = true
	elif event is InputEventMouseMotion:
		var hn := _node_at(event.position)
		if hn != _hover_node:
			_hover_node = hn
			queue_redraw()
		return
	if not press:
		return
	var n := _node_at(pos)
	if n != "":
		node_clicked.emit(n)
		accept_event()
		return
	if selectable_parts:
		var p := _part_at(pos)
		if p != "":
			selected_part = p
			part_clicked.emit(p)
			queue_redraw()
			accept_event()

func _node_at(pos: Vector2) -> String:
	var best := ""
	var bd := maxf(_scale * 0.5, 26.0)
	for n in project.layout.get("nodes", {}).keys():
		var d := gp(project.layout["nodes"][n]).distance_to(pos)
		if d < bd:
			bd = d
			best = n
	return best

func _part_at(pos: Vector2) -> String:
	var best := ""
	var bd := maxf(_scale * 0.9, 36.0)
	for id in project.layout.get("parts", {}).keys():
		var e := _element(id)
		if e.is_empty() or bool(e.get("hide", false)):
			continue
		var v = project.layout["parts"][id]
		var mid := (gp(v[0]) + gp(v[1])) / 2.0 if typeof(v) == TYPE_ARRAY else gp(v)
		var d := mid.distance_to(pos)
		if d < bd:
			bd = d
			best = id
	return best

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
