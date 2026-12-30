## The assembly board: draws the blueprint footprint, placed components,
## pins and wires; handles drag-and-drop, tap-to-place, wiring and probing.
class_name BoardView
extends Control

signal changed
signal message(text: String, kind: String)
signal slot_selected(slot_id: String)
signal probe_reading(text: String)

const BOARD := Vector2(1280, 600)
const PIN_HIT := 34.0

var bp: BlueprintData
var placements: Dictionary = {}
var wires: Array = []
var guided := true
var show_diagram := false
var meter_mode := false
var armed_item := ""          # tap-to-place item from the tray
var selected_pin := ""
var selected_slot := ""
var selected_wire := -1
var probes: Array = []
var powered := false          # after a successful test: current-flow animation
var _hover_slot := ""
var _t := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func load_blueprint(b: BlueprintData, saved: Dictionary) -> void:
	bp = b
	placements = saved.get("placements", {}).duplicate(true)
	wires = saved.get("wires", []).duplicate(true)
	selected_pin = ""
	selected_slot = ""
	selected_wire = -1
	probes = []
	powered = false
	queue_redraw()

func state() -> Dictionary:
	return {"placements": placements, "wires": wires}

# ------------------------------------------------------------ geometry

func _update_transform() -> void:
	_scale = minf(size.x / BOARD.x, size.y / BOARD.y)
	_origin = (size - BOARD * _scale) / 2.0

func to_screen(p: Vector2) -> Vector2:
	return _origin + p * _scale

func to_board(p: Vector2) -> Vector2:
	return (p - _origin) / _scale

func pin_pos(pin_ref: String) -> Vector2:
	var parts := pin_ref.split(".")
	var slot := bp.get_slot(parts[0])
	if slot.is_empty():
		return Vector2.ZERO
	var off: Vector2 = slot["pins"].get(parts[1], Vector2.ZERO)
	return slot["pos"] + off

func all_pins() -> Array:
	var out: Array = []
	for s in bp.slots:
		for p in s["pins"].keys():
			out.append("%s.%s" % [s["id"], p])
	return out

func pin_at(screen_pos: Vector2) -> String:
	var best := ""
	var best_d := PIN_HIT * maxf(_scale, 0.6)
	for p in all_pins():
		var d := to_screen(pin_pos(p)).distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = p
	return best

func slot_at(screen_pos: Vector2, radius := 85.0) -> String:
	var bpos := to_board(screen_pos)
	var best := ""
	var best_d := radius
	for s in bp.slots:
		var d: float = (s["pos"] as Vector2).distance_to(bpos)
		if d < best_d:
			best_d = d
			best = s["id"]
	return best

func wire_at(screen_pos: Vector2) -> int:
	for i in wires.size():
		var pts := _wire_points(wires[i])
		for k in pts.size() - 1:
			var a := to_screen(pts[k])
			var b := to_screen(pts[k + 1])
			var closest := Geometry2D.get_closest_point_to_segment(screen_pos, a, b)
			if closest.distance_to(screen_pos) < 12.0:
				return i
	return -1

func _wire_points(w: Array) -> Array:
	var a := pin_pos(w[0])
	var b := pin_pos(w[1])
	# Manhattan routing with an elbow.
	if absf(a.x - b.x) < 4.0 or absf(a.y - b.y) < 4.0:
		return [a, b]
	return [a, Vector2(b.x, a.y), b]

# ------------------------------------------------------------ guided steps

## Ordered build steps: place every slot, then every connection.
func steps() -> Array:
	var out: Array = []
	for s in bp.slots:
		out.append({"type": "place", "slot": s["id"]})
	for net in bp.nets:
		var pins: Array = net["pins"]
		for i in range(1, pins.size()):
			out.append({"type": "wire", "a": pins[i - 1], "b": pins[i], "net": net["name"]})
	return out

func step_done(st: Dictionary) -> bool:
	if st["type"] == "place":
		var p: Dictionary = placements.get(st["slot"], {})
		return p.get("item", "") == bp.get_slot(st["slot"])["accepts"] and not p.get("flipped", false)
	var parent := CircuitBuilder.build_groups(bp, placements, wires)
	return CircuitBuilder._find(parent, st["a"]) == CircuitBuilder._find(parent, st["b"])

func current_step() -> Dictionary:
	var all := steps()
	for i in all.size():
		if not step_done(all[i]):
			var st: Dictionary = all[i].duplicate()
			st["index"] = i
			st["total"] = all.size()
			return st
	return {}

# ------------------------------------------------------------ editing

func placed_count(item_id: String) -> int:
	var n := 0
	for k in placements.keys():
		if placements[k].get("item", "") == item_id:
			n += 1
	return n

func available(item_id: String) -> int:
	return InventoryManager.total_count(item_id) - placed_count(item_id)

func try_place(slot_id: String, item_id: String) -> bool:
	var slot := bp.get_slot(slot_id)
	if slot.is_empty():
		return false
	if placements.has(slot_id):
		emit_signal("message", "%s is occupied. Remove that part first." % slot["label"], "warning")
		return false
	if available(item_id) <= 0:
		emit_signal("message", "No %s left." % Data.item_name(item_id), "warning")
		return false
	if guided and item_id != slot["accepts"]:
		emit_signal("message", "%s doesn't belong in %s. Hint: %s" % [Data.item_name(item_id), slot["label"], bp.slot_hints.get(slot_id, "")], "warning")
		AudioManager.play_sfx("beep_err", -6.0)
		return false
	placements[slot_id] = {"item": item_id, "flipped": false}
	powered = false
	AudioManager.play_sfx("solder", -4.0, 0.1)
	changed.emit()
	queue_redraw()
	return true

func remove_slot(slot_id: String) -> void:
	placements.erase(slot_id)
	selected_slot = ""
	powered = false
	changed.emit()
	queue_redraw()

func flip_slot(slot_id: String) -> void:
	if placements.has(slot_id) and bp.get_slot(slot_id).get("polarized", false):
		placements[slot_id]["flipped"] = not placements[slot_id].get("flipped", false)
		powered = false
		AudioManager.play_sfx("relay_click", -8.0)
		changed.emit()
		queue_redraw()

func add_wire(a: String, b: String) -> void:
	if a == b:
		return
	for w in wires:
		if (w[0] == a and w[1] == b) or (w[0] == b and w[1] == a):
			emit_signal("message", "Those pins are already wired.", "info")
			return
	wires.append([a, b])
	powered = false
	AudioManager.play_sfx("solder", -6.0, 0.15)
	changed.emit()
	queue_redraw()

func delete_wire(i: int) -> void:
	if i >= 0 and i < wires.size():
		wires.remove_at(i)
		selected_wire = -1
		powered = false
		changed.emit()
		queue_redraw()

func undo() -> void:
	if not wires.is_empty():
		wires.pop_back()
	elif not placements.is_empty():
		placements.erase(placements.keys().back())
	powered = false
	changed.emit()
	queue_redraw()

func clear_all() -> void:
	placements.clear()
	wires.clear()
	powered = false
	changed.emit()
	queue_redraw()

# ------------------------------------------------------------ input

func _gui_input(event: InputEvent) -> void:
	if bp == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(event.position)
		accept_event()

func _tap(pos: Vector2) -> void:
	var pin := pin_at(pos)
	if meter_mode:
		if pin != "":
			probes.append(pin)
			if probes.size() > 2:
				probes = [pin]
			AudioManager.play_sfx("beep_ok", -12.0)
			if probes.size() == 2:
				var r := CircuitBuilder.measure(bp, placements, wires, probes[0], probes[1])
				probe_reading.emit("V(%s, %s) = %s" % [CircuitBuilder.pin_label(bp, probes[0]), CircuitBuilder.pin_label(bp, probes[1]), r["text"]])
			else:
				probe_reading.emit("Red probe on %s. Tap a second pin for the black probe." % CircuitBuilder.pin_label(bp, pin))
			queue_redraw()
		return
	if pin != "":
		selected_slot = ""
		selected_wire = -1
		if selected_pin == "":
			selected_pin = pin
			AudioManager.play_sfx("ui_click", -10.0)
		elif selected_pin == pin:
			selected_pin = ""
		else:
			add_wire(selected_pin, pin)
			selected_pin = ""
		slot_selected.emit("")
		queue_redraw()
		return
	selected_pin = ""
	var wi := wire_at(pos)
	if wi >= 0:
		selected_wire = wi
		selected_slot = ""
		slot_selected.emit("wire")
		queue_redraw()
		return
	selected_wire = -1
	var sid := slot_at(pos)
	if sid != "":
		if armed_item != "" and not placements.has(sid):
			if try_place(sid, armed_item):
				if available(armed_item) <= 0:
					armed_item = ""
			slot_selected.emit("")
		elif placements.has(sid):
			selected_slot = sid
			slot_selected.emit(sid)
		else:
			emit_signal("message", "%s: %s" % [bp.get_slot(sid)["label"], bp.slot_hints.get(sid, "Drop a part here.")], "info")
			selected_slot = ""
			slot_selected.emit("")
	else:
		selected_slot = ""
		slot_selected.emit("")
	queue_redraw()

func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("item"):
		return false
	_hover_slot = slot_at(at, 120.0)
	queue_redraw()
	return true

func _drop_data(at: Vector2, data: Variant) -> void:
	var sid := slot_at(at, 120.0)
	_hover_slot = ""
	if sid == "":
		emit_signal("message", "Drop the part onto an empty footprint.", "info")
		queue_redraw()
		return
	try_place(sid, data["item"])

# ------------------------------------------------------------ drawing

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	if bp == null:
		return
	_update_transform()
	var r := Rect2(_origin, BOARD * _scale)
	draw_rect(r, Color(0.05, 0.13, 0.12), true)
	# Grid dots
	# Grid dots, batched into a single draw call (hundreds of draw_circle calls
	# were the most expensive part of the bench screen on mobile).
	var step := 40.0
	var dots := PackedVector2Array()
	var d := Vector2(1.2, 0.0)
	for gx in range(0, int(BOARD.x / step) + 1):
		for gy in range(0, int(BOARD.y / step) + 1):
			var c := to_screen(Vector2(gx * step, gy * step))
			dots.append(c - d)
			dots.append(c + d)
	draw_multiline(dots, Color(0.2, 0.45, 0.4, 0.5), 2.4)
	draw_rect(r, Color(0.3, 0.8, 0.7, 0.5), false, 2.0)
	draw_string(get_theme_default_font(), _origin + Vector2(14, 26), "%s  ·  L%d" % [bp.display_name.to_upper(), bp.level], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.5, 0.9, 0.85, 0.8))
	var step_now := current_step() if guided else {}
	if bp.test_kind == "antenna":
		draw_line(to_screen(Vector2(180, 280)), to_screen(Vector2(1020, 280)), Color(0.6, 0.62, 0.66), 8.0 * _scale)
		draw_string(get_theme_default_font(), to_screen(Vector2(1030, 290)), "-> to target", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(int(18 * _scale), 10), UITheme.DIM)

	# Diagram overlay / guided ghost wires
	if show_diagram:
		for net in bp.nets:
			var pins: Array = net["pins"]
			for i in range(1, pins.size()):
				_dashed(to_screen(pin_pos(pins[i - 1])), to_screen(pin_pos(pins[i])), Color(0.4, 0.9, 1.0, 0.35))
	if step_now.get("type", "") == "wire":
		var a := to_screen(pin_pos(step_now["a"]))
		var b := to_screen(pin_pos(step_now["b"]))
		_dashed(a, b, Color(1.0, 0.7, 0.25, 0.6 + sin(_t * 5.0) * 0.3))

	# Slots
	for s in bp.slots:
		_draw_slot(s, step_now)

	# Wires
	var parent := CircuitBuilder.build_groups(bp, placements, wires) if powered else {}
	for i in wires.size():
		var pts := _wire_points(wires[i])
		var sp := PackedVector2Array()
		for p in pts:
			sp.append(to_screen(p))
		var col := Color(1.0, 0.7, 0.25) if i != selected_wire else Color(0.4, 0.95, 1.0)
		draw_polyline(sp, Color(0, 0, 0, 0.6), 7.0 * maxf(_scale, 0.6), true)
		draw_polyline(sp, col, 4.0 * maxf(_scale, 0.6), true)
		if powered:
			_flow_dots(sp)

	# Pins
	for p in all_pins():
		var c := to_screen(pin_pos(p))
		var rad := 10.0 * maxf(_scale, 0.7)
		var col := Color(0.95, 0.8, 0.4)
		if p == selected_pin:
			draw_circle(c, rad * 2.0, Color(0.4, 0.95, 1.0, 0.3 + sin(_t * 8.0) * 0.15))
			col = Color(0.4, 0.95, 1.0)
		if step_now.get("type", "") == "wire" and (p == step_now["a"] or p == step_now["b"]):
			draw_circle(c, rad * (1.6 + sin(_t * 5.0) * 0.3), Color(1.0, 0.6, 0.2, 0.35))
		if probes.has(p):
			draw_circle(c, rad * 1.8, Color(1, 0.2, 0.2, 0.5) if probes.find(p) == 0 else Color(0.2, 0.2, 0.2, 0.7))
		draw_circle(c, rad, Color(0.1, 0.1, 0.1))
		draw_circle(c, rad * 0.7, col)
		var pin_name: String = p.split(".")[1]
		draw_string(get_theme_default_font(), c + Vector2(rad + 2, -rad), CircuitBuilder.PIN_LABELS.get(pin_name, pin_name), HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(13 * _scale, 11)), Color(0.75, 0.85, 0.8))

	if armed_item != "":
		draw_string(get_theme_default_font(), _origin + Vector2(14, BOARD.y * _scale - 14), "Tap a footprint to place: %s" % Data.item_name(armed_item), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.ORANGE)

func _draw_slot(s: Dictionary, step_now: Dictionary) -> void:
	var center := to_screen(s["pos"])
	var sid: String = s["id"]
	var placed: Dictionary = placements.get(sid, {})
	var foot := Vector2(150, 110) * _scale
	var fr := Rect2(center - foot / 2.0, foot)
	var target: bool = step_now.get("type", "") == "place" and step_now.get("slot", "") == sid
	if placed.is_empty():
		var oc := Color(0.4, 0.8, 0.75, 0.45)
		if target:
			oc = Color(1.0, 0.65, 0.2, 0.6 + sin(_t * 5.0) * 0.35)
			draw_rect(fr, Color(1.0, 0.6, 0.2, 0.08), true)
		if _hover_slot == sid:
			oc = Color(0.4, 0.95, 1.0)
		_dashed_rect(fr, oc)
		var lbl: String = s["label"]
		if guided:
			lbl += "\n" + Data.item_name(s["accepts"])
		var fs := int(maxf(15 * _scale, 11))
		# Names too wide for the footprint would run under the pins and into
		# the next part: show the reference alone. The step bar has the name.
		var room := foot.x - (44.0 * _scale if _pins_on_sides(s) else 0.0)
		for line in lbl.split("\n"):
			if get_theme_default_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
				lbl = String(s["label"]).get_slice(" ", 0)
				fs = int(maxf(22 * _scale, 15))
				break
		_text_center(center, lbl, fs, Color(0.6, 0.85, 0.8, 0.9))
		return
	var it := Data.item(placed["item"])
	var wrong: bool = placed["item"] != s["accepts"]
	var col := it.color if not wrong or guided else it.color
	if sid == selected_slot:
		draw_rect(fr.grow(4), Color(0.4, 0.95, 1.0, 0.18), true)
		draw_rect(fr.grow(4), Color(0.4, 0.95, 1.0), false, 2.0)
	var pins: Dictionary = s["pins"]
	var pin_names := pins.keys()
	var flipped: bool = placed.get("flipped", false)
	var symbol := it.symbol
	if it.symbol == "transistor" and pin_names.size() == 3:
		SchematicDraw.draw_symbol(self, "transistor", center, 55 * _scale, 0, col, 3.0 * maxf(_scale, 0.6))
		for pn in pin_names:
			var pp := to_screen(s["pos"] + pins[pn])
			var body_pt := center + (pp - center).normalized() * 33 * _scale
			draw_line(body_pt, pp, col, 3.0 * maxf(_scale, 0.6))
	elif pin_names.size() >= 2:
		var a := to_screen(s["pos"] + pins[pin_names[0]])
		var b := to_screen(s["pos"] + pins[pin_names[1]])
		if flipped:
			var tmp := a
			a = b
			b = tmp
		var rot := (b - a).angle()
		var half := a.distance_to(b) / 2.0
		if symbol == "rod":
			# Driven element: vertical halves fed at the centre.
			var len := 150.0 * _scale
			draw_line(center + Vector2(0, -len), center + Vector2(0, -8 * _scale), col, 7.0 * _scale)
			draw_line(center + Vector2(0, 8 * _scale), center + Vector2(0, len), col, 7.0 * _scale)
			draw_line(center + Vector2(0, -8 * _scale), a, col, 3.0)
			draw_line(center + Vector2(0, 8 * _scale), b, col, 3.0)
		else:
			SchematicDraw.draw_symbol(self, symbol, (a + b) / 2.0, half, rot, col, 3.0 * maxf(_scale, 0.6))
	elif pin_names.size() == 1:
		var p1 := to_screen(s["pos"] + pins[pin_names[0]])
		var rot1 := (p1 - center).angle()
		SchematicDraw.draw_symbol(self, symbol, center + (p1 - center) * 0.2, center.distance_to(p1) * 0.85, rot1, col, 3.0 * maxf(_scale, 0.6))
	else:
		# No pins (passive antenna elements): vertical rod sized by position.
		var scale_len: float = {"REF": 1.15, "DIR": 0.85}.get(sid, 1.0)
		var len2: float = 150.0 * scale_len * _scale
		draw_line(center + Vector2(0, -len2), center + Vector2(0, len2), col, 7.0 * _scale)
	if bp.get_slot(sid).get("polarized", false):
		var mark := "+" if not flipped else "-"
		_text_center(center + Vector2(-foot.x * 0.42, -foot.y * 0.38), mark, 18, UITheme.YELLOW)
	var tag: String = s["label"].split(" ")[0]
	for key in ["Resistance", "Capacitance", "Range", "Inductance", "Vf", "hFE", "Voltage", "Impedance", "Length", "Gain"]:
		if it.specs.has(key):
			tag += "  " + String(it.specs[key])
			break
	_text_center(center + Vector2(0, foot.y * 0.55), tag, int(maxf(14 * _scale, 11)), Color(0.85, 0.92, 0.9))
	# LED glow when powered
	if powered and it.symbol == "led":
		draw_circle(center, 40 * _scale * (1.0 + sin(_t * 6.0) * 0.08), Color(1.0, 0.2, 0.1, 0.35))
		draw_circle(center, 18 * _scale, Color(1.0, 0.4, 0.3, 0.6))

func _flow_dots(sp: PackedVector2Array) -> void:
	var total := 0.0
	for i in sp.size() - 1:
		total += sp[i].distance_to(sp[i + 1])
	if total <= 0.0:
		return
	var spacing := 26.0
	var offset := fmod(_t * 60.0, spacing)
	var d := offset
	while d < total:
		var acc := 0.0
		for i in sp.size() - 1:
			var seg := sp[i].distance_to(sp[i + 1])
			if d <= acc + seg:
				draw_circle(sp[i].lerp(sp[i + 1], (d - acc) / seg), 3.0, Color(0.5, 1.0, 1.0))
				break
			acc += seg
		d += spacing

func _dashed(a: Vector2, b: Vector2, c: Color) -> void:
	var dist := a.distance_to(b)
	var n := int(dist / 12.0)
	if n < 2:
		draw_line(a, b, c, 3.0)
		return
	var pts := PackedVector2Array()
	for i in range(0, n, 2):
		pts.append(a.lerp(b, float(i) / n))
		pts.append(a.lerp(b, float(i + 1) / n))
	draw_multiline(pts, c, 3.0)

func _dashed_rect(r: Rect2, c: Color) -> void:
	_dashed(r.position, Vector2(r.end.x, r.position.y), c)
	_dashed(Vector2(r.end.x, r.position.y), r.end, c)
	_dashed(r.end, Vector2(r.position.x, r.end.y), c)
	_dashed(Vector2(r.position.x, r.end.y), r.position, c)

func _pins_on_sides(s: Dictionary) -> bool:
	for p in (s["pins"] as Dictionary).values():
		if absf(p.x) > 40.0 and absf(p.y) < 20.0:
			return true
	return false

func _text_center(c: Vector2, text: String, fs: int, col: Color) -> void:
	fs = maxi(fs, 8)
	var font := get_theme_default_font()
	var lines := text.split("\n")
	var y := c.y - (lines.size() - 1) * fs * 0.6
	for line in lines:
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(c.x - w / 2.0, y + fs * 0.35), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		y += fs * 1.2
